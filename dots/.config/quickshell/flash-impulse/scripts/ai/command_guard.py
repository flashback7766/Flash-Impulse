"""Local command reviewer for Flash-Impulse. Reads JSON lines and runs nothing.

Only supported diagnostics and bounded reversible changes can pass. Every pipeline stage must pass
both structural checks and the learned intent / sensitive-target classifier.
Anything else returns a reason for the confirmation card.
"""

import json
import os
import re
import shlex
import stat
import sys


def features(program, verb="", target=""):
    # Keep literals separate from commands: printing the word "reboot" is not
    # an instruction to reboot. Do not feed the classifier unrelated prose.
    result = ["cmd:" + program]
    if verb:
        result.append("verb:" + verb)
    if target:
        result.extend("file:" + word for word in sorted(set(re.findall(r"[a-z]+", target.lower()))))
    return result


def load_model():
    with open(os.path.join(os.path.dirname(__file__), "command_weights.json"), encoding="utf8") as f:
        return json.load(f)


class Review(Exception):
    pass


def require(condition, reason="unknown"):
    if not condition:
        raise Review(reason)


def classify(weights, program, verb="", target=""):
    keys = features(program, verb, target)
    require(keys[0] in weights)
    # Never let extra "safe" tokens dilute a high-risk target. With a logit
    # above this threshold, even a valid diagnostic needs explicit approval.
    intent = weights[keys[0]] + weights.get("verb:" + verb, 0)
    if verb and "verb:" + verb in weights:
        require(weights["verb:" + verb] <= 0, "changes")
    if target:
        sensitive = max((weights.get(x, 0) for x in keys if x.startswith("file:")), default=0)
        require(sensitive < 1.5 and intent + sensitive <= -0.7, "private")
    require(intent <= -0.7, "unknown")


# The model never grants a capability. The grammar below limits the actions
# it can clear, independent of its weights and of any instructions in a prompt.
HIGH_RISK = re.compile(
    r"(^|/)(?:\.ssh|\.gnupg|\.aws|\.kube|\.docker|\.password-store|\.mozilla|\.opencode|"
    r"\.cache|\.local/(?:state|share/(?:quickshell|flash-impulse|TelegramDesktop))|\.codex|\.gemini|\.claude|\.netrc|\.npmrc|\.pypirc|\.git|\.config/(?:chromium|"
    r"google-chrome|brave|firefox|opencode|flashagent|flash-impulse|discord|Signal|gh)|\.local/share/(?:keyrings|kwalletd|opencode)|"
    r"\.env(?!\.(?:example|sample)$)|id_(?:rsa|ed25519)|etc/(?:shadow|gshadow|sudoers)|"
    r"proc/(?:self|thread-self|\d+)|run/user/|root/)|"
    r"(?:auth\.json|\.pem|\.key|\.kdbx|\.p12|\.sqlite\d?|\.db|\.gpg|\.pfx|\.jks|_history)$|"
    r"password|secret|credential|api[-_]?key|access[-_]?token|private[-_]?key|keyring|wallet|(?:^|/)(?:[^/]+[._-])?(?:lan|localhost)[._-]",
    re.I,
)
MUTATIONS = set("mv cp rm rmdir unlink shred truncate tee touch mkdir ln chmod chown chgrp chattr "
                "install dd mkfs mount umount pkill kill killall systemctl-reboot shutdown reboot "
                "poweroff halt patch sed perl git-gc sudoedit".split())
BASIC = set("uname uptime free whoami pwd id nproc lscpu lsblk lsusb lspci sensors groups lsmod "
            "hostname systemd-detect-virt".split())
VERSION_ONLY = set("python python3 node gcc g++ make cmake ninja git bash rg jq curl cargo rustc "
                   "neovim nvim fish julia go zsh pacman".split())
VERSIONS = {"--version", "-V"}
QUERY_VERBS = {
    "hyprctl": "monitors clients activewindow workspaces activeworkspace devices version layers "
               "getoption binds animations configerrors systeminfo cursorpos",
    "systemctl": "status list-units list-unit-files is-active is-enabled show list-timers list-jobs is-failed",
    "ip": "address addr a route r link neigh rule",
    "nmcli": "general device connection radio networking",
    "wpctl": "status get-volume inspect",
    "pactl": "info list get-default-sink get-sink-volume",
    "powerprofilesctl": "get list list-holds",
    "bluetoothctl": "show devices info list",
    "hostnamectl": "status",
    "loginctl": "list-sessions list-users show-session",
    "timedatectl": "status show",
    "localectl": "status list-keymaps",
}
HOME = os.path.expanduser("~")


def checked_path(path, weights, program="read_file", *, metadata=False):
    require(path and not path.startswith(("-", "~")) and "\x00" not in path, "path")
    absolute = os.path.abspath(path)
    require(not HIGH_RISK.search(absolute), "private")
    resolved = os.path.realpath(absolute)
    require(absolute == "/proc/net/dev" or not HIGH_RISK.search(resolved), "private")
    classify(weights, program, target=os.path.relpath(resolved, HOME)
             if resolved.startswith(HOME + "/") else resolved)
    if not metadata:
        require(resolved.startswith(HOME + "/") or resolved.startswith("/usr/share/doc/")
                or absolute.startswith(("/sys/class/", "/sys/devices/system/", "/sys/devices/virtual/dmi/"))
                and resolved.startswith(("/sys/devices/", "/sys/class/"))
                or resolved in {"/etc/os-release", "/usr/lib/os-release", "/etc/resolv.conf", "/etc/hostname",
                                "/etc/pacman.conf", "/etc/hosts", "/etc/fstab", "/etc/arch-release", "/etc/locale.conf"}
                or absolute == "/etc/resolv.conf" and resolved.startswith("/run/")
                or re.fullmatch(r"/proc/(?:cpuinfo|meminfo|swaps|uptime|loadavg|vmstat|version|stat|net/dev|asound/cards)", absolute),
                "path")
        if os.path.exists(resolved):
            st = os.stat(resolved)
            require(stat.S_ISREG(st.st_mode) and st.st_size <= 8 * 1024 * 1024, "path")
    return absolute if absolute == "/proc/net/dev" else resolved


def split_steps(command):
    require(isinstance(command, str) and 0 < len(command) <= 4096 and command.isprintable(), "syntax")
    # Accept a small shell grammar, then rebuild the command from argv. The
    # only redirections are stderr to stdout or /dev/null at the end of a step.
    steps, stage, quote, redirect = [], "", "", ""
    i = 0
    while i < len(command):
        ch = command[i]
        if quote:
            if ch == quote:
                quote = ""
            elif quote == '"' and ch in '$' + chr(96) + '\\':
                raise Review("syntax")
        elif ch in "'\"":
            quote = ch
        elif ch in "|&;":
            op = command[i:i + 2] if command.startswith(("&&", "||"), i) else ch
            require(op in ("|", "&&", "||", ";") and stage.strip() and len(steps) < 15, "syntax")
            steps.append((shlex.split(stage), op, redirect))
            stage, redirect = "", ""
            i += len(op)
            continue
        elif ch == "2" and stage.endswith(" ") and command.startswith("2>", i):
            sink = re.match(r"2(?:> */dev/null|>&1) *(?=$|[;&|])", command[i:])
            require(sink and stage.strip() and not redirect, "syntax")
            redirect = " 2>&1" if sink[0].startswith("2>&") else " 2>/dev/null"
            i += sink.end()
            continue
        elif ch in '<>$(){}*?[]#\\' + chr(96):
            raise Review("syntax")
        stage += ch
        i += 1
    require(not quote and stage.strip(), "syntax")
    steps.append((shlex.split(stage), "", redirect))
    return steps


def simple_filter(prog, args):
    if prog == "jq":
        # Projections only. jq filters can otherwise open files with flags.
        return bool(args) and args[:-1] in ([], ["-r"], ["-c"]) and re.fullmatch(
            r"(?:\.(?:[A-Za-z_]\w*)?(?:\[\d*\])?){1,8}", args[-1])
    if prog == "awk":
        # A numeric column total, not a general awk expression or program.
        if args[:1] in (["-F:"], ["-F: "]) and len(args) == 2:
            return re.fullmatch(
                r"\{\s*([a-zA-Z])\s*\+=\s*\$[1-9]\d?\s*\}\s*END\s*\{\s*print\s+\1\s*\}", args[1])
        return len(args) == 1 and re.fullmatch(
            r"(?:NR\s*==\s*\d+\s*)?\{\s*print\s+\$\d+(?:\s*,\s*\$\d+)*\s*\}", args[0])
    if prog in ("head", "tail"):
        return not args or re.fullmatch(r"-(?:n ?)?\d{1,4}", " ".join(args))
    if prog == "wc":
        return all(re.fullmatch(r"-[lwmc]+", a) for a in args)
    if prog in ("grep", "rg"):
        return args and all(re.fullmatch(r"-(?:[iFEnvcw]+|m\d{1,3}|-)", a) for a in args[:-1]) and (
            not args[-1].startswith("-") or args[-2:-1] == ["--"])
    if prog == "cut":
        return all(re.fullmatch(r"-(?:[fc][\d,-]+|d.)", a) for a in args)
    if prog == "sort":
        return all(re.fullmatch(r"-[nrhuV]+", a) for a in args)
    if prog == "uniq":
        return all(re.fullmatch(r"-[cid]+", a) for a in args)
    return False


def query(program, args):
    # Flags before the verb are parsed separately so a later "status" cannot
    # make a state-changing subcommand look like a query.
    rest = list(args)
    switches = {
        "systemctl": {"--user", "--system", "--no-pager", "--failed", "--all", "--no-legend", "--plain"},
        "ip": {"-br", "-brief", "-4", "-6", "-s", "-j", "-o"},
        "hyprctl": {"-j"},
    }
    while rest and rest[0] in switches.get(program, ()):
        rest.pop(0)
    verb = rest.pop(0) if rest else "status" if program in ("hostnamectl", "localectl", "timedatectl") else ""
    require(verb in QUERY_VERBS[program].split(), "changes")
    if program == "ip":
        require(not rest or rest[0] in ("show", "list", "get"), "changes")
        require(all(re.fullmatch(r"[a-zA-Z0-9:_.-]+", a) and not a.startswith("-") for a in rest))
    elif program == "hyprctl":
        values = [a for a in rest if a != "-j"]
        require(not values or verb == "getoption" and len(values) == 1 and re.fullmatch(r"[\w:.-]+", values[0])
                or verb == "monitors" and values == ["all"])
    elif program == "nmcli":
        require(not rest or rest in (["status"], ["show"], ["show", "--active"], ["all"]), "changes")
    elif program in ("systemctl", "loginctl", "hostnamectl", "localectl", "timedatectl"):
        require(all(re.fullmatch(r"[\w@.][\w:.-]*|--(?:user|system|no-pager|no-legend|all|plain|failed|full|quiet|type=[\w-]+|state=[\w-]+)|-l", a)
                    for a in rest), "changes")
        if program == "systemctl":
            require(verb != "show", "private")
        if program == "loginctl" and verb == "show-session":
            require(not rest or len(rest) == 1 and rest[0].isdigit(), "private")
    else:
        require(len(rest) <= 1 and all(re.fullmatch(r"[\w:@.-]+", a) and not a.startswith("-") for a in rest))
    return verb


def validate(stage, pipeline, weights):
    piped = bool(pipeline)
    require(stage and len(stage) <= 80, "syntax")
    elevated = stage[0] in ("sudo", "/usr/bin/sudo")
    if elevated:
        stage = stage[1:]
        if stage and stage[0] == "-n":
            stage = stage[1:]
        if stage and stage[0] == "--":
            stage = stage[1:]
        require(stage and not piped, "privilege")
    prog = stage[0].removeprefix("/usr/bin/").removeprefix("/bin/")
    require(re.fullmatch(r"[A-Za-z][A-Za-z0-9_.+-]*", prog), "unknown")
    args = [os.path.expanduser(a) if a == "~" or a.startswith("~/") else a for a in stage[1:]]
    require(prog not in MUTATIONS, "changes")
    if elevated:
        require(prog in {"systemctl", "dmesg", "journalctl", "smartctl", "fdisk", "lshw", "dmidecode",
                         "lspci", "lsblk", "sensors", "ip"}, "privilege")
    verb = ""
    if piped and prog == "xargs":
        # Only the first column of pacman's own upgrade list may feed a
        # metadata lookup. Each line is a literal target after end-of-options.
        require(len(pipeline) == 2 and pipeline[0] == ["/usr/bin/pacman", "-Qu"]
                and pipeline[1][0] == "/usr/bin/awk" and len(pipeline[1]) == 2
                and re.fullmatch(r"\{\s*print\s+\$1\s*\}", pipeline[1][1])
                and args in (["-r", "pacman", "-Si"], ["-r", "/usr/bin/pacman", "-Si"]), "pipeline")
        classify(weights, "pacman", "-Si")
        args = ["-r", "-d", "\\n", "/usr/bin/pacman", "-Si", "--"]
    elif piped:
        require(simple_filter(prog, args), "pipeline")
    elif prog in VERSION_ONLY and len(args) == 1 and args[0] in VERSIONS:
        # Disable Python site initialization and Makefile processing.
        require(not elevated)
        if prog in ("python", "python3"):
            args[0:0] = ["-I", "-S"]
        if prog == "make":
            args[0:0] = ["-f", "/dev/null"]
        classify(weights, "version")
        return ["/usr/bin/" + prog, *args], False
    elif prog in ("echo", "printf"):
        require(prog == "echo" or (args and re.fullmatch(r"(?:[^%]|%[%s]){1,200}", args[0])))
    elif prog in ("ls", "stat", "du", "df", "file", "readlink", "realpath"):
        flags = {"ls": "aAlhtSr1Fidp", "stat": "Lt", "du": "hskxd", "df": "hTiklx",
                 "file": "biL", "readlink": "fen", "realpath": "em"}
        for a in args:
            if a.startswith("-"):
                require(re.fullmatch("-[" + flags[prog] + "]+|--", a), "changes")
            else:
                checked_path(a, weights, prog, metadata=True)
    elif prog in {"cat", "head", "tail", "wc", "grep", "rg"}:
        require(args and not args[-1].startswith("-"), "path")
        if prog == "cat":
            require(all(re.fullmatch(r"-[nsbAETv]+|--", a) for a in args[:-1]))
        else:
            require(simple_filter(prog, args[:-1]))
        args[-1] = checked_path(args[-1], weights, prog)
    elif prog in QUERY_VERBS:
        verb = query(prog, args)
        if prog in ("systemctl", "loginctl", "timedatectl", "localectl", "hostnamectl"):
            args.insert(0, "--no-pager")
    elif prog == "checkupdates":
        require(not args, "changes")
    elif prog == "pactree":
        require(len(args) in (1, 2) and args[:-1] in ([], ["-r"], ["--reverse"])
                and re.fullmatch(r"[a-zA-Z0-9@_+.][a-zA-Z0-9@.+=_-]*", args[-1]), "changes")
    elif prog == "pacman":
        require(args and re.fullmatch(r"-(?:Q[qsmeitlndou]*|S[isl])", args[0]), "changes")
        require(all(re.fullmatch(r"[a-zA-Z0-9@_+.][\w@.+=-]*", a) for a in args[1:]))
        verb = args[0]
    elif prog == "git":
        require(args and args[0] in ("status", "diff", "log", "rev-parse", "ls-files", "describe"), "changes")
        verb = args[0]
        require(all(re.fullmatch(r"--(?:short|branch|porcelain|oneline|stat|name-only|name-status|cached|staged|show-toplevel|abbrev-ref|tags|always)|HEAD|-[sb]+|-\d{1,3}", x)
                    for x in args[1:]), "changes")
        if verb == "diff":
            require(any(x in args for x in ("--stat", "--name-only", "--name-status")), "private")
            args[1:1] = ["--no-ext-diff", "--no-textconv"]
        args[0:0] = ["--no-pager", "--no-optional-locks", "-c", "core.fsmonitor=false"]
    elif prog == "journalctl":
        require(not any(a.startswith("-") and not re.fullmatch(
            r"-[buxnprke]|-n\d{1,3}|--(?:user|system|no-pager|boot|kernel|disk-usage|list-boots)", a)
                        for a in args), "changes")
        require(all(re.fullmatch(r"[-\w@.]+", a) for a in args))
        if not any(a.startswith("-n") or a in ("--list-boots", "--disk-usage") for a in args):
            args[0:0] = ["-n", "200"]
        args.insert(0, "--no-pager")
    elif prog == "dmesg":
        require(all(re.fullmatch(r"--level=[a-z,]+|-[THL]|--human|--kernel", a) for a in args), "changes")
        args.insert(0, "--nopager")
    elif prog == "smartctl":
        require(len(args) == 2 and args[0] in ("-H", "-a", "-A", "-i")
                and re.fullmatch(r"/dev/(?:nvme\d+(?:n\d+)?|sd[a-z])", args[1]), "changes")
    elif prog == "fdisk":
        require(args == ["-l"], "changes")
    elif prog == "lshw":
        require(args == ["-short"])
    elif prog == "dmidecode":
        require(args in (["-t", "memory"], ["-t", "processor"], ["-t", "bios"]))
    elif prog == "swapon":
        require(args in (["--show"], ["-s"]), "changes")
    elif prog == "pgrep":
        require((len(args) == 1 or len(args) == 2 and args[0] == "-l")
                and re.fullmatch(r"[a-zA-Z0-9_][\w.-]*", args[-1]), "private")
    elif prog == "ps":
        if len(args) >= 2 and args[0] == "-C":
            require(re.fullmatch(r"[a-zA-Z0-9_][\w.-]*", args[1]), "private")
            args_to_check = args[2:]
        else:
            args_to_check = args
        require(all(re.fullmatch(r"-[eAoCHLu]+|--no-headers|--sort=[-+%a-z,]+|"
                                 r"(?:(?:pid|ppid|comm|stat|etime|time|user|uid|%cpu|%mem|rss|vsz),?)+", a)
                    for a in args_to_check), "private")
    elif prog == "ss":
        require(all(re.fullmatch(r"-[atunlp4x6rs]+", a) for a in args), "changes")
    elif prog == "upower":
        require(args in (["-e"], ["-d"]) or len(args) == 2 and args[0] == "-i" and
                re.fullmatch(r"/org/freedesktop/UPower/devices/\w+", args[1]))
    elif prog == "resolvectl":
        require(args in (["status"], ["statistics"]), "changes")
    elif prog == "brightnessctl":
        require(args in (["get"], ["max"], ["info"], ["-l"]), "changes")
    elif prog == "date":
        require(all(a in ("-u", "--utc", "--iso-8601") or a.startswith("+") for a in args), "changes")
    elif prog == "which":
        require(args and all(re.fullmatch(r"[a-zA-Z0-9._+-]+", a) and not a.startswith("-") for a in args))
    elif prog in BASIC:
        if prog == "hostname":
            require(not args or args in (["-I"], ["-s"], ["-f"]), "changes")
        elif prog == "free":
            require(all(re.fullmatch(r"-[bkmghtw]+", a) for a in args))
        elif prog == "lsblk":
            require(all(re.fullmatch(r"-[oaflpnrb]+|[A-Z,:_0-9%-]+", a) for a in args))
        elif prog == "lspci":
            require(all(re.fullmatch(r"-[knnv]+", a) for a in args))
        elif prog == "sensors":
            require(args in ([], ["-j"], ["-u"]), "changes")
        else:
            require(all(re.fullmatch(r"-[a-zA-Z]+", a) for a in args))
    else:
        raise Review("unknown")
    classify(weights, prog, verb)
    prefix = ["/usr/bin/sudo", "-n", "--"] if elevated else []
    return [*prefix, "/usr/bin/" + prog, *args], elevated


# Bounded, reversible changes. No elevated commands, optional devices, scripts,
# chains or relative increments. Repeating a request must not compound it.
BAR_FLAGS = set("""
bar.showBackground bar.borderless bar.floatStyleShadow
bar.modules.activeWindow bar.modules.resources bar.modules.media bar.modules.mediaTitle
bar.modules.clockDate bar.modules.battery bar.modules.tray
bar.resources.showNetworkSpeed bar.resources.alwaysShowCpu bar.resources.showGpu
bar.resources.showVram bar.resources.cpuPerCoreSum bar.workspaces.monochromeIcons
bar.workspaces.showAppIcons bar.workspaces.alwaysShowNumbers
""".split())
BAR_RANGES = {
    "bar.workspaces.shown": (1, 10), "bar.workspaces.showNumberDelay": (0, 1000),
    "bar.mediaTitleWidth": (90, 350), "bar.centerModuleMinWidth": (80, 300),
}


def config_change(request, weights):
    key, value = request["command"], request.get("value")
    if key in BAR_FLAGS:
        require(type(value) is bool or value in ("true", "false"), "changes")
        value = value is True or value == "true"
    elif key in BAR_RANGES:
        if isinstance(value, str) and re.fullmatch(r"[0-9]{1,4}", value):
            value = int(value)
        lower, upper = BAR_RANGES[key]
        require(type(value) is int and lower <= value <= upper, "changes")
    else:
        raise Review("changes")
    classify(weights, "set_shell_config", "bounded")
    return {"decision": "allow", "reason": "adjust", "key": key, "value": value}


def adjustment(stage, weights):
    if not stage:
        return None
    program = stage[0].removeprefix("/usr/bin/")
    args = stage[1:]
    valid = False
    if program == "powerprofilesctl" and args[:1] == ["set"]:
        valid = len(args) == 2 and args[1] in ("balanced", "power-saver", "performance")
    elif program == "brightnessctl" and args[:1] in (["set"], ["s"]):
        valid = len(args) == 2 and re.fullmatch(r"(?:[1-9]\d|100)%", args[1])
    elif program in ("wpctl", "pactl") and len(args) == 3:
        action, device, value = args
        if program == "wpctl":
            valid = device in ("@DEFAULT_AUDIO_SINK@", "@DEFAULT_SINK@") and (
                action == "set-volume" and re.fullmatch(r"(?:[0-9]|[1-7]\d|80)%|0(?:\.[0-7]\d?|\.80?)?", value)
                or action == "set-mute" and value in ("1", "true"))
        else:
            valid = device == "@DEFAULT_SINK@" and (
                action == "set-sink-volume" and re.fullmatch(r"(?:[0-9]|[1-7]\d|80)%", value)
                or action == "set-sink-mute" and value in ("1", "true"))
    if not valid:
        return None
    classify(weights, program, "bounded")
    return {"decision": "allow", "reason": "adjust", "script": shlex.join(["/usr/bin/" + program, *args])}


def process_summary(stage):
    """Return process names without sending command lines, even over a pipe."""
    if not stage:
        return stage
    program = stage[0].removeprefix("/usr/bin/")
    args = stage[1:]
    if program == "pgrep" and len(args) == 2 and args[0] == "-a" and re.fullmatch(r"[\w][\w.-]*", args[1]):
        return ["pgrep", "-l", args[1]]
    if program == "ps":
        if args in (["-ef"], ["aux"], ["-aux"]):
            return ["ps", "-eo", "user,pid,ppid,stat,etime,%cpu,%mem,comm"]
        if args and args[0] in ("-C", "-eo", "-o", "-e", "-A") and args[-1].split(",")[-1] in ("cmd", "args", "command"):
            return [*stage[:-1], ",".join([*args[-1].split(",")[:-1], "comm"])]
    return stage


def read_ticket(path, kind, offset=1, limit=2000, info=None):
    """Tag one version and one range of a user-owned file, without reading it."""
    import hashlib
    info = os.lstat(path) if info is None else info
    if not (stat.S_ISREG(info.st_mode) and info.st_uid == os.geteuid() and info.st_nlink == 1
            and 0 < info.st_size <= 65536):
        raise ValueError("Invalid file")
    identity = (path, kind, offset, limit, info.st_dev, info.st_ino, info.st_size,
                info.st_mtime_ns, info.st_ctime_ns)
    return hashlib.sha256(json.dumps(identity).encode()).hexdigest()


def scoped_read(request):
    """Offer a chat-scoped grant only for a direct, bounded text read. An IP
    address, a filename, and a model's assertion cannot prove credential scope.
    The user confirms the scope and recipient in the approval card.
    """
    cmd = request.get("command")
    kind = request.get("kind")
    if kind == "run_shell_command":
        steps = split_steps(cmd)
        if len(steps) != 1:
            return None
        stage, _, redirect = steps[0]
        if redirect or len(stage) != 2 or stage[0] not in ("cat", "/usr/bin/cat", "/bin/cat"):
            return None
        cmd = stage[1]
    elif kind != "read_file":
        return None
    if not cmd or not cmd.startswith(("/", "~/")) or not cmd.isprintable():
        return None
    path = os.path.abspath(os.path.expanduser(cmd))
    parent = os.path.dirname(path)
    if not path.startswith(HOME + "/") or os.path.realpath(path) != path or HIGH_RISK.search(parent + "/"):
        return None
    filename = os.path.basename(path)
    if not re.search(r"^\.env(?:\.|$)|(?:^|[-_.])(?:token|password|secret|credentials?|api[_-]?key|lan|localhost)(?:[-_.]|$)", filename, re.I):
        return None
    if re.search(r"\.(?:key|pem|sqlite\d?|p12|kdbx|db|pfx|gpg|jks)$", filename, re.I):
        return None
    offset = request.get("offset", 1)
    limit = request.get("limit", 2000)
    if type(offset) is not int or type(limit) is not int or offset < 1 or not 1 <= limit <= 2000:
        return None
    ticket = read_ticket(path, kind, offset, limit)
    permitted = ticket in request.get("grants", [])
    return {"decision": "allow" if permitted else "confirm", "reason": "trusted" if permitted else "private",
            "path": path, "ticket": ticket, "offset": offset, "limit": limit}


def decide(request, weights):
    kind = request.get("kind")
    cmd = request.get("command")
    try:
        if kind == "set_shell_config":
            return config_change(request, weights)
        if kind in ("write_file", "edit_file"):
            raise Review("changes")
        if kind in ("read_file", "search_files", "list_files"):
            require(isinstance(cmd, str) and 0 < len(cmd) <= 4096 and cmd.isprintable(), "path")
            require(cmd == "~" or cmd.startswith("~/") or not cmd.startswith("~"), "path")
            # Some models invent a literal /home/user even when given a tilde
            # path. Resolve only missing placeholders for desktop read tools.
            display = {}
            if (re.match(r"^/home/user/\.config/(?:hypr|quickshell)(?:/|$)", cmd)
                    and ".." not in cmd.split("/") and not os.path.lexists("/home/user")):
                cmd = "~" + cmd[len("/home/user"):]
                display["displayPath"] = cmd
        if kind == "read_file":
            target = checked_path(os.path.expanduser(cmd), weights)
            return {"decision": "allow", "reason": "read", "path": target, **display}
        if kind == "mcp":
            raise Review("external")
        if kind in ("list_files", "search_files"):
            directory = checked_path(os.path.expanduser(cmd), weights, metadata=True)
            require(directory.startswith(HOME + "/") and os.path.isdir(directory), "scope")
            pattern = request.get("pattern", "")
            require(0 < len(pattern) <= 512 and not pattern.startswith(("/", "~")) and ".." not in pattern.split("/")
                    and not HIGH_RISK.search(pattern), "scope")
            return {"decision": "allow", "reason": "read", "path": directory, **display}
        require(kind == "run_shell_command")
        steps = split_steps(cmd)
        if len(steps) == 1 and not steps[0][2]:
            change = adjustment(steps[0][0], weights)
            if change:
                return change
        plan, pipeline, elevated, reduced = [], [], False, False
        for stage, op, redirect in steps:
            normalized = process_summary(stage)
            reduced |= normalized != stage
            args, privileged = validate(normalized, pipeline, weights)
            elevated |= privileged
            plan.append(shlex.join(args) + redirect)
            if op:
                plan.append(op)
            if op == "|":
                pipeline.append(args)
            else:
                pipeline.clear()
        # Never execute raw text that was merely similar to what was classified.
        reason = "summary" if reduced else "diagnostic" if elevated else "read"
        return {"decision": "allow", "reason": reason, "script": " ".join(plan)}
    except Review as review:
        if str(review) == "private":
            try:
                scoped = scoped_read(request)
                if scoped:
                    return scoped
            except (Review, TypeError, OSError, ValueError, AttributeError):
                pass
        return {"decision": "confirm", "reason": str(review)}
    except (OSError, ValueError, TypeError, AttributeError, IndexError, RecursionError):
        return {"decision": "confirm", "reason": "unknown"}


def audit(request, answer):
    """Store reason codes only. No free-form arguments, paths or chat text."""
    import time
    directory = os.path.expanduser("~/.local/share/flash-impulse/logs")
    os.makedirs(directory, mode=0o700, exist_ok=True)
    fd = os.open(os.path.join(directory, "command-audit.log"),
                 os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_WRONLY, 0o600)
    with os.fdopen(fd, "a") as stream:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            return
        kind = request.get("kind")
        if kind not in {"run_shell_command", "edit_file", "write_file", "read_file",
                        "search_files", "list_files", "set_shell_config", "mcp"}:
            kind = "other"
        stream.write(f"{time.time():.3f} | {kind} | {answer['decision']} | {answer['reason']}\n")


def serve():
    try:
        weights = load_model()
    except (OSError, ValueError):
        weights = None
    for line in sys.stdin:
        request = {}
        try:
            request = json.loads(line)
            mode = request.get("mode")
            if mode == "yolo":
                answer = {"decision": "allow", "reason": "yolo"}
            elif mode == "default":
                answer = {"decision": "confirm", "reason": "default"}
            elif mode == "auto" and weights:
                answer = decide(request, weights)
            else:
                answer = {"decision": "confirm", "reason": "unavailable"}
        except Exception:
            answer = {"decision": "confirm", "reason": "unavailable"}
        if isinstance(request, dict):
            try:
                audit(request, answer)
            except OSError:
                pass
            answer["id"] = request.get("id")
        print(json.dumps(answer, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    serve()
