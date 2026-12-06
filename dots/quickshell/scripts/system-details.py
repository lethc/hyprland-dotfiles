"""Read-only battery measurements for the bar popup (CPU, RAM, disk and network: metric-details.py)."""
import json
from pathlib import Path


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


def duration(seconds):
    return f'{int(seconds)//3600}h {int(seconds)%3600//60}m'


def row(label, value, progress=-1):
    return dict(label=label, value=value, progress=progress)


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
        print(json.dumps(battery()))
    except (OSError, ValueError, KeyError, IndexError):
        print(json.dumps({'subtitle': 'No se pudo leer la información del sistema', 'rows': []}))
