pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell
import Quickshell.Io

// Only the shell owns the live overrides. Settings follows the published state.
// Older releases persisted temporary performance changes. Restore those once.
Singleton {
    id: root

    readonly property var opts: Config.options?.gameMode ?? null

    // True only in the process that called ensureLoaded() — the shell.
    property bool owns: false

    // A game registered with Feral GameMode. Independent of the manual toggle.
    property bool gamemodedActive: false
    // The quick toggle in the sidebar and in settings.
    property bool manualEnabled: false
    // An explicit Off wins over detection until the last game exits. This
    // leaves the user's Steam and Feral preferences intact for the next game.
    property bool paused: false
    readonly property bool follows: owns && Config.ready && (opts?.followGamemoded ?? true)
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
    // What the owner last wrote to the state file. The only thing a process
    // that isn't the owner has any business believing.
    property bool publishedActive: false
    property bool publishedGamemoded: false

    // Whether a game is running, answered correctly in any process: the owner
    // knows first-hand, everyone else reads what it published. Without this the
    // settings app would always claim no game was running, since only the owner
    // watches gamemoded.
    readonly property bool steam: root.owns && Config.options.desktop.steamGames &&
        HyprlandData.windowList.some(w => /^steam_app_[1-9][0-9]*$/i.test(w.class ?? ""))
    readonly property bool gameRunning: root.owns ? ((root.follows && root.gamemodedActive) || root.steam) : root.publishedGamemoded
    readonly property bool saving: root.owns && Config.options.desktop.batteryEffects && UPower.onBattery
    readonly property string profile: root.active ? "game" : root.saving ? "battery" : "normal"

    readonly property bool active: root.owns
        ? root.manualEnabled || (root.gameRunning && !root.paused) : root.publishedActive
    readonly property string hint: !gameRunning ? Translation.tr("Game mode")
        : active ? Translation.tr("Game mode is on. Turn it off until the game closes.")
        : Translation.tr("Game mode is paused until the game closes.")

    // Set while startup reconciliation is still deciding, so the normal
    // active-changed path doesn't fire against a half-known world.
    property bool reconciling: true

    readonly property string statePath: FileUtils.trimFileProtocol(`${Directories.state}/user/gamemode-state.json`)

    // Called from shell.qml. Constructing the singleton is what starts the
    // watching, and claiming ownership is what makes it the one that acts.
    function ensureLoaded(): void {
        root.owns = true;
        Qt.callLater(root.reconcile)
    }

    // Anything that isn't the owner asks it to flip the switch.
    function requestManual(value: bool): void {
        if (root.owns) {
            root.paused = !value && root.gameRunning
            // Resuming an automatically detected game must not pin it on.
            root.manualEnabled = value && !root.gameRunning
            return;
        }
        Quickshell.execDetached(["qs", "-c", "flash-impulse", "ipc", "call", "gamemode", value ? "on" : "off"]);
    }

    // A config-only reload restores the owner's exact values, including custom
    // overrides. Never rewrite custom/variables.lua when power or focus changes.
    property string applied: ""
    property bool queryDone: false
    function applyEffects() {
        if (!root.owns || root.reconciling || !Config.ready) return;
        if (effectProc.running) { settle.restart(); return; }
        const game = root.active;
        const o = root.opts;
        const cheap = root.saving || (game && o.performanceMode);
        const lua = [];
        if (cheap)
            lua.push("decoration={blur={size=3,passes=1},shadow={enabled=false}}");
        if (game && o.disableAnimations) lua.push("animations={enabled=false}");
        if (game && o.noGaps) lua.push("general={gaps_in=0,gaps_out=0,border_size=1}");
        if (game && o.allowTearing) lua.push("general={allow_tearing=true}");
        if (game && o.disableShadows) lua.push("decoration={shadow={enabled=false}}");
        if (game && o.squareCorners) lua.push("decoration={rounding=0}");
        if ((game && o.disableBlur) || root.saving) lua.push("decoration={blur={enabled=false}}");
        const code = lua.map(x => "hl.config({" + x + "})").join(";");
        if (root.applied === code) return;
        if (root.applied) {
            root.applied = "";
            effectProc.exec(["hyprctl", "reload", "config-only"]);
            return;
        }
        if (code) {
            root.applied = code;
            effectProc.exec(["hyprctl", "eval", code]);
        }
    }
    Process {
        id: effectProc
        onExited: code => {
            if (code !== 0) console.warn("[GameMode] Failed to apply compositor settings");
            else settle.restart();
        }
    }
    Timer { id: settle; interval: 250; onTriggered: root.applyEffects() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (root.owns && event.name === "configreloaded") {
                root.applied = "";
                settle.restart();
            }
        }
    }
    Connections {
        target: Config
        function onReadyChanged() { Qt.callLater(root.reconcile); settle.restart() }
    }
    readonly property string effectOptions: root.opts ? JSON.stringify([root.opts.disableAnimations,
        root.opts.disableBlur, root.opts.disableShadows, root.opts.noGaps, root.opts.squareCorners,
        root.opts.allowTearing, root.opts.performanceMode]) : ""
    onEffectOptionsChanged: settle.restart()
    onSavingChanged: { settle.restart(); if (root.owns) stateFile.publish() }
    onActiveChanged: { settle.restart(); if (root.owns) stateFile.publish() }
    onGameRunningChanged: {
        if (!root.owns || root.reconciling) return
        if (!root.gameRunning) root.paused = false
        stateFile.publish()
    }
    onManualEnabledChanged: { if (root.owns) stateFile.publish() }

    // ------------------------------------------------------------- discovery --
    // Whether a game is running *right now*, asked once at startup. The monitor
    // below only reports changes, so without this a shell restarted while a
    // game is already running would believe nothing was going on.
    Process {
        id: initialQuery
        running: root.follows
        command: ["busctl", "--user", "get-property", "com.feralinteractive.GameMode",
            "/com/feralinteractive/GameMode", "com.feralinteractive.GameMode", "ClientCount"]
        stdout: StdioCollector {
            id: initialOut
            onStreamFinished: {
                root.gamemodedActive = root.follows && Number(initialOut.text.trim().split(/\s+/).pop()) > 0;
                root.queryDone = true;
                root.reconcile();
            }
        }
        onExited: exitCode => {
            // gamemoded not running at all: no games, by definition.
            if (exitCode !== 0) {
                root.queryDone = true;
                root.gamemodedActive = false;
                root.reconcile();
            }
        }
    }

    Process {
        id: monitor
        running: root.follows
        command: ["gdbus", "monitor", "--session", "--dest", "com.feralinteractive.GameMode"]
        stdout: SplitParser {
            onRead: line => {
                // "…PropertiesChanged ('com.feralinteractive.GameMode', {'ClientCount': <1>}, @as [])"
                const m = line.match(/'ClientCount':\s*<(\d+)>/);
                if (m) {
                    root.gamemodedActive = parseInt(m[1], 10) > 0;
                    return;
                }
                // The daemon exiting is not a PropertiesChanged — it just stops
                // owning the name, and any game it was tracking is gone with it.
                if (line.includes("does not have an owner") || line.includes("is not owned"))
                    root.gamemodedActive = false;
            }
        }
    }

    // ----------------------------------------------------------- reconciling --
    onFollowsChanged: {
        if (!follows) gamemodedActive = false
        Qt.callLater(root.reconcile)
    }
    function reconcile(): void {
        if (!root.owns || !Config.ready || !root.reconciling || !stateFile.ready ||
                (root.follows && !root.queryDone) || !PerformanceMode.loaded) return;
        root.paused = stateFile.savedPause && root.gameRunning
        root.reconciling = false;
        root.manualEnabled = stateFile.savedManual;
        if (stateFile.wasActive) root.applied = "previous session";
        settle.restart();

        // A leftover record means a previous version ended while a
        // game was — reboot, crash, power loss — so undo what was never undone.
        if (stateFile.hasRecord) {
            const previous = stateFile.previousPerformanceMode;
            stateFile.hasRecord = false;
            console.log(`[GameMode] Stale game-mode state found; restoring performance mode to ${previous}.`);
            PerformanceMode.setEnabled(previous);
        }
        stateFile.publish();
    }

    Connections {
        target: PerformanceMode
        function onLoadedChanged() {
            if (PerformanceMode.loaded)
                root.reconcile();
        }
    }

    FileView {
        id: stateFile
        path: Qt.resolvedUrl(root.statePath)
        // Read synchronously: reconcile() runs once at startup and has to make a
        // decision, not schedule one.
        blockLoading: true
        preload: true
        atomicWrites: true
        // Non-owners follow along by watching this rather than by guessing.
        watchChanges: true
        // The file legitimately doesn't exist most of the time.
        printErrors: false

        property bool savedManual: false
        property bool savedPause: false
        property bool wasActive: false
        property bool hasRecord: false
        property bool previousPerformanceMode: false
        property bool ready: false

        function parse(): void {
            try {
                const text = stateFile.text();
                if (text.trim().length > 0) {
                    const data = JSON.parse(text);
                    root.publishedActive = data.active === true;
                    root.publishedGamemoded = data.gameRunning === true;
                    // A non-owner must not adopt the owner's manual flag as its
                    // own — `active` above is what it reads, and manualEnabled
                    // staying false keeps requestManual() going over IPC.
                    stateFile.savedManual = data.manualEnabled === true;
                    stateFile.savedPause = data.paused === true && data.session === root.session;
                    stateFile.wasActive = data.active === true || data.saving === true;
                    stateFile.hasRecord = data.restore !== undefined && data.restore !== null;
                    stateFile.previousPerformanceMode = stateFile.hasRecord && data.restore.previousPerformanceMode === true;
                } else {
                    root.publishedActive = false;
                    root.publishedGamemoded = false;
                    stateFile.hasRecord = false;
                }
            } catch (e) {
                console.warn("[GameMode] Unreadable state file; ignoring it.");
                stateFile.hasRecord = false;
            }
            stateFile.ready = true;
            root.reconcile();
        }

        // Only the owner writes. Publishing `active` is what lets the settings
        // app show the right thing without running a second copy of all this.
        function publish(): void {
            if (!root.owns || root.reconciling) return;
            const data = {
                active: root.active,
                manualEnabled: root.manualEnabled,
                paused: root.paused,
                session: root.session,
                saving: root.saving,
                gameRunning: root.gameRunning
            };
            if (stateFile.hasRecord)
                data.restore = {
                    previousPerformanceMode: stateFile.previousPerformanceMode
                };
            stateFile.setText(JSON.stringify(data));
        }

        onLoaded: stateFile.parse()
        onFileChanged: { if (!root.owns) stateFile.reload() }
        onLoadFailed: {
            // No file is the normal case — nothing was interrupted.
            root.publishedActive = false;
            stateFile.hasRecord = false;
            stateFile.ready = true;
            root.reconcile();
        }
    }

    IpcHandler {
        target: "gamemode"

        function on(): string {
            root.requestManual(true);
            return "ok";
        }

        function off(): string {
            root.requestManual(false);
            return "ok";
        }

        function toggle(): string {
            root.requestManual(!root.active);
            return root.active ? "on" : "off";
        }

        function status(): string {
            return root.active ? "on" : "off";
        }
    }
}
