#!/usr/bin/env python3
"""TickTick adapter for the Quickshell task panel and the bar reminder.

Usage:
    ticktick.py today [done DAYS]    with what was finished in the last days, today included
    ticktick.py completed YYYY
    ticktick.py habits YYYY
    ticktick.py checkin JSON    {"habitId", "date", "value", "goal"}
    ticktick.py focus    the focus time of today
    ticktick.py focused JSON    {"start", "end" (milliseconds), "pause" (seconds), "taskId"}
    ticktick.py countdowns [cached]    every countdown with the days left, nearest first
    ticktick.py create   '{"title": "...", "projectId": "...", "date": "YYYY-MM-DD", "time": "HH:MM"}'
    ticktick.py update   '{"id": "...", "projectId": "...", "title": "...", "date": "...", "time": ""}'
    ticktick.py complete '{"id": "...", "projectId": "..."}'
    ticktick.py delete   '{"id": "...", "projectId": "..."}'
    ticktick.py connect  < token-on-stdin

Every command prints one JSON object on stdout: {"version": 1, "ok": bool,
"error": str, ...}. API failures still exit 0 so the shell can show the error.

The access token is shared with inkwell and obsidian-sync.nvim (the Neovim
plugin), and is looked up in the same order they use: the TICKTICK_TOKEN
variable, then the Secret Service (secret-tool, service obsidian-nvim-sync,
account ticktick-token), then the 0600 file they write only on request
($XDG_STATE_HOME/obsidian-nvim-sync/ticktick-token). The adapter never puts it
in argv or stdout. On first use the panel asks for a token: `connect` reads it
from stdin, validates it against the API and stores it in that keyring entry,
so Neovim and Obsidian see it too.
"""
from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, time, timedelta, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

API = os.environ.get("TICKTICK_API_BASE", "https://api.ticktick.com/open/v1")
# Same entry as inkwell's cli/token-store.ts (which honours the same override).
SECRET = ["service", os.environ.get("OBSIDIAN_NVIM_SYNC_KEYRING_SERVICE") or "obsidian-nvim-sync",
          "account", "ticktick-token"]
SECRET_LABEL = "TickTick (obsidian-nvim-sync)"
TIMEOUT = 15
MAX_BODY = 8 * 1024 * 1024
COMPLETED_LIMIT = 200  # The most one /task/completed query returns.
ID = re.compile(r"^[A-Za-z0-9_-]{1,64}$")
DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
CLOCK = re.compile(r"^([01]?\d|2[0-3]):([0-5]\d)$")
TRIGGER = re.compile(r"^TRIGGER:(-)?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$")
PRIORITIES = {0, 1, 3, 5}


class Failure(Exception):
    """A user-facing error message (Spanish, like the rest of the shell).

    code: "no-token" or "unauthorized" make the panel ask for a token."""

    def __init__(self, message: str, code: str = ""):
        super().__init__(message)
        self.code = code


# ---------------------------------------------------------------- time zones
def local_zone_name() -> str:
    name = os.environ.get("TZ", "").lstrip(":")
    if not name:
        try:
            target = os.readlink("/etc/localtime")
            name = target.split("zoneinfo/", 1)[1] if "zoneinfo/" in target else ""
        except OSError:
            name = ""
    try:
        ZoneInfo(name or "UTC")
        return name or "UTC"
    except (ZoneInfoNotFoundError, ValueError):
        return "UTC"


def zone(name: str | None, fallback: str) -> ZoneInfo:
    try:
        return ZoneInfo(name or fallback)
    except (ZoneInfoNotFoundError, ValueError):
        return ZoneInfo(fallback)


def parse_stamp(value: str | None) -> datetime | None:
    if not value:
        return None
    for pattern in ("%Y-%m-%dT%H:%M:%S.%f%z", "%Y-%m-%dT%H:%M:%S%z"):
        try:
            return datetime.strptime(value, pattern)
        except ValueError:
            continue
    return None


def format_stamp(moment: datetime) -> str:
    return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000+0000")


def trigger_offset(trigger: str) -> timedelta | None:
    match = TRIGGER.match(trigger.strip())
    if not match:
        return None
    negative, weeks, days, hours, minutes, seconds = match.groups()
    delta = timedelta(weeks=int(weeks or 0), days=int(days or 0), hours=int(hours or 0),
                      minutes=int(minutes or 0), seconds=int(seconds or 0))
    return -delta if negative else delta


def local_today(local: str, now: datetime) -> date:
    return now.astimezone(zone(local, "UTC")).date()


MAX_REMINDERS = 5
REMINDER_RANGE = (-60 * 24 * 30, 60 * 24)  # Up to 30 days before, one day after.


def format_trigger(minutes: int) -> str:
    """Minutes relative to the start (all-day: local midnight) -> TickTick TRIGGER."""
    if minutes == 0:
        return "TRIGGER:PT0S"
    sign, value = ("-" if minutes < 0 else ""), abs(minutes)
    days, rest = divmod(value, 60 * 24)
    hours, mins = divmod(rest, 60)
    return f"TRIGGER:{sign}P{days}DT{hours}H{mins}M0S"


def reminders_field(payload: dict) -> list[str] | None:
    if "reminders" not in payload:
        return None
    values = payload["reminders"]
    if not isinstance(values, list) or len(values) > MAX_REMINDERS or not all(
            isinstance(v, int) and not isinstance(v, bool) and REMINDER_RANGE[0] <= v <= REMINDER_RANGE[1]
            for v in values):
        raise Failure("Recordatorios no válidos")
    return [format_trigger(v) for v in sorted(set(values))]


def milliseconds(moment: datetime) -> int:
    return int(moment.timestamp() * 1000)


# --------------------------------------------------------------- normalizing
def normalize(task: dict, project_name: str, local: str, today: date) -> dict | None:
    """Shape a TickTick task for QML. Returns None for tasks without a date."""
    all_day = bool(task.get("isAllDay"))
    tz = zone(task.get("timeZone"), local)
    here = zone(local, "UTC")
    start = parse_stamp(task.get("startDate"))
    due = parse_stamp(task.get("dueDate"))
    anchor = start or due
    if anchor is None:
        return None
    if all_day:
        # All-day stamps are midnight in the task's own zone.
        day = anchor.astimezone(tz).date()
        last = (due or anchor).astimezone(tz).date()
        if due and start and due > start and last > day:
            last -= timedelta(days=1)  # TickTick stores the exclusive end day.
        begin = datetime.combine(day, time(), here)
        clock, until = "", ""
    else:
        begin = anchor.astimezone(here)
        day = begin.date()
        last = (due or anchor).astimezone(here).date()
        clock = begin.strftime("%H:%M")
        until = due.astimezone(here).strftime("%H:%M") if due and start and due > start else ""
    alerts, offsets = [], []
    for trigger in task.get("reminders") or []:
        offset = trigger_offset(str(trigger))
        if offset is not None:
            alerts.append(milliseconds(begin + offset))
            offsets.append(int(offset.total_seconds() // 60))
    priority = task.get("priority", 0)
    return {
        "id": task.get("id", ""),
        "projectId": task.get("projectId", ""),
        "projectName": project_name,
        "title": task.get("title") or "",
        "content": task.get("content") or task.get("desc") or "",
        "priority": priority if priority in PRIORITIES else 0,
        "allDay": all_day,
        "date": day.isoformat(),
        "endDate": max(day, last).isoformat(),
        "time": clock,
        "until": until,
        "startsAt": milliseconds(begin),
        "overdue": last < today,
        "alerts": sorted(set(alerts)),
        "reminders": sorted(set(offsets)),
        "tags": task.get("tags") or [],
        "parentId": task.get("parentId") or "",
    }


def sort_key(task: dict):
    return (not task["overdue"], task["allDay"] and not task["overdue"], task["startsAt"],
            -task["priority"], task["title"].lower())


# ---------------------------------------------------------------------- http
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def token_file() -> Path:
    """inkwell's plain-text fallback, written only when the user asked for it."""
    state = os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local/state")
    return Path(state) / "obsidian-nvim-sync" / "ticktick-token"


def read_token() -> str:
    token, keyring_missing = os.environ.get("TICKTICK_TOKEN", "").strip(), False
    if not token:
        try:
            result = subprocess.run(["secret-tool", "lookup", *SECRET], capture_output=True,
                                    text=True, timeout=10)
            token = result.stdout.strip() if result.returncode == 0 else ""
        except FileNotFoundError:
            keyring_missing = True
        except subprocess.TimeoutExpired:
            raise Failure("El almacén seguro no respondió. Desbloquea el llavero e inténtalo otra vez")
    if not token:
        try:
            token = token_file().read_text(encoding="utf-8").strip()
        except OSError:
            token = ""
    if not token:
        if keyring_missing:
            raise Failure("Falta secret-tool (paquete libsecret) para leer el token de TickTick")
        raise Failure("TickTick no está conectado. Pega tu token de API para empezar", "no-token")
    if not valid_token(token):
        raise Failure("El token guardado de TickTick no es válido", "unauthorized")
    return token


def valid_token(token: str) -> bool:
    return 0 < len(token) <= 8192 and not any(ch.isspace() for ch in token)


def store_token(token: str) -> None:
    try:
        result = subprocess.run(["secret-tool", "store", "--label", SECRET_LABEL, *SECRET],
                                input=token, capture_output=True, text=True, timeout=30)
    except FileNotFoundError:
        raise Failure("Falta secret-tool (paquete libsecret) para guardar el token")
    except subprocess.TimeoutExpired:
        raise Failure("El almacén seguro no respondió. Desbloquea el llavero e inténtalo otra vez")
    if result.returncode:
        raise Failure("No se pudo guardar el token en el almacén seguro")


def command_connect(stdin, make_api=None) -> dict:
    """Validate a pasted token (read from stdin, never argv) and store it."""
    token = stdin.readline().strip()
    if not valid_token(token):
        raise Failure("Pega un token de API válido, sin espacios", "no-token")
    api = (make_api or Api)(token)
    try:
        lists = api.projects()  # Validates the token before storing it.
    except Failure as error:
        if error.code == "unauthorized":
            raise Failure("TickTick rechazó este token. Revisa que tenga permiso de lectura y escritura", "no-token")
        raise
    store_token(token)
    return {"lists": len(lists)}


class Api:
    def __init__(self, token: str):
        self.token = token
        self.opener = urllib.request.build_opener(NoRedirect)

    def request(self, method: str, path: str, body: dict | None = None):
        data = json.dumps(body).encode() if body is not None else None
        request = urllib.request.Request(API + path, data=data, method=method, headers={
            "Authorization": "Bearer " + self.token,
            "Accept": "application/json",
            **({"Content-Type": "application/json"} if data is not None else {}),
        })
        try:
            with self.opener.open(request, timeout=TIMEOUT) as response:
                payload = response.read(MAX_BODY + 1)
        except urllib.error.HTTPError as error:
            if error.code in (401, 403):
                raise Failure("TickTick rechazó el token. Pega uno nuevo para volver a conectar", "unauthorized")
            if error.code == 404:
                raise Failure("TickTick no encuentra esta tarea o lista")
            if error.code == 429:
                raise Failure("TickTick pide esperar antes de volver a consultar")
            raise Failure(f"TickTick rechazó la operación (HTTP {error.code})")
        except (urllib.error.URLError, TimeoutError, OSError):
            raise Failure("No se pudo contactar con TickTick")
        if len(payload) > MAX_BODY:
            raise Failure("La respuesta de TickTick es demasiado grande")
        if not payload.strip():
            return None
        try:
            return json.loads(payload)
        except ValueError:
            raise Failure("TickTick devolvió una respuesta inválida")

    def projects(self) -> list[dict]:
        value = self.request("GET", "/project")
        if not isinstance(value, list):
            raise Failure("No se pudieron leer las listas de TickTick")
        return [p for p in value if isinstance(p, dict) and ID.match(str(p.get("id", "")))]

    def project_tasks(self, project: str) -> list[dict]:
        value = self.request("GET", f"/project/{project}/data")
        tasks = value.get("tasks") if isinstance(value, dict) else None
        return [t for t in tasks if isinstance(t, dict)] if isinstance(tasks, list) else []

    def task(self, project: str, task_id: str) -> dict:
        value = self.request("GET", f"/project/{project}/task/{task_id}")
        if not isinstance(value, dict) or value.get("id") != task_id:
            raise Failure("TickTick devolvió una tarea diferente")
        return value


# ------------------------------------------------------------------ commands
def require_id(value, label="tarea") -> str:
    value = str(value or "")
    if not ID.match(value):
        raise Failure(f"Identificador de {label} inválido")
    return value


def schedule(day: str | None, clock: str | None, local: str, duration: timedelta = timedelta()) -> dict:
    """Date fields for a POST body. Empty date clears the schedule."""
    if not day:
        return {"startDate": None, "dueDate": None, "isAllDay": False, "reminders": []}
    if not DATE.match(day):
        raise Failure("La fecha debe tener el formato AAAA-MM-DD")
    try:
        parsed = date.fromisoformat(day)
    except ValueError:
        raise Failure("La fecha no existe")
    tz = zone(local, "UTC")
    if clock:
        match = CLOCK.match(clock.strip())
        if not match:
            raise Failure("La hora debe tener el formato HH:MM")
        begin = datetime.combine(parsed, time(int(match[1]), int(match[2])), tz)
        return {"startDate": format_stamp(begin), "dueDate": format_stamp(begin + duration),
                "isAllDay": False, "timeZone": local}
    begin = datetime.combine(parsed, time(), tz)
    return {"startDate": format_stamp(begin), "dueDate": format_stamp(begin),
            "isAllDay": True, "timeZone": local}


def text_field(payload: dict, key: str, limit: int, required=False) -> str | None:
    if key not in payload:
        if required:
            raise Failure("Escribe un título para la tarea")
        return None
    value = str(payload.get(key) or "").strip() if key == "title" else str(payload.get(key) or "")
    if required and not value:
        raise Failure("Escribe un título para la tarea")
    if len(value) > limit:
        raise Failure("El texto es demasiado largo")
    return value


def priority_field(payload: dict) -> int | None:
    if "priority" not in payload:
        return None
    value = payload["priority"]
    if value not in PRIORITIES:
        raise Failure("Prioridad no válida")
    return value


def command_today(api: Api, local: str, now: datetime, done_days: int = 0) -> dict:
    today = local_today(local, now)
    projects = [p for p in api.projects() if not p.get("closed") and p.get("kind", "TASK") != "NOTE"]
    names = {p["id"]: p.get("name") or "" for p in projects}
    sources = [("inbox", "Bandeja de entrada")] + [(p["id"], names[p["id"]]) for p in projects]
    errors = []

    def fetch(source):
        project, name = source
        try:
            return name, api.project_tasks(project)
        except Failure as error:
            if project != "inbox":
                errors.append(f"{name or project}: {error}")
            return name, []

    scheduled, seen = [], set()
    with ThreadPoolExecutor(max_workers=6) as pool:
        for name, items in pool.map(fetch, sources):
            for item in items:
                if item.get("status", 0) != 0 or item.get("id") in seen:
                    continue
                task = normalize(item, name, local, today)
                if task:
                    seen.add(task["id"])
                    scheduled.append(task)
    scheduled.sort(key=sort_key)
    done = {}
    if done_days:
        here = zone(local, "UTC")
        start = datetime.combine(today - timedelta(days=done_days - 1), time(), here)
        try:
            items = completed_between(api, start, datetime.combine(today + timedelta(days=1), time(), here))
            done["done"] = finished(items, names, here)
        except Failure:
            pass  # Without it the panel keeps what it had.
    return {
        # "tasks" is today's work; "scheduled" feeds the calendar, future included.
        "tasks": [task for task in scheduled if task["date"] <= today.isoformat()],
        "scheduled": scheduled,
        "projects": [{"id": p["id"], "name": p.get("name") or "", "color": p.get("color") or ""}
                     for p in projects if p.get("permission", "write") not in ("read", "comment")],
        "today": today.isoformat(),
        "timeZone": local,
        "fetchedAt": milliseconds(now),
        "partialError": "\n".join(errors),
        **done,
    }


def completed_between(api: Api, start: datetime, end: datetime) -> list[dict]:
    """Tasks completed in [start, end); a full answer is asked again in halves."""
    value = api.request("POST", "/task/completed", {
        "startDate": format_stamp(start), "endDate": format_stamp(end - timedelta(seconds=1))})
    items = [t for t in value if isinstance(t, dict)] if isinstance(value, list) else []
    if len(items) < COMPLETED_LIMIT or end - start <= timedelta(days=1):
        return items
    middle = start + (end - start) / 2
    return completed_between(api, start, middle) + completed_between(api, middle, end)


def finished(items: list[dict], names: dict, here) -> list[dict]:
    """Shape completed tasks for QML, by the local moment they were done."""
    completed, seen = [], set()
    for item in items:
        moment = parse_stamp(item.get("completedTime"))
        key = (item.get("id"), item.get("completedTime"))
        if moment is None or key in seen:
            continue
        seen.add(key)
        moment = moment.astimezone(here)
        project = str(item.get("projectId") or "")
        priority = item.get("priority", 0)
        completed.append({
            "id": str(item.get("id") or ""),
            "title": item.get("title") or "",
            "projectName": names.get(project) or ("Bandeja de entrada" if project.startswith("inbox") else ""),
            "priority": priority if priority in PRIORITIES else 0,
            "allDay": False,
            "date": moment.date().isoformat(),
            "time": moment.strftime("%H:%M"),
        })
    return sorted(completed, key=lambda t: (t["date"], t["time"]))


def command_completed(api: Api, year: str, local: str) -> dict:
    """What was finished in a calendar year, by the local day it was done."""
    if not re.fullmatch(r"20\d\d", year):
        raise Failure("Año no válido")
    year = int(year)
    here = zone(local, "UTC")
    names = {p["id"]: p.get("name") or "" for p in api.projects()}
    edges = [datetime(year, month, 1, tzinfo=here) for month in range(1, 13)]
    edges.append(datetime(year + 1, 1, 1, tzinfo=here))
    with ThreadPoolExecutor(max_workers=4) as pool:
        months = list(pool.map(lambda n: completed_between(api, edges[n], edges[n + 1]), range(12)))
    completed = finished([task for month in months for task in month], names, here)
    return {"year": year, "completed": [t for t in completed if t["date"].startswith(str(year))]}


WEEKDAYS = ("SU", "MO", "TU", "WE", "TH", "FR", "SA")  # JavaScript's getDay order.
CHECKED = 2  # Check-in status TickTick writes for a reached goal; 1 is "failed".


def number(value, fallback: float = 0) -> float:
    try:
        result = float(value)
    except (TypeError, ValueError):
        return fallback
    return result if 0 <= result < 1e9 else fallback


def stamp_day(value) -> str:
    """YYYYMMDD (number or text) -> "YYYY-MM-DD", or "" if it is not a day."""
    digits = re.sub(r"\D", "", str(value or ""))[:8]
    try:
        return datetime.strptime(digits, "%Y%m%d").date().isoformat() if len(digits) == 8 else ""
    except ValueError:
        return ""


def habit_schedule(rule: str) -> dict:
    """The parts of a habit's RRULE that decide which days it is due."""
    parts = dict(p.split("=", 1) for p in str(rule or "").removeprefix("RRULE:").split(";") if "=" in p)
    times = int(number(parts.get("TT_TIMES"))) if parts.get("FREQ") == "WEEKLY" else 0
    days = [] if times else sorted({WEEKDAYS.index(d) for d in parts.get("BYDAY", "").split(",") if d in WEEKDAYS})
    every = int(number(parts.get("INTERVAL"), 1)) if parts.get("FREQ") == "DAILY" else 1
    return {"weekdays": days, "interval": max(1, every), "timesPerWeek": times}


def command_habits(api: Api, year: str, local: str) -> dict:
    """Active habits with their check-ins of a year and the one before, so a
    streak does not stop on January 1st."""
    if not re.fullmatch(r"20\d\d", year):
        raise Failure("Año no válido")
    year = int(year)
    value = api.request("GET", "/habit")
    habits = [h for h in value if isinstance(h, dict) and ID.match(str(h.get("id", "")))
              and not h.get("status") and not h.get("archivedTime")] if isinstance(value, list) else []
    habits.sort(key=lambda h: number(h.get("sortOrder")))
    checkins: dict[str, dict] = {h["id"]: {} for h in habits}
    if habits:
        found = api.request("GET", f"/habit/checkins?habitIds={','.join(checkins)}"
                                   f"&from={year - 1}0101&to={year}1231")
        for document in found if isinstance(found, list) else []:
            days = checkins.get(document.get("habitId"))
            if days is None:
                continue
            for entry in document.get("checkins") or []:
                day, done, goal = stamp_day(entry.get("stamp")), number(entry.get("value")), number(entry.get("goal"), 1)
                if day:
                    status = entry.get("status")
                    days[day] = {"value": done, "done": status == CHECKED or status != 1 and goal > 0 and done >= goal}
    here = zone(local, "UTC")
    result = []
    for habit in habits:
        created = parse_stamp(habit.get("createdTime"))
        start = stamp_day(habit.get("targetStartDate")) or (created.astimezone(here).date().isoformat() if created else "")
        numeric = habit.get("type") not in (None, "Boolean")
        result.append({
            "id": habit["id"],
            "name": habit.get("name") or "",
            "icon": habit.get("iconRes") or "",
            "color": habit.get("color") or "",
            "numeric": numeric,
            "goal": number(habit.get("goal"), 1) or 1,
            "step": number(habit.get("step")) or 1,
            "unit": habit.get("unit") or "",
            "total": int(number(habit.get("totalCheckIns"))),
            "start": start,
            "skip": [d for d in map(stamp_day, habit.get("exDates") or []) if d],
            "checkins": checkins[habit["id"]],
            **habit_schedule(habit.get("repeatRule")),
        })
    return {"year": year, "habits": result}


# ---------------------------------------------------------------------- focus
POMODORO, TIMING = 0, 1


def focus_stamp(moment: datetime) -> str:
    return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S+0000")  # Without milliseconds here.


def focuses(api: Api, kind: int, start: datetime, end: datetime) -> list[dict]:
    query = urllib.parse.urlencode({"from": focus_stamp(start), "to": focus_stamp(end), "type": kind})
    value = api.request("GET", "/focus?" + query)
    return [f for f in value if isinstance(f, dict)] if isinstance(value, list) else []


def command_focus(api: Api, local: str, now: datetime) -> dict:
    """Today's focus time, from this timer or from TickTick's."""
    here = zone(local, "UTC")
    today = local_today(local, now)
    start = datetime.combine(today, time(), here)
    items = [f for kind in (POMODORO, TIMING) for f in focuses(api, kind, start, start + timedelta(days=1))]
    return {"today": today.isoformat(), "seconds": int(sum(max(0, number(f.get("duration"))) for f in items)), "sessions": len(items)}


def command_focused(api: Api, payload: dict, local: str, now: datetime) -> dict:
    """Record a finished session once, even if an earlier answer was lost."""
    start, end, pause = (payload.get(key, 0) for key in ("start", "end", "pause"))
    if not all(isinstance(value, (int, float)) for value in (start, end, pause)):
        raise Failure("Sesión de enfoque no válida")
    pause = int(pause)
    seconds = int((end - start) / 1000) - pause
    if start <= 0 or pause < 0 or not 0 < seconds <= 86400 or end > milliseconds(now) + 60000:
        raise Failure("Sesión de enfoque no válida")
    here = zone(local, "UTC")
    begin, finish = (datetime.fromtimestamp(int(value / 1000), here) for value in (start, end))
    for other in focuses(api, POMODORO, begin - timedelta(minutes=1), finish + timedelta(minutes=1)):
        if parse_stamp(other.get("startTime")) == begin:
            return {"focusId": other.get("id") or ""}
    body = {"type": POMODORO, "startTime": focus_stamp(begin), "endTime": focus_stamp(finish),
            "duration": seconds, "pauseDuration": pause}
    if payload.get("taskId"):
        body["taskId"] = require_id(payload["taskId"])
    created = api.request("POST", "/focus", body)
    return {"focusId": (created.get("id") or "") if isinstance(created, dict) else ""}


# ----------------------------------------------------------------- countdowns
def countdown_cache() -> Path:
    base = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    return base / "quickshell/ticktick/countdowns.json"


def read_countdown_cache() -> list | None:
    try:
        value = json.loads(countdown_cache().read_text())
    except (OSError, ValueError):
        return None
    return value if isinstance(value, list) else None


def write_countdown_cache(value: list) -> None:
    """Keeps the last answer, so the desktop still counts without a connection."""
    path = countdown_cache()
    temporary = path.with_name(f".{path.name}.{os.getpid()}")
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        with open(os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as target:
            json.dump(value, target, ensure_ascii=False)
        temporary.replace(path)
    except OSError:
        pass  # Only the offline copy is lost.


def repeat_rule(flag, yearly: bool) -> dict:
    """An RRULE as {"FREQ": ..., "INTERVAL": int, ...}; {} when it does not repeat."""
    text = str(flag or "").upper()
    if not text.startswith("RRULE:"):
        # TickTick marks a day kept every year without a rule of its own.
        return {"FREQ": "YEARLY", "INTERVAL": 1} if yearly and not text else {}
    rule: dict = dict(p.split("=", 1) for p in text.removeprefix("RRULE:").split(";") if "=" in p)
    if rule.get("FREQ") not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY"):
        return {}
    rule["INTERVAL"] = max(1, int(number(rule.get("INTERVAL"), 1)))
    return rule


def month_days(rule: dict, day: date, fallback: int) -> set[int]:
    """The days of `day`'s month that a MONTHLY or YEARLY rule names."""
    last = ((day.replace(day=28) + timedelta(days=4)).replace(day=1) - timedelta(days=1)).day
    named = set()
    for token in filter(None, rule.get("BYDAY", "").split(",")):
        match = re.fullmatch(r"([+-]?\d)?(SU|MO|TU|WE|TH|FR|SA)", token)
        if not match:
            continue
        first = day.replace(day=1)
        offset = (WEEKDAYS.index(match[2]) - first.isoweekday()) % 7
        same = list(range(1 + offset, last + 1, 7))
        order = int(match[1] or 0)
        named.update(same if not order else same[order - 1:order] if order > 0 else same[order:][:1])
    if named:
        return named
    wanted = [int(d) for d in rule.get("BYMONTHDAY", "").split(",") if re.fullmatch(r"-?\d{1,2}", d)] or [fallback]
    if rule["FREQ"] == "YEARLY":  # February 29th falls on the 28th in other years.
        return {min(d, last) if d > 0 else last + 1 + d for d in wanted}
    return {d if d > 0 else last + 1 + d for d in wanted}


def occurs(rule: dict, start: date, day: date) -> bool:
    freq, every = rule["FREQ"], rule["INTERVAL"]
    if freq == "DAILY":
        return (day - start).days % every == 0
    if freq == "WEEKLY":
        days = {WEEKDAYS.index(d) for d in rule.get("BYDAY", "").split(",") if d in WEEKDAYS} or {start.isoweekday() % 7}
        monday = lambda d: d - timedelta(days=d.weekday())
        return day.isoweekday() % 7 in days and (monday(day) - monday(start)).days // 7 % every == 0
    if freq == "MONTHLY":
        months = (day.year - start.year) * 12 + day.month - start.month
        return months % every == 0 and day.day in month_days(rule, day, start.day)
    months = {int(m) for m in rule.get("BYMONTH", "").split(",") if m.isdigit()} or {start.month}
    return (day.year - start.year) % every == 0 and day.month in months and day.day in month_days(rule, day, start.day)


def countdown_span(rule: dict, start: date, today: date) -> tuple[date, date | None]:
    """The day being counted to and the occurrence before it."""
    if not rule:
        return start, None
    until = stamp_day(rule.get("UNTIL"))
    end = date.fromisoformat(until) if until else date.max
    # Long enough for a February 29th or an every-few-years rule.
    reach = 366 * (8 if rule["FREQ"] != "YEARLY" else max(8, 2 * rule["INTERVAL"]))
    first = max(start, today)
    target = None
    for offset in range(reach):
        day = first + timedelta(days=offset)
        if day > end:
            break
        if occurs(rule, start, day):
            target = day
            break
    previous = None
    day = (target or min(first, end)) - timedelta(days=1 if target else 0)
    for _ in range(reach):
        if day < start:
            break
        if occurs(rule, start, day):
            previous = day
            break
        day -= timedelta(days=1)
    if target:
        return target, previous
    return previous or start, None  # The rule is over: count from its last day.


def countdown_items(value: list, local: str, today: date) -> list[dict]:
    here = zone(local, "UTC")
    items = []
    for entry in value:
        if not isinstance(entry, dict) or not ID.match(str(entry.get("id", ""))) or entry.get("status"):
            continue
        first = stamp_day(entry.get("date"))
        if not first:
            continue
        rule = repeat_rule(entry.get("repeatFlag"), entry.get("ignoreYear") is True)
        target, previous = countdown_span(rule, date.fromisoformat(first), today)
        created = parse_stamp(entry.get("createdTime"))
        start = previous or (created.astimezone(here).date() if created else today)
        days, span = (target - today).days, (target - start).days
        color = str(entry.get("color") or "")
        items.append({
            "id": entry["id"],
            "name": str(entry.get("name") or ""),
            "color": color if re.fullmatch(r"#[0-9A-Fa-f]{6}", color) else "",
            "icon": str(entry.get("iconRes") or ""),
            "remark": str(entry.get("remark") or ""),
            "date": target.isoformat(),
            "days": days,  # Negative once the day has passed.
            "repeats": bool(rule),
            "progress": 1 if days <= 0 else round(min(1, max(0, (today - start).days / span)), 4) if span > 0 else 0,
            "order": entry.get("sortOrder") if isinstance(entry.get("sortOrder"), (int, float)) else 0,
        })
    # Nearest first; the ones already past go last, the latest first.
    items.sort(key=lambda c: (c["days"] < 0, abs(c["days"]), c["order"]))
    for item in items:
        del item["order"]
    return items


def command_countdowns(api: Api | None, mode: str, local: str, now: datetime) -> dict:
    today = local_today(local, now)
    offline = ""
    if mode == "cached":
        value = read_countdown_cache() or []
    else:
        try:
            value = (api or Api(read_token())).request("GET", "/countdown")
            if value is None:
                value = []
            if not isinstance(value, list):
                raise Failure("No se pudieron leer las cuentas regresivas de TickTick")
            write_countdown_cache(value)
        except Failure as error:
            value = None if error.code else read_countdown_cache()
            if value is None:
                raise
            offline = str(error)
    return {"today": today.isoformat(), "offline": offline, "countdowns": countdown_items(value, local, today)}


def command_checkin(api: Api, payload: dict, local: str, now: datetime) -> dict:
    habit = require_id(payload.get("habitId"), "hábito")
    try:
        day = date.fromisoformat(str(payload.get("date")))
    except ValueError:
        raise Failure("Fecha no válida")
    if day > local_today(local, now):
        raise Failure("No se puede marcar un día futuro")
    value, goal = number(payload.get("value"), -1), number(payload.get("goal"))
    if value < 0 or goal <= 0:
        raise Failure("Registro de hábito no válido")
    api.request("POST", f"/habit/{habit}/checkin", {
        "stamp": int(day.strftime("%Y%m%d")), "value": value, "goal": goal,
        "status": CHECKED if value >= goal else 0})
    return {"habitId": habit, "date": day.isoformat()}


def command_create(api: Api, payload: dict, local: str, now: datetime) -> dict:
    body = {"title": text_field(payload, "title", 512, required=True)}
    content = text_field(payload, "content", 20000)
    if content:
        body["content"] = content
    priority = priority_field(payload)
    if priority is not None:
        body["priority"] = priority
    if payload.get("projectId"):
        body["projectId"] = require_id(payload["projectId"], "lista")
    day = payload.get("date", local_today(local, now).isoformat())
    fields = schedule(day, payload.get("time") or "", local)
    body.update({k: v for k, v in fields.items() if v is not None and k != "reminders"})
    reminders = reminders_field(payload)
    if reminders and day:
        body["reminders"] = reminders
    created = api.request("POST", "/task", body)
    if not isinstance(created, dict) or not ID.match(str(created.get("id", ""))):
        raise Failure("TickTick no confirmó la creación. Revisa la app antes de repetirla")
    return {"task": normalize(created, "", local, local_today(local, now))}


def command_update(api: Api, payload: dict, local: str, now: datetime) -> dict:
    task_id, project = require_id(payload.get("id")), require_id(payload.get("projectId"), "lista")
    current = api.task(project, task_id)
    patch = {"id": task_id, "projectId": project}
    for key, limit in (("title", 512), ("content", 20000)):
        value = text_field(payload, key, limit, required=key == "title" and key in payload)
        if value is not None:
            patch[key] = value
    priority = priority_field(payload)
    if priority is not None:
        patch["priority"] = priority
    if "date" in payload or "time" in payload:
        start, due = parse_stamp(current.get("startDate")), parse_stamp(current.get("dueDate"))
        duration = due - start if start and due and due > start and not current.get("isAllDay") else timedelta()
        existing = normalize(current, "", local, local_today(local, now))
        day = payload.get("date", existing["date"] if existing else "")
        clock = payload.get("time", existing["time"] if existing else "")
        patch.update(schedule(day, clock, local, duration))
        if not day:
            patch.pop("timeZone", None)
        else:
            patch.pop("reminders", None)  # Unchanged unless the payload sets them.
    reminders = reminders_field(payload)
    if reminders is not None:
        patch["reminders"] = reminders
    updated = api.request("POST", f"/task/{task_id}", patch)
    result = updated if isinstance(updated, dict) and updated.get("id") == task_id else api.task(project, task_id)
    return {"task": normalize(result, "", local, local_today(local, now))}


def command_complete(api: Api, payload: dict, *_):
    task_id, project = require_id(payload.get("id")), require_id(payload.get("projectId"), "lista")
    api.request("POST", f"/project/{project}/task/{task_id}/complete")
    return {"id": task_id}


def command_delete(api: Api, payload: dict, *_):
    task_id, project = require_id(payload.get("id")), require_id(payload.get("projectId"), "lista")
    api.request("DELETE", f"/project/{project}/task/{task_id}")
    return {"id": task_id}


COMMANDS = {"create": command_create, "update": command_update,
            "complete": command_complete, "delete": command_delete,
            "checkin": command_checkin, "focused": command_focused}


def done_days(options: list[str]) -> int:
    """`done N`: how many days of finished tasks `today` brings."""
    return int(options[1]) if len(options) == 2 and options[0] == "done" and re.fullmatch(r"[1-9]|[12]\d|30", options[1]) else 0


def run(argv: list[str], api: Api | None = None, now: datetime | None = None, stdin=None) -> dict:
    if not argv or argv[0] not in ("today", "completed", "habits", "countdowns", "focus", "connect", *COMMANDS):
        raise SystemExit(__doc__)
    local = local_zone_name()
    now = now or datetime.now(timezone.utc)
    try:
        if argv[0] == "connect":
            return {"version": 1, "ok": True, "error": "", **command_connect(stdin or sys.stdin)}
        if argv[0] == "countdowns":
            return {"version": 1, "ok": True, "error": "",
                    **command_countdowns(api, argv[1] if len(argv) > 1 else "", local, now)}
        api = api or Api(read_token())
        if argv[0] == "today":
            result = command_today(api, local, now, done_days(argv[1:]))
        elif argv[0] == "focus":
            result = command_focus(api, local, now)
        elif argv[0] == "completed":
            result = command_completed(api, argv[1] if len(argv) > 1 else "", local)
        elif argv[0] == "habits":
            result = command_habits(api, argv[1] if len(argv) > 1 else "", local)
        else:
            try:
                payload = json.loads(argv[1]) if len(argv) > 1 else {}
            except ValueError:
                raise Failure("Datos de la tarea inválidos")
            if not isinstance(payload, dict):
                raise Failure("Datos de la tarea inválidos")
            result = COMMANDS[argv[0]](api, payload, local, now)
        return {"version": 1, "ok": True, "error": "", **result}
    except Failure as error:
        return {"version": 1, "ok": False, "error": str(error), "code": error.code}


if __name__ == "__main__":
    print(json.dumps(run(sys.argv[1:]), ensure_ascii=False))
