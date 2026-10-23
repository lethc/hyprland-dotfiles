"""Read-only system and battery measurements for the bar popups."""
import json
import os
from pathlib import Path
import platform
import shutil
import sys
import time


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ''


def number(path):
    try:
        return float(read(path))
    except ValueError:
        return None


def gib(n):
    return f'{n / 1024**3:.1f} GiB'


def duration(seconds):
    return f'{int(seconds)//3600}h {int(seconds)%3600//60}m'


def row(label, value, progress=-1):
    return dict(label=label, value=value, progress=progress)


def cpu_sample():
    values = list(map(int, read('/proc/stat').splitlines()[0].split()[1:9]))
    return sum(values), values[3] + values[4]


def system():
    total1, idle1 = cpu_sample()
    time.sleep(0.25)
    total2, idle2 = cpu_sample()
    cpu = max(0, min(100, 100 * (1 - (idle2-idle1)/max(1,total2-total1))))
    mem = {}
    for line in read('/proc/meminfo').splitlines():
        key, value = line.split(':', 1)
        mem[key] = int(value.split()[0])*1024
    used = mem['MemTotal']-mem['MemAvailable']
    swap = mem['SwapTotal']-mem['SwapFree']
    rows = [row('Uso de CPU', f'{cpu:.0f}% · {os.cpu_count()} hilos', cpu/100),
            row('Uso de RAM', f'{gib(used)} / {gib(mem["MemTotal"])} · {100*used/mem["MemTotal"]:.0f}%', used/mem['MemTotal']),
            row('RAM disponible', gib(mem['MemAvailable'])),
            row('Intercambio', f'{gib(swap)} / {gib(mem["SwapTotal"])}' if mem['SwapTotal'] else 'No configurado', swap/mem['SwapTotal'] if mem['SwapTotal'] else -1)]
    for label, path in [('Disco del sistema', '/'), ('Disco personal', str(Path.home()))]:
        if label == 'Disco personal' and os.stat(path).st_dev == os.stat('/').st_dev:
            continue
        disk = shutil.disk_usage(path)
        rows.append(row(label, f'{gib(disk.used)} / {gib(disk.total)}',disk.used/disk.total))
    temperatures = []
    for sensor in Path('/sys/class/hwmon').glob('hwmon*'):
        if read(sensor/'name') in ('coretemp','k10temp','zenpower','cpu_thermal'):
            temperatures += [v/1000 for p in sensor.glob('temp*_input') if (v := number(p)) is not None]
    if temperatures:
        rows.append(row('Temperatura de CPU', f'{max(temperatures):.0f} °C'))
    rows += [row('Carga media · 1 / 5 / 15 min', ' / '.join(read('/proc/loadavg').split()[:3])),
             row('Tiempo activo', duration(float(read('/proc/uptime').split()[0]))),
             row('Núcleo', platform.release())]
    model = next((line.split(':',1)[1].strip() for line in read('/proc/cpuinfo').splitlines() if line.startswith('model name')), platform.machine())
    return {'subtitle': model, 'rows': rows}


def battery():
    rows = []
    supplies = list(Path('/sys/class/power_supply').glob('*'))
    online = [number(p/'online') for p in supplies if read(p/'type') != 'Battery']
    power = 'Conectado a la corriente' if 1 in online else 'Usando la batería' if 0 in online else 'Fuente de energía no disponible'
    for p in supplies:
        if read(p/'type') != 'Battery' or number(p/'present') == 0:
            continue
        capacity = number(p/'capacity')
        raw_status = read(p/'status') or 'Unknown'
        status = {'Charging': 'Cargando', 'Discharging': 'Descargando', 'Full': 'Completa',
                  'Not charging': 'Sin cargar', 'Unknown': 'Desconocido'}.get(raw_status, raw_status)
        rows.append(row(p.name + ' · ' + status, f'{capacity:.0f}%' if capacity is not None else 'Unavailable', capacity/100 if capacity is not None else -1))
        full, design, now, rate = [number(p/name) for name in ('energy_full','energy_full_design','energy_now','power_now')]
        charge_full, charge_design = number(p/'charge_full'), number(p/'charge_full_design')
        health = full/design if full is not None and design else charge_full/charge_design if charge_full is not None and charge_design else None
        rows.append(row('Salud de la batería', f'{health*100:.1f}% de la capacidad original' if health is not None else 'No informado'))
        if full is not None and now is not None:
            rows.append(row('Energía almacenada', f'{now/1e6:.1f} / {full/1e6:.1f} Wh'))
        if rate is None:
            current, voltage = number(p/'current_now'), number(p/'voltage_now')
            if current is not None and voltage is not None:
                rate = abs(current*voltage)/1e6
        rows.append(row('Consumo' if raw_status == 'Discharging' else 'Potencia de carga', f'{abs(rate)/1e6:.1f} W' if rate is not None else 'No informado'))
        estimate = None
        if rate and full is not None and now is not None:
            estimate = ((full-now) if raw_status == 'Charging' else now)/abs(rate)*3600
        label = 'Hasta completar · estimado' if raw_status == 'Charging' else 'Tiempo restante · estimado'
        if raw_status in ('Charging','Discharging'):
            rows.append(row(label, duration(max(0,estimate)) if estimate is not None else 'Calculando / no informado'))
        cycles = number(p/'cycle_count')
        rows.append(row('Ciclos de carga', str(int(cycles)) if cycles is not None and cycles >= 0 else 'No informado'))
        model = read(p/'model_name')
        if model:
            rows.append(row('Modelo de batería', model))
    return {'subtitle': power, 'rows': rows or [row('Batería', 'No se detectó ninguna batería')]}


if __name__ == '__main__':
    try:
        print(json.dumps(battery() if sys.argv[1:] == ['battery'] else system()))
    except (OSError, ValueError, KeyError, IndexError):
        print(json.dumps({'subtitle': 'No se pudo leer la información del sistema', 'rows': []}))
