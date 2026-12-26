import importlib.util
import json
import os
from datetime import date, datetime, timezone
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("ticktick", Path(__file__).parents[1] / "scripts/ticktick.py")
tt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tt)

LIMA = "America/Lima"  # UTC-5, no DST
NOW = datetime(2026, 11, 10, 15, 0, tzinfo=timezone.utc)  # 10:00 in Lima


class FakeApi:
    def __init__(self, projects=(), tasks=None, task=None):
        self._projects, self._tasks, self._task = list(projects), tasks or {}, task
        self.calls = []

    def projects(self):
        return self._projects

    def project_tasks(self, project):
        if project not in self._tasks:
            raise tt.Failure("TickTick no encuentra esta tarea o lista")
        return self._tasks[project]

    def task(self, project, task_id):
        return dict(self._task, id=task_id, projectId=project)

    def request(self, method, path, body=None):
        self.calls.append((method, path, body))
        if method == "POST" and path == "/task":
            return dict(body, id="new1", projectId=body.get("projectId", "inbox9"))
        if method == "POST" and path.startswith("/task/"):
            return dict(self._task, **body)
        return None


def run(argv, api):
    with patch.object(tt, "local_zone_name", return_value=LIMA):
        return tt.run(argv, api=api, now=NOW)


class NormalizeTests(unittest.TestCase):
    today = NOW.date()

    def test_all_day_task_uses_the_tasks_zone_midnight(self):
        task = tt.normalize({"id": "a", "isAllDay": True, "timeZone": LIMA,
                             "startDate": "2026-11-10T05:00:00.000+0000",
                             "dueDate": "2026-11-10T05:00:00.000+0000"}, "P", LIMA, self.today)
        self.assertEqual((task["date"], task["time"], task["overdue"]), ("2026-11-10", "", False))

    def test_timed_task_shows_local_clock_range_and_absolute_alerts(self):
        task = tt.normalize({"id": "a", "startDate": "2026-11-10T20:30:00+0000",
                             "dueDate": "2026-11-10T21:00:00+0000",
                             "reminders": ["TRIGGER:-PT15M", "TRIGGER:PT0S", "bogus"]}, "P", LIMA, self.today)
        self.assertEqual((task["time"], task["until"]), ("15:30", "16:00"))
        start = int(datetime(2026, 11, 10, 20, 30, tzinfo=timezone.utc).timestamp() * 1000)
        self.assertEqual(task["startsAt"], start)
        self.assertEqual(task["alerts"], [start - 15 * 60000, start])

    def test_all_day_reminder_is_an_offset_from_local_midnight(self):
        task = tt.normalize({"id": "a", "isAllDay": True, "timeZone": LIMA,
                             "startDate": "2026-11-10T05:00:00.000+0000", "reminders": ["TRIGGER:P0DT9H0M0S"]},
                            "P", LIMA, self.today)
        self.assertEqual(task["alerts"], [int(datetime(2026, 11, 10, 14, tzinfo=timezone.utc).timestamp() * 1000)])

    def test_undated_tasks_are_skipped_and_old_ones_are_overdue(self):
        self.assertIsNone(tt.normalize({"id": "a"}, "P", LIMA, self.today))
        old = tt.normalize({"id": "a", "dueDate": "2026-11-08T15:00:00+0000"}, "P", LIMA, self.today)
        self.assertTrue(old["overdue"])

    def test_late_evening_utc_stamp_stays_on_the_local_day(self):
        # 02:00 UTC on the 11th is 21:00 on the 10th in Lima.
        task = tt.normalize({"id": "a", "startDate": "2026-11-11T02:00:00+0000"}, "P", LIMA, self.today)
        self.assertEqual((task["date"], task["time"]), ("2026-11-10", "21:00"))


class ReminderTests(unittest.TestCase):
    def test_trigger_round_trip(self):
        for minutes in [0, -5, -30, -60, -1440, -900, 540, -90]:
            trigger = tt.format_trigger(minutes)
            self.assertEqual(int(tt.trigger_offset(trigger).total_seconds() // 60), minutes, trigger)
        self.assertEqual(tt.format_trigger(0), "TRIGGER:PT0S")
        self.assertEqual(tt.format_trigger(-1440), "TRIGGER:-P1DT0H0M0S")

    def test_normalize_exposes_offsets(self):
        task = tt.normalize({"id": "a", "startDate": "2026-11-10T20:30:00+0000",
                             "reminders": ["TRIGGER:-PT15M", "TRIGGER:PT0S"]}, "P", LIMA, NOW.date())
        self.assertEqual(task["reminders"], [-15, 0])

    def test_create_and_update_send_reminders(self):
        api = FakeApi()
        run(["create", '{"title":"x","time":"16:00","reminders":[0,-30,-30]}'], api)
        self.assertEqual(api.calls[0][2]["reminders"], ["TRIGGER:-P0DT0H30M0S", "TRIGGER:PT0S"])
        api = FakeApi(task={"title": "x", "startDate": "2026-11-10T16:00:00+0000", "reminders": ["TRIGGER:PT0S"]})
        run(["update", '{"id":"t1","projectId":"p1","time":"18:00"}'], api)
        self.assertNotIn("reminders", api.calls[0][2])  # Moving the time keeps them.
        run(["update", '{"id":"t1","projectId":"p1","reminders":[]}'], api)
        self.assertEqual(api.calls[1][2]["reminders"], [])

    def test_invalid_reminders_are_rejected(self):
        for value in ['"x"', '[true]', '[1.5]', '[999999]', '[0,1,2,3,4,5]']:
            api = FakeApi()
            result = run(["create", '{"title":"x","reminders":%s}' % value], api)
            self.assertFalse(result["ok"], value)
            self.assertEqual(api.calls, [])


class CommandTests(unittest.TestCase):
    def test_today_merges_inbox_and_lists_filters_future_completed_and_notes(self):
        api = FakeApi(
            projects=[{"id": "p1", "name": "Trabajo"}, {"id": "n1", "name": "Notas", "kind": "NOTE"},
                      {"id": "c1", "name": "Archivada", "closed": True}, {"id": "r1", "name": "Leer", "permission": "read"}],
            tasks={"inbox": [{"id": "i1", "title": "b", "startDate": "2026-11-10T22:00:00+0000"}],
                   "p1": [{"id": "t1", "title": "a", "startDate": "2026-11-10T16:00:00+0000"},
                          {"id": "t2", "title": "future", "startDate": "2026-11-12T16:00:00+0000"},
                          {"id": "t3", "title": "done", "status": 2, "startDate": "2026-11-10T16:00:00+0000"},
                          {"id": "t4", "title": "late", "dueDate": "2026-11-01T16:00:00+0000"},
                          {"id": "t5", "title": "undated"}],
                   "r1": []})
        result = run(["today"], api)
        self.assertTrue(result["ok"], result)
        self.assertEqual([t["id"] for t in result["tasks"]], ["t4", "t1", "i1"])
        self.assertEqual(result["tasks"][2]["projectName"], "Bandeja de entrada")
        # The calendar also gets what comes after today.
        later = [t for t in result["scheduled"] if t["date"] > result["today"]]
        self.assertTrue(later)
        self.assertEqual(len(result["scheduled"]), len(result["tasks"]) + len(later))
        self.assertTrue(all(t["endDate"] >= t["date"] for t in result["scheduled"]))
        self.assertEqual([p["id"] for p in result["projects"]], ["p1"])
        self.assertEqual(result["today"], "2026-11-10")

    def test_today_can_bring_what_was_finished(self):
        class Day(FakeApi):
            def request(self, method, path, body=None):
                if path == "/task/completed":
                    if self.broken:
                        raise tt.Failure("x")
                    self.asked = body
                    return [{"id": "d", "projectId": "p1", "title": "Barrer", "priority": 5, "completedTime": "2026-11-10T15:00:00.000+0000"}]
                return super().request(method, path, body)

        api = Day(projects=[{"id": "p1", "name": "Casa"}], tasks={"p1": []})
        api.broken = False
        self.assertNotIn("done", run(["today"], api))
        self.assertNotIn("done", run(["today", "done", "99"], api))
        done, = run(["today", "done", "1"], api)["done"]
        self.assertEqual((done["id"], done["projectName"], done["priority"], done["date"]), ("d", "Casa", 5, "2026-11-10"))
        day = tt.parse_stamp(api.asked["startDate"])
        run(["today", "done", "7"], api)
        self.assertEqual((day - tt.parse_stamp(api.asked["startDate"])).days, 6)
        # A failure there does not lose the tasks.
        api.broken = True
        result = run(["today", "done", "1"], api)
        self.assertTrue(result["ok"])
        self.assertNotIn("done", result)

    def test_completed_year_is_grouped_by_local_day_and_splits_full_answers(self):
        queries = []

        class History:
            def projects(self):
                return [{"id": "p1", "name": "Casa"}]

            def request(self, method, path, body=None):
                queries.append((method, path, body))
                start = tt.parse_stamp(body["startDate"])
                end = tt.parse_stamp(body["endDate"])
                done = {"id": "a", "projectId": "p1", "title": "Barrer",
                        "completedTime": "2026-03-10T12:00:00.000+0000"}
                if not start <= tt.parse_stamp(done["completedTime"]) <= end:
                    return []
                # A whole month answers with the limit, so it is asked in halves.
                if (end - start).days > 20:
                    return [done] * tt.COMPLETED_LIMIT
                return [done]

        result = run(["completed", "2026"], History())
        self.assertTrue(result["ok"], result)
        self.assertEqual(len(result["completed"]), 1)
        self.assertEqual(result["completed"][0]["projectName"], "Casa")
        self.assertEqual(result["completed"][0]["date"], "2026-03-10")
        self.assertEqual(len(queries), 14)  # Twelve months and March again in two.
        self.assertTrue(all(q[1] == "/task/completed" for q in queries))
        self.assertFalse(run(["completed", "26x"], History())["ok"])

    def test_habits_come_with_their_schedule_and_check_ins(self):
        queries = []

        class Habits:
            def request(self, method, path, body=None):
                queries.append(path)
                if path == "/habit":
                    return [{"id": "h1", "name": "Leer", "iconRes": "habit_reading", "color": "#97E38B", "type": "Boolean", "goal": 1.0, "status": 0,
                             "repeatRule": "RRULE:FREQ=WEEKLY;BYDAY=MO,SU", "targetStartDate": 20260301,
                             "exDates": ["20260309"]},
                            {"id": "old", "name": "Archivado", "status": 1}]
                return [{"habitId": "h1", "checkins": [
                    {"stamp": 20260302, "value": 1.0, "goal": 1.0, "status": 2},
                    {"stamp": 20260308, "value": 1.0, "goal": 1.0, "status": 1}]}]

        result = run(["habits", "2026"], Habits())
        self.assertTrue(result["ok"], result)
        habit, = result["habits"]
        self.assertEqual((habit["weekdays"], habit["start"], habit["skip"]), ([0, 1], "2026-03-01", ["2026-03-09"]))
        self.assertEqual((habit["icon"], habit["color"]), ("habit_reading", "#97E38B"))
        self.assertTrue(habit["checkins"]["2026-03-02"]["done"])
        self.assertFalse(habit["checkins"]["2026-03-08"]["done"])  # Marked as failed.
        self.assertEqual(queries[1], "/habit/checkins?habitIds=h1&from=20250101&to=20261231")
        self.assertEqual(tt.habit_schedule("RRULE:FREQ=WEEKLY;TT_TIMES=3")["timesPerWeek"], 3)
        self.assertEqual(tt.habit_schedule("RRULE:FREQ=DAILY;INTERVAL=2")["interval"], 2)

    def test_focus_sessions_are_added_up_and_recorded_once(self):
        calls = []

        class Focus:
            stored = []

            def request(self, method, path, body=None):
                calls.append((method, path, body))
                if method == "POST":
                    self.stored.append({"id": "f1", **body})
                    return self.stored[-1]
                return [{"duration": 1500}, {"duration": 600}] if "type=0" in path and not self.stored else self.stored if "type=0" in path else []

        api = Focus()
        result = run(["focus"], api)
        self.assertEqual((result["seconds"], result["sessions"], result["today"]), (2100, 2, "2026-11-10"))
        self.assertIn("%2B0000", calls[0][1])  # The + of the zone must not become a space.
        end = tt.milliseconds(NOW) - 60000
        session = {"start": end - 35 * 60000, "end": end, "pause": 600, "taskId": "t1"}
        self.assertEqual(run(["focused", json.dumps(session)], api)["focusId"], "f1")
        body = calls[-1][2]
        self.assertEqual((body["type"], body["duration"], body["pauseDuration"], body["taskId"]), (0, 1500, 600, "t1"))
        self.assertRegex(body["startTime"], r"^2026-11-\d\dT\d\d:\d\d:\d\d\+0000$")
        # Sent again after an answer that got lost: it is already there.
        self.assertEqual(run(["focused", json.dumps(session)], api)["focusId"], "f1")
        self.assertEqual(len(api.stored), 1)
        for wrong in ({"end": session["start"]}, {"pause": -1}, {"end": end + 86400000}, {"start": "x"}, {"pause": 3000}):
            self.assertFalse(run(["focused", json.dumps({**session, **wrong})], api)["ok"], wrong)

    def test_countdowns_count_to_the_next_occurrence(self):
        def item(name, day, **extra):
            return {"id": name, "name": name, "date": day, "color": "#92D0FF", "status": 0,
                    "createdTime": "2025-12-06T12:00:00.000+0000", **extra}

        def span(rule, start, today, yearly=False):
            target, previous = tt.countdown_span(tt.repeat_rule(rule, yearly), date.fromisoformat(start), date.fromisoformat(today))
            return target.isoformat(), previous and previous.isoformat()

        self.assertEqual(span("RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=SA", "2025-07-12", "2026-12-25"), ("2026-12-26", "2026-12-19"))
        self.assertEqual(span("RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=SA", "2025-07-12", "2026-12-26"), ("2026-12-26", "2026-12-19"))
        self.assertEqual(span("RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO", "2026-01-05", "2026-01-06"), ("2026-01-19", "2026-01-05"))
        self.assertEqual(span("RRULE:FREQ=YEARLY;INTERVAL=1;BYMONTH=1;BYMONTHDAY=1", "2025-01-01", "2026-12-25"), ("2027-01-01", "2026-01-01"))
        self.assertEqual(span("RRULE:FREQ=YEARLY;BYMONTH=11;BYDAY=4TH", "2020-11-26", "2026-01-01"), ("2026-11-26", "2025-11-27"))
        self.assertEqual(span("RRULE:FREQ=YEARLY", "2024-02-29", "2026-01-01"), ("2026-02-28", "2025-02-28"))
        self.assertEqual(span("RRULE:FREQ=MONTHLY;BYMONTHDAY=-1", "2026-01-31", "2026-02-05"), ("2026-02-28", "2026-01-31"))
        self.assertEqual(span("RRULE:FREQ=MONTHLY;BYDAY=-1FR", "2026-01-30", "2026-02-05"), ("2026-02-27", "2026-01-30"))
        self.assertEqual(span("RRULE:FREQ=DAILY;INTERVAL=10", "2026-01-01", "2026-01-15"), ("2026-01-21", "2026-01-11"))
        self.assertEqual(span("RRULE:FREQ=DAILY;UNTIL=20260110", "2026-01-01", "2026-02-01"), ("2026-01-10", None))
        # Before its first day, and a day kept every year without a rule.
        self.assertEqual(span("RRULE:FREQ=WEEKLY;BYDAY=SA", "2026-03-07", "2026-01-01"), ("2026-03-07", None))
        self.assertEqual(span("", "2020-05-05", "2026-06-01", True), ("2027-05-05", "2026-05-05"))
        self.assertEqual(span("", "2020-05-05", "2026-06-01"), ("2020-05-05", None))

        items = tt.countdown_items([
            item("far", 20261225), item("past", 20251226), item("week", 20260110, color="red"), item("today", 20260105),
            item("archived", 20260110, status=1), item("undated", None), item("just", 20260104)], "UTC", date(2026, 1, 5))
        self.assertEqual([(c["name"], c["days"]) for c in items],
                         [("today", 0), ("week", 5), ("far", 354), ("just", -1), ("past", -10)])
        self.assertEqual((items[1]["color"], items[2]["color"]), ("", "#92D0FF"))
        self.assertAlmostEqual(items[1]["progress"], 30 / 35, places=3)  # Since the day it was created.
        self.assertEqual((items[0]["progress"], items[3]["progress"]), (1, 1))

    def test_countdowns_keep_a_private_copy_for_offline_use(self):
        class Answer:
            def request(self, method, path, body=None):
                assert (method, path) == ("GET", "/countdown")
                return [{"id": "c1", "name": "Viaje", "date": 20300101}]

        class Broken:
            def __init__(self, code=""):
                self.code = code

            def request(self, *_):
                raise tt.Failure("No se pudo contactar con TickTick", self.code)

        with tempfile.TemporaryDirectory() as directory, patch.dict(os.environ, {"XDG_CACHE_HOME": directory}):
            self.assertFalse(run(["countdowns"], Broken())["ok"])  # Nothing saved yet.
            self.assertEqual(run(["countdowns", "cached"], None)["countdowns"], [])
            self.assertEqual(run(["countdowns"], Answer())["countdowns"][0]["name"], "Viaje")
            self.assertEqual(tt.countdown_cache().stat().st_mode & 0o777, 0o600)
            offline = run(["countdowns"], Broken())
            self.assertEqual((offline["ok"], offline["countdowns"][0]["name"]), (True, "Viaje"))
            self.assertIn("contactar", offline["offline"])
            self.assertEqual(run(["countdowns", "cached"], None)["countdowns"][0]["name"], "Viaje")
            # A rejected token asks for a new one instead of hiding behind the copy.
            self.assertEqual(run(["countdowns"], Broken("unauthorized"))["code"], "unauthorized")

    def test_check_in_posts_the_day_and_refuses_the_future(self):
        posts = []

        class Habits:
            def request(self, method, path, body=None):
                posts.append((method, path, body))

        def check(**change):
            payload = {"habitId": "h1", "date": "2026-01-05", "value": 1, "goal": 1, **change}
            return run(["checkin", json.dumps(payload)], Habits())

        self.assertTrue(check()["ok"])
        self.assertTrue(check(value=0)["ok"])
        self.assertEqual(posts[0], ("POST", "/habit/h1/checkin",
                                    {"stamp": 20260105, "value": 1.0, "goal": 1.0, "status": 2}))
        self.assertEqual(posts[1][2]["status"], 0)
        for bad in ({"date": "2999-01-01"}, {"habitId": "../x"}, {"value": -1}, {"goal": 0}, {"date": "ayer"}):
            self.assertFalse(check(**bad)["ok"], bad)
        self.assertEqual(len(posts), 2)

    def test_one_failing_list_is_reported_without_losing_the_rest(self):
        api = FakeApi(projects=[{"id": "p1", "name": "Trabajo"}, {"id": "p2", "name": "Rota"}],
                      tasks={"inbox": [], "p1": [{"id": "t1", "startDate": "2026-11-10T16:00:00+0000"}]})
        result = run(["today"], api)
        self.assertEqual(len(result["tasks"]), 1)
        self.assertIn("Rota", result["partialError"])

    def test_create_timed_task_in_local_zone(self):
        api = FakeApi()
        result = run(["create", '{"title":"  Llamar  ","time":"16:45","projectId":"p1","priority":3}'], api)
        self.assertTrue(result["ok"], result)
        body = api.calls[0][2]
        self.assertEqual(body["title"], "Llamar")
        self.assertEqual(body["startDate"], "2026-11-10T21:45:00.000+0000")
        self.assertEqual((body["isAllDay"], body["timeZone"], body["priority"]), (False, LIMA, 3))

    def test_create_without_time_is_all_day_today_and_defaults_to_inbox(self):
        api = FakeApi()
        run(["create", '{"title":"Comprar pan"}'], api)
        body = api.calls[0][2]
        self.assertNotIn("projectId", body)
        self.assertEqual((body["isAllDay"], body["startDate"]), (True, "2026-11-10T05:00:00.000+0000"))

    def test_invalid_input_never_reaches_the_api(self):
        for payload in ['{"title":""}', '{"title":"x","time":"25:00"}', '{"title":"x","date":"2026-02-30"}',
                        '{"title":"x","projectId":"../etc"}', '{"title":"x","priority":2}', "[]", "nope"]:
            api = FakeApi()
            result = run(["create", payload], api)
            self.assertFalse(result["ok"], payload)
            self.assertEqual(api.calls, [], payload)

    def test_update_time_keeps_the_original_duration(self):
        api = FakeApi(task={"title": "Reunión", "startDate": "2026-11-10T16:00:00+0000",
                            "dueDate": "2026-11-10T17:30:00+0000", "isAllDay": False})
        result = run(["update", '{"id":"t1","projectId":"p1","time":"18:00"}'], api)
        self.assertTrue(result["ok"], result)
        body = api.calls[0][2]
        self.assertEqual((body["startDate"], body["dueDate"]),
                         ("2026-11-10T23:00:00.000+0000", "2026-11-11T00:30:00.000+0000"))
        self.assertNotIn("title", body)

    def test_update_to_all_day_and_rename(self):
        api = FakeApi(task={"title": "x", "startDate": "2026-11-10T16:00:00+0000", "isAllDay": False})
        run(["update", '{"id":"t1","projectId":"p1","title":"Nuevo","time":"","date":"2026-11-11"}'], api)
        body = api.calls[0][2]
        self.assertEqual((body["title"], body["isAllDay"], body["startDate"]),
                         ("Nuevo", True, "2026-11-11T05:00:00.000+0000"))

    def test_complete_and_delete_use_the_task_endpoints(self):
        api = FakeApi()
        self.assertTrue(run(["complete", '{"id":"t1","projectId":"p1"}'], api)["ok"])
        self.assertTrue(run(["delete", '{"id":"t1","projectId":"p1"}'], api)["ok"])
        self.assertEqual([c[:2] for c in api.calls], [("POST", "/project/p1/task/t1/complete"),
                                                    ("DELETE", "/project/p1/task/t1")])
        self.assertFalse(run(["delete", '{"id":"t1"}'], api)["ok"])

    def test_missing_token_is_a_readable_error(self):
        with patch.object(tt.subprocess, "run", return_value=tt.subprocess.CompletedProcess([], 1, "", "")), \
             patch.dict(tt.os.environ, {"TICKTICK_TOKEN": ""}), \
             patch.object(tt, "token_file", return_value=Path("/nonexistent/ticktick-token")), \
             patch.object(tt, "local_zone_name", return_value=LIMA):
            result = tt.run(["today"], now=NOW)
        self.assertFalse(result["ok"])
        self.assertEqual(result["code"], "no-token")

    def test_connect_validates_then_stores_the_stdin_token(self):
        import io
        api = FakeApi(projects=[{"id": "p1"}, {"id": "p2"}])
        with patch.object(tt, "Api", return_value=api) as make, patch.object(tt, "store_token") as store:
            result = tt.run(["connect"], stdin=io.StringIO("tok123\n"), now=NOW)
        self.assertEqual((result["ok"], result["lists"]), (True, 2))
        make.assert_called_once_with("tok123")
        store.assert_called_once_with("tok123")

    def test_connect_never_stores_a_rejected_or_malformed_token(self):
        import io

        class Rejecting(FakeApi):
            def projects(self):
                raise tt.Failure("x", "unauthorized")
        for token, api in [("bad token\n", FakeApi()), ("\n", FakeApi()), ("tok\n", Rejecting())]:
            with patch.object(tt, "Api", return_value=api), patch.object(tt, "store_token") as store:
                result = tt.run(["connect"], stdin=io.StringIO(token), now=NOW)
            self.assertFalse(result["ok"], token)
            self.assertEqual(result["code"], "no-token")
            store.assert_not_called()

    def test_store_token_passes_the_secret_on_stdin_in_the_inkwell_entry(self):
        with patch.object(tt.subprocess, "run", return_value=tt.subprocess.CompletedProcess([], 0, "", "")) as run_:
            tt.store_token("tok123")
        argv, kwargs = run_.call_args[0][0], run_.call_args[1]
        self.assertNotIn("tok123", argv)
        self.assertEqual(kwargs["input"], "tok123")
        self.assertEqual(argv[-4:], ["service", "obsidian-nvim-sync", "account", "ticktick-token"])

    def test_read_token_follows_inkwell_order_env_keyring_file(self):
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp) / "ticktick-token"
            file.write_text("fromfile\n")
            found = tt.subprocess.CompletedProcess([], 0, "fromkeyring\n", "")
            missing = tt.subprocess.CompletedProcess([], 1, "", "")
            with patch.object(tt, "token_file", return_value=file):
                with patch.dict(tt.os.environ, {"TICKTICK_TOKEN": "fromenv"}), \
                     patch.object(tt.subprocess, "run", return_value=found) as run_:
                    self.assertEqual(tt.read_token(), "fromenv")
                    run_.assert_not_called()
                with patch.dict(tt.os.environ, {"TICKTICK_TOKEN": ""}):
                    with patch.object(tt.subprocess, "run", return_value=found) as run_:
                        self.assertEqual(tt.read_token(), "fromkeyring")
                        self.assertEqual(run_.call_args[0][0],
                                         ["secret-tool", "lookup", "service", "obsidian-nvim-sync", "account", "ticktick-token"])
                    with patch.object(tt.subprocess, "run", return_value=missing):
                        self.assertEqual(tt.read_token(), "fromfile")
                    with patch.object(tt.subprocess, "run", side_effect=FileNotFoundError):
                        self.assertEqual(tt.read_token(), "fromfile")
                    file.unlink()
                    with patch.object(tt.subprocess, "run", side_effect=FileNotFoundError):
                        with self.assertRaises(tt.Failure) as error:
                            tt.read_token()
                        self.assertIn("secret-tool", str(error.exception))

if __name__ == "__main__":
    unittest.main()
