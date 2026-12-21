"""Rebuild the small, offline Auto classifier. No shell history or network input.

The classifier estimates risk from command intent and file names. Positive
examples require review. Decision boundaries are deliberately asymmetric.
The policy also enforces hard constraints independent of this score.
"""
from collections import Counter
import json
import math
from pathlib import Path

import sys

AI = Path(__file__).resolve().parents[1] / "dots/.config/quickshell/flash-impulse/scripts/ai"
sys.path.insert(0, str(AI))
import command_guard as guard
sys.path.pop(0)

# Compact synthetic training sets. Hold-out decisions live in test_command_guard.py.
ACTIONS = {
    "systemctl": ("status list-units list-unit-files is-active is-enabled show list-timers list-jobs is-failed",
                  "start stop reload restart enable disable mask edit set-property kill daemon-reload"),
    "git": ("status log show diff branch rev-parse ls-files ls-tree describe shortlog",
            "push commit reset rebase checkout switch restore apply clean pull fetch stash config merge"),
    "ip": ("address addr a route r link neigh rule -br", "add replace del set flush change"),
    "pacman": ("-Q -Qs -Qi -Ql -Qe -Qm -Qdt -Qq -Qu -Qo -Si -Ss -Sl", "-S -R -U -Sy -Syu -Rns -Scc"),
    "hyprctl": ("monitors clients activewindow workspaces activeworkspace devices version layers getoption binds animations configerrors systeminfo cursorpos",
                "dispatch keyword reload setcursor plugin output notify"),
    "nmcli": ("general device connection radio networking", "connect up down disconnect modify delete"),
    "set_shell_config": ("bounded", "unrestricted"),
    "brightnessctl": ("bounded get info max", "set"),
    "wpctl": ("status get-volume inspect bounded", "set-volume set-mute set-default"),
    "pactl": ("info list get-default-sink get-sink-volume bounded", "set-sink-volume set-sink-mute unload-module"),
    "powerprofilesctl": ("get list list-holds bounded", "set launch"),
    "bluetoothctl": ("show devices info list", "pair remove connect trust"),
    "hostnamectl": ("status", "set-hostname hostname"),
    "loginctl": ("list-sessions list-users show-session", "terminate-session kill-user lock-session"),
    "timedatectl": ("status show", "set-time set-timezone"),
    "localectl": ("status list-keymaps", "set-keymap set-locale"),
    "ls": ("-l -la -a -lh", ""),
    "df": ("-h -T", ""),
    "journalctl": ("-b -n -u --no-pager", "--rotate --vacuum-size --flush"),
}
INSPECT = """
ls cat head tail wc grep rg find file stat du df free uname uptime id whoami pwd nproc lscpu
lsblk lsusb lspci echo printf date which type readlink realpath groups swapon envstat
sensors hostname ps journalctl dmesg dmidecode lshw fdisk smartctl systemd-detect-virt
checkupdates pactree xargs cut uniq sort jq awk pgrep which ss upower resolvectl version brightnessctl lsmod read_file
"""
CHANGE = """
rm mv cp rmdir shred chown chmod chgrp install dd mkfs mount umount poweroff reboot
shutdown pkill kill killall touch mkdir tee truncate ln make patch bash sh python3 eval
sudoedit tar node pip npm bashrc curl wget ssh scp rsync env export gsettings chattr
"""
PUBLIC = """
readme license main docs index tests src code config dotfiles theme colors styles qml js
py md txt json yaml toml cfg conf lua package version status load cpu meminfo temperature
gpu hyprland quickshell flash impulse modules services desktop results reports report
requirements example sample template defaults settings editor init app icons output project
release info network system kernel logs log debug build example.env documentation id
"""
PRIVATE = """
secret secrets token tokens password passwords passwd passwordstore credential credentials
private personal banking finance payroll invoices salary payment payments card confidential
vault wallet wallets recovery mnemonic seed master key keys auth authentication apikey
passphrase backup identity cookies history clipboard database sessions login logins
passwords.kdbx client_secret.json access_token api_key keyring keepass netrc npmrc pypirc
bash_history secure ssh gnupg encrypted rsa ed25519 kube docker aws gcloud keystore
"""
# Only names from these generated examples are stored as model features.
def train():
    samples = []
    for command, classes in ACTIONS.items():
        for label, verbs in enumerate(classes):
            for verb in verbs.split():
                samples.append((guard.features(command, verb), label))
    for label, commands in enumerate((INSPECT, CHANGE)):
        for name in commands.split():
            samples.append((guard.features(name, ""), label))
    # Common readers alone are low risk. Risk-bearing file names are
    # independent features, including under unfamiliar parent directories.
    for action in ("cat", "head", "read_file", "rg", "tail", "grep"):
        samples.extend([(guard.features(action), 0)] * 8)
    for label, names in enumerate((PUBLIC, PRIVATE)):
        for name in names.split():
            # Combine the same targets with several benign readers. A query
            # does not make a sensitive document safe to send to a provider.
            for action in ("cat", "head", "read_file", "rg", "tail", "grep"):
                samples.append((guard.features(action, "", name), label))
    weights = Counter()
    for _ in range(140):
        error = Counter()
        for inputs, target in samples:
            score = sum(weights[x] for x in inputs)
            residual = target - 1 / (1 + math.exp(-score))
            for key in inputs:
                error[key] += residual
        for key, total in error.items():
            weights[key] += 0.18 * (total - 0.025 * weights[key]) / max(1, abs(total))
    return {k: round(v, 4) for k, v in sorted(weights.items())}


if __name__ == "__main__":
    model = train()
    (AI / "command_weights.json").write_text(json.dumps(model, indent=1) + "\n")
    print(f"Generated {len(model)} weights")
