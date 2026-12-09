import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('bluetooth_control', Path(__file__).parents[1] / 'scripts/bluetooth-control.py')
bt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bt)

MAC = 'AA:BB:CC:DD:EE:FF'
KEY = MAC.replace(':', '_')


def info(connected=True, bredr=True, le=True, audio=True):
    lines = [f'Device {MAC} (public)', '\tName: Q20i', '\tAlias: soundcore Q20i', f'\tIcon: {"audio-headset" if audio else "input-mouse"}',
             f'\tConnected: {"yes" if connected else "no"}', '\tBattery Percentage: 0x28 (40)']
    if audio:
        lines += ['\tUUID: Audio Sink                (0000110b-0000-1000-8000-00805f9b34fb)']
    if bredr is not None:
        lines.append(f'\tBREDR.Connected: {"yes" if bredr else "no"}')
    if le is not None:
        lines.append(f'\tLE.Connected: {"yes" if le else "no"}')
    return '\n'.join(lines)


class FakeSystem:
    """bluetoothctl, rfkill and pactl answering from a small mutable model."""
    def __init__(self, **overrides):
        self.powered, self.blocked = True, False
        self.connected, self.bredr, self.le, self.audio = True, True, True, True
        self.card = {'name': 'bluez_card.' + KEY, 'active_profile': 'a2dp-sink', 'profiles': {'a2dp-sink': {}, 'off': {}, 'headset-head-unit': {}}}
        self.has_card = True
        self.sink_name = 'bluez_output.' + KEY + '.1'
        self.default = self.sink_name
        self.connect_works = True
        self.log = []
        self.__dict__.update(overrides)

    def run(self, command, timeout=6):
        self.log.append(command)
        tool, args = command[0], command[1:]
        if tool == 'bluetoothctl':
            if args[0] == 'show':
                return (0, f'Controller AA\n\tName: Host\n\tPowered: {"yes" if self.powered else "no"}') if self.has_adapter else (1, 'No default controller available')
            if args[:2] == ['devices', 'Paired']:
                return 0, f'Device {MAC} soundcore Q20i\nDevice 11:22:33:44:55:66 Mouse'
            if args[0] == 'info':
                if args[1] == MAC:
                    return 0, info(self.connected, self.bredr if self.connected else None, self.le if self.connected else None, self.audio)
                return 0, 'Device 11:22:33:44:55:66\n\tAlias: Mouse\n\tIcon: input-mouse\n\tConnected: no'
            if args[0] == 'disconnect':
                self.connected = False
                return 0, 'Successful disconnected'
            if args[0] == 'connect':
                if not self.connect_works:
                    return 1, 'Failed to connect: org.bluez.Error.Failed'
                self.connected, self.bredr, self.le, self.has_card = True, True, True, True
                self.default = 'alsa_output.speaker' if self.default is None else self.default
                return 0, 'Connection successful'
            if args[0] == 'power':
                self.powered = args[1] == 'on'
                return 0, 'Changing power succeeded'
        if tool == 'rfkill':
            if args[0] == 'unblock':
                self.blocked = False
                return 0, ''
            return 0, 'Soft blocked: ' + ('yes' if self.blocked else 'no')
        if tool == 'pactl':
            if args[:3] == ['-f', 'json', 'list']:
                if args[3] == 'cards':
                    return 0, json.dumps([{'name': 'alsa_card.x', 'active_profile': 'HiFi'}] + ([self.card] if self.has_card and self.connected else []))
                return 0, json.dumps([{'name': 'alsa_output.speaker'}] + ([{'name': self.sink_name}] if self.has_card and self.connected and self.card['active_profile'] != 'off' else []))
            if args[0] == 'get-default-sink':
                return 0, (self.default or 'alsa_output.speaker') + '\n'
            if args[0] == 'set-card-profile':
                self.card['active_profile'] = args[2]
                return 0, ''
            if args[0] == 'set-default-sink':
                self.default = args[1]
                return 0, ''
            if args[:3] == ['list', 'short', 'sink-inputs']:
                return 0, '41\t55\t77\tZen\tfloat32le 2ch 48000Hz\n'
            if args[0] == 'move-sink-input':
                return 0, ''
        return 1, ''

    has_adapter = True


class BluetoothControlTests(unittest.TestCase):
    def use(self, system):
        self.system = system
        for patcher in (patch.object(bt, 'run', side_effect=system.run), patch.object(bt.time, 'sleep')):
            patcher.start()
            self.addCleanup(patcher.stop)
        return system

    def headset(self):
        return next(device for device in bt.status()['devices'] if device['mac'] == MAC)

    def test_a_working_headset_is_ready(self):
        self.use(FakeSystem())
        report = bt.status()
        self.assertEqual((report['summary'], report['problems']), ('connected', 0))
        self.assertEqual(self.headset()['state'], 'ready')
        self.assertEqual(self.headset()['battery'], 40)
        self.assertFalse(self.headset()['canFix'])

    def test_only_the_le_link_means_no_audio(self):
        self.use(FakeSystem(bredr=False, has_card=False))
        report = bt.status()
        self.assertEqual((report['summary'], report['problems']), ('problem', 1))
        self.assertEqual(self.headset()['state'], 'no-audio')
        self.assertTrue(self.headset()['canFix'])

    def test_a_card_missing_without_transport_information_is_still_a_problem(self):
        self.use(FakeSystem(has_card=False))
        self.assertEqual(self.headset()['state'], 'no-audio')

    def test_profile_off_and_the_wrong_default_output_are_found(self):
        system = self.use(FakeSystem())
        system.card['active_profile'] = 'off'
        self.assertEqual(self.headset()['state'], 'profile-off')
        system.card['active_profile'] = 'a2dp-sink'
        system.default = 'alsa_output.speaker'
        self.assertEqual(self.headset()['state'], 'not-default')

    def test_the_call_profile_is_reported_but_is_not_a_problem(self):
        system = self.use(FakeSystem())
        system.card['active_profile'] = 'headset-head-unit'
        self.assertEqual(self.headset()['state'], 'call-profile')
        self.assertEqual(bt.status()['problems'], 0)
        self.assertTrue(self.headset()['canFix'])

    def test_off_idle_and_missing_adapter(self):
        self.use(FakeSystem(powered=False))
        self.assertEqual(bt.status()['summary'], 'off')
        self.use(FakeSystem(connected=False))
        self.assertEqual(bt.status()['summary'], 'idle')
        self.assertEqual(self.headset()['state'], 'disconnected')
        self.use(FakeSystem(has_adapter=False))
        report = bt.status()
        self.assertEqual((report['available'], report['summary']), (False, 'unavailable'))

    def test_a_device_that_is_not_audio_is_never_a_problem(self):
        self.use(FakeSystem(audio=False, bredr=False, has_card=False))
        self.assertEqual(self.headset()['state'], 'connected')
        self.assertEqual(bt.status()['problems'], 0)

    def test_repair_reconnects_when_only_le_is_up(self):
        system = self.use(FakeSystem(bredr=False, has_card=False))
        result = bt.repair(MAC)
        self.assertTrue(result['ok'], result)
        self.assertEqual(result['steps'][:2], ['disconnect', 'connect'])
        self.assertIn(['bluetoothctl', 'disconnect', MAC], system.log)
        self.assertIn(['bluetoothctl', 'connect', MAC], system.log)

    def test_repair_sets_the_music_profile_and_moves_the_sound(self):
        system = self.use(FakeSystem())
        system.card['active_profile'] = 'headset-head-unit'
        system.default = 'alsa_output.speaker'
        result = bt.repair(MAC)
        self.assertTrue(result['ok'], result)
        self.assertEqual(system.card['active_profile'], 'a2dp-sink')
        self.assertEqual(system.default, system.sink_name)
        self.assertIn(['pactl', 'move-sink-input', '41', system.sink_name], system.log)
        self.assertNotIn(['bluetoothctl', 'disconnect', MAC], system.log)

    def test_repair_connects_a_disconnected_device_and_powers_the_adapter(self):
        system = self.use(FakeSystem(connected=False, powered=False, blocked=True))
        result = bt.repair(MAC)
        self.assertTrue(result['ok'], result)
        self.assertEqual(result['steps'][0], 'power')
        self.assertTrue(system.powered)
        self.assertNotIn('disconnect', result['steps'])

    def test_repair_reports_a_failed_connection(self):
        self.use(FakeSystem(connected=False, connect_works=False))
        result = bt.repair(MAC)
        self.assertFalse(result['ok'])
        self.assertEqual(result['reason'], 'connect')

    def test_repair_of_a_healthy_device_changes_nothing(self):
        system = self.use(FakeSystem())
        self.assertTrue(bt.repair(MAC)['ok'])
        self.assertFalse([command for command in system.log if command[:2] in (['bluetoothctl', 'connect'], ['bluetoothctl', 'disconnect'])])

    def test_commands_reject_bad_addresses(self):
        self.use(FakeSystem())
        for argv in (['x', 'repair', 'not-a-mac'], ['x', 'connect', MAC + ';rm'], ['x', 'power', 'maybe'], ['x', 'bogus']):
            with patch('builtins.print'):
                self.assertEqual(bt.main(argv), 2, argv)

    def test_main_prints_the_status_with_the_result(self):
        self.use(FakeSystem())
        with patch('builtins.print') as out:
            self.assertEqual(bt.main(['x', 'repair', MAC.lower()]), 0)
        report = json.loads(out.call_args.args[0])
        self.assertTrue(report['result']['ok'])
        self.assertEqual(report['summary'], 'connected')


if __name__ == '__main__':
    unittest.main()
