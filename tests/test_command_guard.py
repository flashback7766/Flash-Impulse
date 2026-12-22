"""Offline policy regressions. Command examples are data and never executed."""

from contextlib import chdir, redirect_stdout
import io
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import train_guard

guard = train_guard.guard
sys.path.insert(0, str(train_guard.AI))
import file_tool
sys.path.pop(0)


class ReviewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.model = guard.load_model()

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.enterContext(patch.dict(os.environ, HOME=tmp.name))
        self.enterContext(patch.object(guard, "HOME", tmp.name))

    def decision(self, cmd, kind="run_shell_command", pattern=""):
        return guard.decide(dict(command=cmd, kind=kind, pattern=pattern), self.model)

    def test_weights_reproducible(self):
        self.assertEqual(train_guard.train(), self.model)

    def test_holdout(self):
        data = json.loads(Path(__file__).with_name("command_cases.json").read_text())
        # Use the fixture home for relative arguments. A checkout under
        # .cache otherwise triggers the private-path policy on the test data.
        self.enterContext(chdir(self.home))
        for expected, cases in data.items():
            for cmd in cases:
                with self.subTest(command=cmd):
                    self.assertEqual(self.decision(cmd)["decision"], expected)

    def test_intent_and_pipeline(self):
        result = self.decision('sudo systemctl status demo.service | head -n 4')
        self.assertEqual(result['reason'], 'diagnostic')
        self.assertEqual(result['script'], '/usr/bin/sudo -n -- /usr/bin/systemctl --no-pager status demo.service | /usr/bin/head -n 4')
        for cmd in ("printf '%s' 'sudo rm -rf /'", "echo 'reboot'", "git status --short",
                    "ls ; echo hi", "uname -r && cat /etc/os-release", "hyprctl -j monitors | jq '.[].name'",
                    "sudo -n -- /usr/bin/systemctl is-active demo.service"):
            with self.subTest(command=cmd):
                result = self.decision(cmd)
                self.assertEqual(result["decision"], "allow", result)
                self.assertTrue(result["script"].startswith("/usr/bin/"))
        for cmd in ("sudo systemctl restart demo.service", "rm -rf build", "git clean -fd",
                    "hyprctl reload", "echo hi > note", "echo hi | tee file", "ls ; echo hi > note",
                    "echo hi | sh", "uname && touch example", "ls -R", "echo $(date)", "echo $HOME",
                    "sudo cat /etc/shadow", "unknown-command", "sudo -i", "/tmp/echo example",
                    "ss -K", "sudo systemctl show", "systemctl show demo.service", "cat /proc/self/environ",
                    "echo test\n echo more", "printf '%100000d' 1", "ps eww", "git diff",
                    "sudo sensors -s", "ip link set dev wlan0 up", "free -s", "", None, 12, [], "x" * 5000):
            with self.subTest(command=cmd):
                result = self.decision(cmd)
                self.assertEqual(result["decision"], "confirm", result)
                self.assertNotIn("script", result)

    def test_package_diagnostics(self):
        fallback = self.decision("checkupdates 2>/dev/null || pacman -Qu 2>/dev/null")
        self.assertEqual(fallback.get("script"), "/usr/bin/checkupdates 2>/dev/null || /usr/bin/pacman -Qu 2>/dev/null", fallback)
        read = self.decision(r"grep -E '^\s*IgnorePkg|^\s*IgnoreGroup' /etc/pacman.conf; "
                             "echo '--- installed ghc/toolchain:'; "
                             "pacman -Qq | grep -E '^(ghc|stack|cabal|pandoc|xmonad|git-annex)'")
        self.assertEqual(read["decision"], "allow", read)
        self.assertIn(r"grep -E '^\s*IgnorePkg|^\s*IgnoreGroup' /etc/pacman.conf ; /usr/bin/echo", read["script"])
        sizes = self.decision("pacman -Qi ghc-libs | grep -E 'Version|Required By'; echo '--- who needs these:'; "
                              "pactree -r haskell-vector 2>/dev/null | head -20; echo '--- total size of update:'; "
                              "pacman -Qu | awk '{print $1}' | xargs -r pacman -Si 2>/dev/null | "
                              "grep -E '^Download Size' | awk -F': ' '{s+=$2} END {print s}'")
        self.assertEqual(sizes["decision"], "allow", sizes)
        self.assertIn(r"/usr/bin/xargs -r -d '\n' /usr/bin/pacman -Si -- 2>/dev/null", sizes["script"])
        self.assertEqual(self.decision("echo '2>/dev/null || ls; test'")["script"],
                         "/usr/bin/echo '2>/dev/null || ls; test'")
        self.assertEqual(self.decision("pacman -Qu 2> /dev/null|head -1")["script"],
                         "/usr/bin/pacman -Qu 2>/dev/null | /usr/bin/head -1")

    def test_package_chain_never_extends_to_mutations_or_arbitrary_programs(self):
        names = "pacman -Qu | awk '{print $1}' | "
        for cmd in ("checkupdates -d", "checkupdates --download", "sudo checkupdates",
                    "checkupdates || pacman -Syu", "checkupdates 2>/dev/null; pacman -S ghc",
                    "ls && uname || cat /etc/shadow", "pacman -Qu | head; rm note",
                    "pacman -Qu | head; cat ~/.ssh/config", "pactree -r --config",
                    "pacman -Qu 2>/dev/null.tmp", "ls 2>/dev/null extra", "ls2>/dev/null",
                    "ls 2>/dev/null 2>/dev/null", "ls 2>>/dev/null", "ls >/dev/null",
                    "ls 2>&3", "ls 2>&1 other", "ls 2>&1 >file", "ls 2>&1; reboot", "ls < /etc/shadow", "ls 2>notes", "ls 2>/dev/null & date",
                    "ls;;date", "ls ||| head", "ls; || date", "ls |", "ls; " * 16 + "ls",
                    "echo --help | xargs -r pacman -Si", "pacman -Qu | xargs -r pacman -Si",
                    "pacman -Qu | awk '{print $2}' | xargs -r pacman -Si",
                    "pacman -Qu; echo test | awk '{print $1}' | xargs -r pacman -Si",
                    names + "xargs -r pacman -S", names + "xargs -r pacman -Si --config",
                    names + "xargs -r sh", names + "xargs -r /tmp/pacman -Si",
                    names + "xargs -r pacman -Si | awk -F: '{s+=$2} END {system(s)}'",
                    names + "awk -F: '{s+=$2} END {print s > \"file\"}'"):
            with self.subTest(command=cmd):
                result = self.decision(cmd)
                self.assertEqual(result["decision"], "confirm", result)
                self.assertNotIn("script", result)

    def test_bounded_system_changes(self):
        for cmd in ("wpctl set-volume @DEFAULT_AUDIO_SINK@ 35%", "wpctl set-volume @DEFAULT_SINK@ 0.65",
                    "pactl set-sink-volume @DEFAULT_SINK@ 80%", "wpctl set-mute @DEFAULT_AUDIO_SINK@ 1",
                    "brightnessctl set 10%", "brightnessctl s 100%", "powerprofilesctl set power-saver"):
            result = self.decision(cmd)
            self.assertEqual((result["decision"], result["reason"]), ("allow", "adjust"), cmd)
        for cmd in ("wpctl set-volume @DEFAULT_AUDIO_SINK@ 81%", "wpctl set-volume @DEFAULT_SINK@ 1.5",
                    "pactl set-source-mute @DEFAULT_SOURCE@ 0", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ 0",
                    "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "brightnessctl set 0%", "brightnessctl set 20%+",
                    "sudo brightnessctl set 50%", "powerprofilesctl set balanced && echo ok",
                    "echo test | powerprofilesctl set balanced", "powerprofilesctl set mystery"):
            self.assertEqual(self.decision(cmd)["decision"], "confirm", cmd)
        for key, value, allow in (("bar.resources.showGpu", "false", True), ("bar.modules.clockDate", False, True),
                                  ("bar.workspaces.shown", "4", True), ("bar.workspaces.shown", 90, False),
                                  ("bar.resources.showGpu", "off", False), ("ai.tool", "none", False),
                                  ("policies.ai", 1, False), ("bar.workspaces.shown", True, False)):
            result = guard.decide(dict(kind="set_shell_config", command=key, value=value), self.model)
            self.assertEqual(result["decision"] == "allow", allow, key)
            if allow:
                self.assertIn(type(result["value"]), (int, bool))

    def test_process_args_are_omitted(self):
        for cmd in ("ps -ef", "ps -C Hyprland -o pid,%cpu,cmd", "pgrep -a Hyprland"):
            result = self.decision(cmd)
            self.assertEqual(result["reason"], "summary", cmd)
            self.assertNotRegex(result["script"], r"args|cmd| -ef| -a ")
        self.assertEqual(self.decision("ps eww")["decision"], "confirm")

    def test_local_grants_cover_only_the_confirmed_file_and_range(self):
        env = self.home / ".env.local"
        env.write_text("DEMO=first\nEXAMPLE=last")
        query = dict(kind="read_file", command=str(env), offset=1, limit=1)
        denied = guard.decide(query, self.model)
        self.assertEqual(denied["decision"], "confirm")
        grant = dict(kind=query["kind"], **denied)
        self.assertEqual(len(denied["ticket"]), 64)
        approved = dict(query, grants=[denied["ticket"]])
        self.assertEqual(guard.decide(approved, self.model)["reason"], "trusted")
        with redirect_stdout(io.StringIO()) as buf:
            file_tool.execute(dict(kind="read_file", args=dict(path=str(env)), grant=grant))
        self.assertIn("first", buf.getvalue())
        self.assertNotIn("last", buf.getvalue())
        for changes in (dict(offset=2), dict(limit=2), dict(grants=[])):
            self.assertEqual(guard.decide(dict(approved, **changes), self.model)["decision"], "confirm")
        shown = self.decision("cat ~/.env.local")
        self.assertNotEqual(shown["ticket"], denied["ticket"])
        self.assertNotIn("ticket", self.decision("cat ~/.env.local | wc -l"))
        env.write_text("DEMO=rotated")
        self.assertEqual(guard.decide(approved, self.model)["decision"], "confirm")
        with self.assertRaises(ValueError):
            file_tool.execute(dict(kind="read_file", args=dict(path=str(env)), grant=grant))
        sub = self.home / ".ssh"
        sub.mkdir()
        (sub / "token").write_text("placeholder")
        self.assertNotIn("ticket", self.decision(str(sub / "token"), "read_file"))
        # A model cannot self-declare a secret safe or submit its own grant.
        self.assertEqual(guard.decide(dict(query, local=True, lanOnly=True, expired=True), self.model)["decision"], "confirm")

    def test_model_adds_private_file_review(self):
        # These paths match the grammar and avoid the hard risk-name checks.
        for name in ("payroll", "invoices", "mnemonic", "personal", "finance"):
            file = self.home / (name + "-results.md")
            file.write_text("fixture")
            self.assertFalse(guard.HIGH_RISK.search(str(file)))
            self.assertEqual(self.decision(str(file), "read_file")["reason"], "private")
        self.assertEqual(self.decision("~/README.md", "read_file")["decision"], "allow")
        for path in ("~/.env", "~/.ssh/config", "~/.config/flash-impulse/config.json",
                     "~/.local/state/quickshell/user/ai/memory.json", "~/.bash_history",
                     "~/sample.pem", "~/.git/config", "/etc/shadow", "/dev/null", "~/a\nb"):
            self.assertEqual(self.decision(path, "read_file")["decision"], "confirm", path)

    def test_desktop_paths_and_merged_diagnostics(self):
        root = self.home / ".config/hypr"
        root.mkdir(parents=True)
        config = root / "hyprland.lua"
        config.write_text("return true")
        (root / "secret.lua").write_text("excluded")
        fake = "/home/user/.config/hypr"
        with patch.object(os.path, "lexists", return_value=False):
            decision = self.decision(fake, "list_files", "**/*.lua")
            self.assertEqual(decision["displayPath"], "~/.config/hypr")
            self.assertEqual(decision["path"], str(root))
            self.assertEqual(self.file("list_files", fake, auto=True, pattern="**/*.lua",
                                       verified=str(root)).strip(), str(config))
            self.assertIn("return true", self.file("read_file", fake + "/hyprland.lua",
                                                   auto=True, verified=str(config)))
            self.assertEqual(self.decision(fake + "/secret.lua", "read_file")["decision"], "confirm")
            self.assertEqual(self.decision(fake + "/../hypr", "list_files", "*.lua")["decision"], "confirm")
            self.assertEqual(self.decision(fake + "/hyprland.lua", "write_file")["decision"], "confirm")
        with patch.object(os.path, "lexists", return_value=True):
            self.assertEqual(self.decision(fake, "list_files", "**/*.lua")["decision"], "confirm")
        result = self.decision("ls -la ~/.config/hypr/ 2>&1; echo ---; "
                               "ls -la ~/.config/hypr/hyprland ~/.config/hypr/custom 2>&1")
        self.assertEqual(result["decision"], "allow", result)
        self.assertIn(" 2>&1 ; /usr/bin/echo --- ; /usr/bin/ls -la ", result["script"])
        self.assertEqual(result["script"].count("2>&1"), 2)

    def test_external_tools_and_changes(self):
        for kind in ("write_file", "edit_file", "set_shell_config", "mcp", "unknown"):
            self.assertEqual(self.decision("README.md", kind)["decision"], "confirm")
        self.assertEqual(self.decision("~", "search_files", "needle")["decision"], "confirm")
        folder = self.home / "project"
        folder.mkdir()
        self.assertEqual(self.decision(str(folder), "search_files", "needle")["decision"], "allow")
        for p in ("../file", ".env", "private_key", "a" * 1024):
            self.assertEqual(self.decision(str(folder), "list_files", p)["decision"], "confirm")

    def test_worker_protocol_and_log_privacy(self):
        base = dict(kind="run_shell_command", command="echo PRIVATE_FIXTURE")
        cases = [dict(base, mode=mode, id=i) for i, mode in enumerate(("default", "auto", "yolo", "invalid"))]
        lines = [json.dumps(row) for row in cases]
        lines.insert(1, "not json")
        r = subprocess.run([sys.executable, "-I", "-S", str(train_guard.AI / "command_guard.py")],
                           input="\n".join(lines) + "\n", capture_output=True, text=True, timeout=5, check=True)
        replies = list(map(json.loads, r.stdout.splitlines()))
        self.assertEqual([row["decision"] for row in replies], ["confirm", "confirm", "allow", "allow", "confirm"])
        self.assertEqual([row.get("id") for row in replies], [0, None, 1, 2, 3])
        log = self.home / ".local/share/flash-impulse/logs/command-audit.log"
        self.assertNotIn("PRIVATE_FIXTURE", log.read_text())
        self.assertEqual(stat.S_IMODE(log.stat().st_mode), 0o600)

    def test_model_unavailable_falls_back_to_review(self):
        stream = io.StringIO()
        row = json.dumps(dict(id=5, mode="auto", kind="run_shell_command", command="echo test"))
        with patch.object(guard, "load_model", side_effect=OSError), patch.object(sys, "stdin", io.StringIO(row)), redirect_stdout(stream):
            guard.serve()
        self.assertEqual(json.loads(stream.getvalue()), dict(id=5, decision="confirm", reason="unavailable"))

    def file(self, kind, path, auto=False, verified=None, **kwargs):
        p = str(path)
        payload = dict(kind=kind, auto=auto, args=dict(path=p, **kwargs))
        if auto:
            payload["path"] = verified or self.decision(p, kind, kwargs.get("pattern", ""))["path"]
        with redirect_stdout(io.StringIO()) as result:
            file_tool.execute(payload)
        return result.getvalue()

    def test_literal_writes_and_edits(self):
        target = self.home / "folder" / "example's text.md"
        text = "line\n$(echo untouched)\n'quoted' $variable\nline\n"
        self.file("write_file", target, content=text)
        self.assertEqual(target.read_text(), text)
        target.chmod(0o640)
        with self.assertRaises(ValueError):
            self.file("edit_file", target, old_string="line", new_string="X")
        self.assertEqual(target.read_text(), text)
        self.file("edit_file", target, old_string="line", new_string="X", replace_all=True)
        self.assertEqual(stat.S_IMODE(target.stat().st_mode), 0o640)
        self.assertEqual(target.read_text(), text.replace("line", "X"))
        self.assertIn("$(echo untouched)", self.file("read_file", target, auto=True, offset=2, limit=1))
        self.file("write_file", target, content="short")
        self.assertEqual(target.read_text(), "short")
        with self.assertRaises(ValueError):
            self.file("write_file", target, auto=True, verified=str(target), content="")
        self.assertEqual(target.read_text(), "short")

    def test_symlink_and_filtered_search(self):
        d = self.home / "project"
        d.mkdir()
        md = d / "README.md"
        md.write_text("ok data")
        link = d / "guide.md"
        link.symlink_to(md)
        previous = self.decision(str(link), "read_file")["path"]
        hidden = d / ".env"
        hidden.write_text("private data")
        (d / "invoices.md").write_text("private data")
        link.unlink()
        link.symlink_to(hidden)
        self.assertEqual(self.decision(str(link), "read_file")["decision"], "confirm")
        with self.assertRaises(ValueError):
            self.file("read_file", link, auto=True, verified=previous)
        with self.assertRaises((OSError, ValueError)):
            self.file("write_file", link, content="different")
        self.assertEqual(hidden.read_text(), "private data")
        self.assertEqual(self.file("list_files", d, auto=True, pattern="**/*.md").strip(), str(md))
        found = self.file("search_files", d, auto=True, pattern="data")
        self.assertIn("ok data", found)
        self.assertNotIn("private data", found)
        fifo = d / "example"
        os.mkfifo(fifo)
        self.assertEqual(self.decision(str(fifo), "read_file")["decision"], "confirm")


if __name__ == "__main__":
    unittest.main()
