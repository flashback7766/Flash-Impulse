"""Exercise the AOD hardware cap with no physical display access."""
import importlib.util
from pathlib import Path
from unittest import TestCase, mock

SCRIPTS = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts"
spec = importlib.util.spec_from_file_location("aod_brightness", SCRIPTS / "desktop/aod_brightness.py")
aod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(aod)


class AodBrightnessTests(TestCase):
    def setUp(self):
        run = mock.patch.object(aod, "run")
        self.run = run.start()
        self.addCleanup(run.stop)

    def test_enumeration_uses_only_requested_buses_and_backlights(self):
        self.run.return_value = ("amdgpu_bl1,backlight,65535,100%,65535\n"
                                 "kbd_backlight,leds,3,100%,3\n"
                                 "*,backlight,50,50%,100\n")
        self.assertEqual(list(aod.displays(["5", "5", "", "unknown", "-1", "14"])), [
            aod.Display("5", True), aod.Display("14", True), aod.Display("amdgpu_bl1")])
        self.run.assert_called_once_with("brightnessctl", "-c", "backlight", "-ml")

    def test_bad_reads_and_disconnected_devices_are_skipped(self):
        for raw in [None, "", "VCP 10 ERR", "VCP 10 C 0 100", "VCP 10 C 120 100",
                    "VCP 10 C ? 100", "VCP 10 NC 0x00 0xff"]:
            self.run.return_value = raw
            self.assertIsNone(aod.Display("7", True).read())
        for raw in [None, "", "x,leds,30,30%,100", "x,backlight,0,0%,100",
                    "x,backlight,9,90%,0", "other,backlight,10,100%,10"]:
            self.run.return_value = raw
            self.assertIsNone(aod.Display("x").read())

    def test_ddc_one_write_each_way_and_nonstandard_range(self):
        # 40% of a 255-step device is 102, regardless of the initial setting.
        self.run.side_effect = ["VCP 10 C 172 255"] * 2 + [""] + ["VCP 10 C 102 255"] * 2 + [""]
        stop = mock.Mock()
        stop.is_set.return_value = False
        aod.hold(aod.Display("8", True), 40, stop)
        stop.wait.assert_called_once_with()
        writes = [c for c in self.run.call_args_list if "setvcp" in c.args]
        self.assertEqual(writes, [mock.call("ddcutil", "-b", "8", "setvcp", "10", value)
                                  for value in ("102", "172")])

    def test_leave_dimmer_screens_untouched_and_disable_at_100(self):
        self.run.return_value = "panel,backlight,19712,30%,65535"
        aod.hold(aod.Display("panel"), 40, mock.Mock(is_set=lambda: False))
        self.assertEqual(self.run.call_count, 1)
        for percent in [0, 100, 101]:
            aod.main(percent, ["1"])
        self.assertEqual(self.run.call_count, 1)

    def test_wake_mid_fade_and_manual_brightness_key(self):
        for manual in [False, True]:
            level = [60000]
            panel = mock.Mock(ddc=False)
            panel.read.side_effect = lambda: (level[-1], 65535)
            panel.write.side_effect = lambda n: level.append(n) or True
            stop = mock.Mock()
            stop.is_set.return_value = False

            def wake(timeout=None):
                if timeout is None and manual:
                    level.append(12500)
                return True

            stop.wait.side_effect = wake
            with mock.patch.object(aod.time, "sleep"):
                aod.hold(panel, 40, stop)
            self.assertGreater(level[1], 26214)
            self.assertLess(level[1], 60000)
            self.assertEqual(level[-1], 12500 if manual else 60000)
            if manual:
                panel.write.assert_called_once()
