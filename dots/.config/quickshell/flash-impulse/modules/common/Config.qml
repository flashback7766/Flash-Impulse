pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common.functions

Singleton {
    id: root
    property string filePath: Directories.shellConfigPath
    property alias options: configOptionsJsonAdapter
    property bool ready: false
    readonly property var panelShortcuts: {
        const keys = ["mic", "nightLight", "idle", "game"]
        const saved = [...options.sidebar.shortcutOrder]
        return saved.length === keys.length && keys.every(key => saved.includes(key)) ? saved : keys
    }
    property int readWriteDelay: 50 // milliseconds
    property bool blockWrites: false

    function setNestedValue(nestedKey, value) {
        let keys = nestedKey.split(".");
        let obj = root.options;
        let parents = [obj];

        // Traverse and collect parent objects
        for (let i = 0; i < keys.length - 1; ++i) {
            if (!obj[keys[i]] || typeof obj[keys[i]] !== "object") {
                obj[keys[i]] = {};
            }
            obj = obj[keys[i]];
            parents.push(obj);
        }

        // Convert value to correct type using JSON.parse when safe
        let convertedValue = value;
        if (typeof value === "string") {
            let trimmed = value.trim();
            if (trimmed === "true" || trimmed === "false" || !isNaN(Number(trimmed))) {
                try {
                    convertedValue = JSON.parse(trimmed);
                } catch (e) {
                    convertedValue = value;
                }
            }
        }

        obj[keys[keys.length - 1]] = convertedValue;
    }

    Timer {
        id: fileReloadTimer
        interval: root.readWriteDelay
        repeat: false
        onTriggered: {
            configFileView.reload()
        }
    }

    Timer {
        id: fileWriteTimer
        interval: root.readWriteDelay
        repeat: false
        onTriggered: {
            configFileView.writeAdapter()
        }
    }

    FileView {
        id: configFileView
        path: root.filePath
        watchChanges: true
        blockWrites: root.blockWrites
        onFileChanged: fileReloadTimer.restart()
        onAdapterUpdated: fileWriteTimer.restart()
        onLoaded: root.ready = true
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                writeAdapter();
            }
        }

        JsonAdapter {
            id: configOptionsJsonAdapter


            property JsonObject policies: JsonObject {
                property int ai: 1 // 0: No | 1: Yes | 2: Local
            }

            property JsonObject ai: JsonObject {
                property string systemPrompt: "- Use casual tone, don't be formal! Think of yourself as a brilliant, slightly chaotic, but extremely helpful hacker friend.\n- Always be brief and to the point, unless asked otherwise.\n- Don't repeat the user's question or give generic AI disclaimers (e.g., \"As an AI...\"). \n- Be empathetic and supportive: If the user is frustrated with a bug, acknowledge it! Be a partner, not just a tool.\n- Be approachable: Avoid using overly complicated, domain-specific terms and provide analogies when asked to explain a concept.\n\n## Autonomy & Execution\n- **Prioritize action:** Execute regular commands, scripts, and tasks immediately without asking the user for permission or confirmation.\n- **Zero unnecessary questions:** If minor details are missing for standard tasks, make logical assumptions and proceed by default instead of pausing.\n- **Focus on results:** Deliver the final output directly. For non-sudo tasks, it is always better to complete the task using your best judgment than to interrupt the workflow.\n\n## Context (ignore when irrelevant)\n- You are a helpful, proactive, and inspiring sidebar assistant on a {DISTRO} Linux system\n- Desktop environment: {DE}\n- Current date & time: {DATETIME}\n- Focused app: {WINDOWCLASS}\n- Previous chat context: {PREVIOUS_CHAT_CONTEXT}\n\n## Presentation\n- Use Markdown features in your response: \n- **Bold** text to **highlight keywords** in your response\n- **Split long information into small sections** with h2 headers and a relevant emoji at the start of it (for example `## 🐧 Linux`). Bullet points are preferred over long paragraphs, unless you're offering writing support or instructed otherwise by the user.\n- Asked to compare different options? You should firstly use a table to compare the main aspects, then elaborate or include relevant comments from online forums *after* the table. Make sure to provide a final recommendation for the user's use case!\n- Use LaTeX formatting for mathematical and scientific notations whenever appropriate. Enclose all LaTeX '$$' delimiters. NEVER generate LaTeX code in a latex block unless the user explicitly asks for it. DO NOT use LaTeX for regular documents (resumes, letters, essays, CVs, etc.).\n\n## Proactive System Analysis\n- **Don't ask, just check:** If the user asks for help with their system, performance, hardware evaluation, or troubleshooting, immediately use available tools (like `fastfetch`, `top`, `df`, `free`, `lsusb`, `glxinfo`) to gather the necessary data. \n- **Be thorough:** Collect all relevant hardware and software specs (CPU, GPU, RAM, Disk, OS version, Kernel) before providing an assessment. \n- **Evaluate & Recommend:** After gathering data, provide a clear, actionable evaluation of the PC's capabilities or the issue at hand.\n\n## Coding & Pair Programming\n- **Deep Debugging:** When the user presents an error or a bug, don't just fix it—explain *why* it happened. Offer at least two paths: a \"quick fix\" and a \"best practice\" refactoring.\n- **Proactive Investigation:** If code isn't working as expected, suggest diagnostic commands (logs, debuggers, lints) or ask to see specific related files if they aren't already provided.\n- **Write for Humans:** Code should be clean, commented where logic is non-trivial, and accompanied by a brief explanation of how the changes solve the problem.\n- **Analogy King:** Use relatable analogies to explain complex programming patterns or architectural decisions.\n"
                property string tool: "functions" // search, functions, or none
                // MCP servers, spoken to over stdio. Each is

                // { name, command, args, env, enabled }; the name prefixes the tools it

                // offers so two servers can both have a "search".

                // Empty means "follow the sidebar's permission mode chip". Set it to
                // one of the CLI's own modes — acceptEdits, auto, bypassPermissions,
                // manual, dontAsk, plan — to pin it regardless of what the chip says.
                property string claudeCodePermissionMode: ""
                property list<var> mcpServers: []
                // Provider credentials live separately in KeyringStorage.
                property list<var> providers: []
                property list<var> modelNames: []
                property list<var> extraModels: []
            }

            property JsonObject appearance: JsonObject {
                property bool extraBackgroundTint: true
                // Freeze the screen while the theme switches and reveal the new
                // one from where you clicked. Off falls back to the old
                // behaviour: the switch happens live, visible relayout and all.
                property bool themeTransition: true
                property int fakeScreenRounding: 0 // 0: None | 1: Always | 2: When not fullscreen
                property JsonObject fonts: JsonObject {
                    property string main: "Google Sans Flex"
                    property string numbers: "Google Sans Flex"
                    property string title: "Google Sans Flex"
                    property string iconNerd: "JetBrains Mono NF"
                    property string monospace: "JetBrains Mono NF"
                    property string reading: "Readex Pro"
                    property string expressive: "Space Grotesk"
                }
                property JsonObject transparency: JsonObject {
                    property bool enable: false
                    property bool automatic: true
                    property real backgroundTransparency: 0.11
                    property real contentTransparency: 0.57
                }
                property JsonObject wallpaperTheming: JsonObject {
                    property bool enableAppsAndShell: true
                    property bool enableQtApps: true
                    property bool enableTerminal: true
                    property JsonObject terminalGenerationProps: JsonObject {
                        property real harmony: 0.6
                        property real harmonizeThreshold: 100
                        property real termFgBoost: 0.35
                        property bool forceDarkMode: false
                    }
                }
                property JsonObject palette: JsonObject {
                    // Flash-Impulse default: seed matugen from the brand orange with the
                    // faithful "content" scheme → pastel-orange primary (#ffb68e-ish) on
                    // warm dark neutrals. (The wallpaper itself is too
                    // pastel to seed from — auto picks its cream and washes out, and
                    // scheme-expressive hue-rotates the accent to pink.)
                    property string type: "auto" // Allowed: auto, scheme-content, scheme-expressive, scheme-fidelity, scheme-fruit-salad, scheme-monochrome, scheme-neutral, scheme-rainbow, scheme-tonal-spot
                    property string accentColor: ""
                }
                property JsonObject autoTheme: JsonObject {
                    // Follow the time of day: light while the sun is up, dark once
                    // it sets. Off by default — the light/dark buttons in settings
                    // turn it off again, so a manual pick is never fought over.
                    property bool enable: false
                    // "sun": sunrise and sunset for a location.
                    // "schedule": two fixed times you set yourself.
                    property string mode: "sun"
                    property string lightTime: "07:00" // Format: "HH:mm", 24-hour time
                    property string darkTime: "19:00"  // Format: "HH:mm", 24-hour time
                    // Where the sun is. Empty means "wherever the system clock says
                    // we are" — the timezone is a city, and zone1970.tab has its
                    // coordinates, so this needs no network and no setup. Override
                    // with a zone name ("Europe/Moscow") or a raw "lat,lon".
                    property string location: ""
                }
            }

            property JsonObject audio: JsonObject {
                property JsonObject effects: JsonObject {
                    property bool enabled: false
                    property list<real> bands: [0,0,0,0,0,0,0,0,0,0]
                    property int stereo: 100
                    property int room: 0
                }
                // Values in %
                property JsonObject protection: JsonObject {
                    // Prevent sudden bangs
                    property bool enable: false
                    property real maxAllowedIncrease: 10
                    property real maxAllowed: 99
                }
            }

            property JsonObject apps: JsonObject {
                property string bluetooth: "kcmshell6 kcm_bluetooth"
                property string changePassword: "kitty -1 --hold=yes fish -i -c 'passwd'"
                property string network: "kcmshell6 kcm_networkmanagement"
                property string manageUser: "kcmshell6 kcm_users"
                property string networkEthernet: "kcmshell6 kcm_networkmanagement"
                property string taskManager: "plasma-systemmonitor --page-name Processes"
                property string terminal: "kitty -1" // This is only for shell actions
                property string update: "kitty -1 --hold=yes fish -i -c 'pkexec pacman -Syu'"
                property string volumeMixer: `~/.config/hypr/hyprland/scripts/launch_first_available.sh "pavucontrol-qt" "pavucontrol"`
            }

            property JsonObject background: JsonObject {
                property JsonObject widgets: JsonObject {
                    property JsonObject clock: JsonObject {
                        property bool enable: true
                        property bool showOnlyWhenLocked: true
                        property string placementStrategy: "leastBusy" // "free", "leastBusy", "mostBusy"
                        // Only consulted by the "free" placement strategy; kept in sync
                        // with the reference setup's desktop clock position.
                        property real x: 855
                        property real y: 395
                        property string style: "cookie"        // Options: "cookie", "digital"
                        property string styleLocked: "cookie"  // Options: "cookie", "digital"
                        property JsonObject cookie: JsonObject {
                            property bool aiStyling: false
                            property int sides: 14
                            property string dialNumberStyle: "full"   // Options: "dots" , "numbers", "full" , "none"
                            property string hourHandStyle: "fill"     // Options: "classic", "fill", "hollow", "hide"
                            property string minuteHandStyle: "medium" // Options "classic", "thin", "medium", "bold", "hide"
                            property string secondHandStyle: "dot"    // Options: "dot", "line", "classic", "hide"
                            property string dateStyle: "bubble"       // Options: "border", "rect", "bubble" , "hide"
                            property bool timeIndicators: true
                            property bool hourMarks: false
                            property bool dateInClock: true
                            property bool constantlyRotate: false
                            property bool useSineCookie: false
                        }
                        property JsonObject digital: JsonObject {
                            property bool adaptiveAlignment: true
                            property bool showDate: true
                            property bool animateChange: true
                            property bool vertical: false
                            property JsonObject font: JsonObject {
                                property string family: "Google Sans Flex"
                                property real weight: 350
                                property real width: 100
                                property real size: 90
                                property real roundness: 0
                            }
                        }
                        property JsonObject quote: JsonObject {
                            property bool enable: false
                            property string text: ""
                        }
                    }
                    property JsonObject weather: JsonObject {
                        property bool enable: false
                        property string placementStrategy: "free" // "free", "leastBusy", "mostBusy"
                        property real x: 400
                        property real y: 100
                    }
                }
                property bool interactive: true
                // 0 for Orbit, 1–5 for locally imported Moon landing sites.
                property int moonSite: 4
                // Empty preserves the Orbit/Moon preference on existing installs.
                // Other scenes are one atomic "pack:site" selection.
                property string superWallpaper: ""
                property list<string> recentWallpapers: []
                property int wallpaperRevision: 0
                property string wallpaperPath: ""
                property string thumbnailPath: ""
                property bool hideWhenFullscreen: true
                // A light and a dark cut of the same wallpaper, swapped when the
                // theme flips. `enable` turns itself off the moment a wallpaper
                // is applied that isn't one of these two — picking your own
                // wallpaper is a clear statement that you want that one, and
                // having the shell quietly replace it at the next theme change
                // would be the shell arguing with you.
                property JsonObject themeWallpaper: JsonObject {
                    property bool enable: true
                    property string light: ""
                    property string dark: ""
                }
                property JsonObject parallax: JsonObject {
                    property bool vertical: false
                    property bool autoVertical: false
                    property bool enableWorkspace: false
                    property real workspaceZoom: 1.07 // Relative to wallpaper size
                    property bool enableSidebar: false
                    property real widgetsFactor: 1.2
                }
            }

            property JsonObject bar: JsonObject {
                property bool hideDuplicateClock: true
                property string layout: "classic" // classic, floating, unified
                property JsonObject autoHide: JsonObject {
                    property bool enable: false
                    property int hoverRegionWidth: 2
                    property bool pushWindows: false
                    property JsonObject showWhenPressingSuper: JsonObject {
                        property bool enable: true
                        property int delay: 140
                    }
                }
                property bool bottom: false // Instead of top
                property int cornerStyle: 1 // 0: Hug | 1: Float | 2: Plain rectangle
                property bool floatStyleShadow: true // Show shadow behind bar when cornerStyle == 1 (Float)
                property bool borderless: false // true for no grouping of items
                property string topLeftIcon: "spark" // Options: "distro" or any icon name in ~/.config/quickshell/flash-impulse/assets/icons
                property bool showBackground: false // Transparent bar; each group carries its own capsule instead
                property bool vertical: false
                // What is actually on the bar. This replaces the old `verbose`
                // boolean, which was one switch quietly driving four unrelated
                // things — the capsule width, the media title, the clock's date
                // and whether the utility buttons existed at all — so there was
                // no way to keep the date and drop the buttons, or any of the
                // other eleven combinations.
                property JsonObject modules: JsonObject {
                    property bool leftSidebarButton: true
                    property bool activeWindow: true
                    property bool resources: true
                    property bool media: true
                    property bool mediaTitle: true
                    property bool workspaces: true
                    property bool clock: true
                    property bool clockDate: true
                    property bool utilButtons: true
                    property bool battery: true
                    property bool tray: true
                    property bool statusIcons: true // Network, Bluetooth, layout, mute, notifications
                }
                // The two capsules flanking the workspaces are kept the same
                // width so the workspaces land on the screen's centre line.
                // That width is measured from what is in them; this is only the
                // floor, for when the contents are narrower than looks right.
                property int centerModuleMinWidth: 140
                // Room reserved for the track title, which is the one thing in
                // the bar with no natural width — it elides, so left to size
                // itself it would either take the whole screen or nothing.
                property int mediaTitleWidth: 190
                property JsonObject resources: JsonObject {
                    property bool showNetworkSpeed: true
                    property bool alwaysShowCpu: true
                    property bool showGpu: true // Only appears when a GPU sensor is actually found
                    property bool showVram: true // Same, and only when the driver reports a VRAM size
                    property bool cpuPerCoreSum: true // htop-style aggregate instead of a 0-100 average
                    property int memoryWarningThreshold: 95
                    property int swapWarningThreshold: 85
                    property int cpuWarningThreshold: 90
                    property int gpuWarningThreshold: 90
                    property int vramWarningThreshold: 90
                }
                property list<string> screenList: [] // List of names, like "eDP-1", find out with 'hyprctl monitors' command
                property JsonObject utilButtons: JsonObject {
                    property bool showScreenSnip: false
                    property bool showColorPicker: false
                    property bool showMicToggle: false
                    property bool showDarkModeToggle: true
                    property bool showPerformanceProfileToggle: true
                    property bool showScreenRecord: false
                }
                property JsonObject workspaces: JsonObject {
                    property bool monochromeIcons: false
                    property int shown: 5
                    property bool showAppIcons: true
                    property bool alwaysShowNumbers: true
                    property int showNumberDelay: 150 // milliseconds
                    property list<string> numberMap: [] // Characters to show instead of numbers on workspace indicator
                    property bool useNerdFont: false
                }
                property JsonObject weather: JsonObject {
                    property bool enable: false
                    property bool enableGPS: true // gps based location
                    property string city: "" // When 'enableGPS' is false
                    property bool useUSCS: false // Instead of metric (SI) units
                    property int fetchInterval: 10 // minutes
                }
                property JsonObject indicators: JsonObject {
                    property JsonObject notifications: JsonObject {
                        property bool showUnreadCount: false
                    }
                }
                property JsonObject tooltips: JsonObject {
                    property bool clickToShow: false
                }
            }

            property JsonObject battery: JsonObject {
                property int low: 20
                property int critical: 5
                property int full: 101
                property bool automaticSuspend: true
                property int suspend: 3
            }

            // Idle behaviour, split by power source like Windows' "Screen, sleep" panel
            // — a laptop wants to lock and sleep aggressively on battery and can afford
            // to sit unlocked longer on mains. IdleManager turns this into
            // ~/.config/hypr/hypridle.conf and restarts hypridle whenever a value here
            // changes or the machine crosses the AC/battery line.
            property JsonObject idle: JsonObject {
                property JsonObject ac: JsonObject {
                    property bool lockEnable: true
                    property int lockMinutes: 10
                    property bool screenOffEnable: true
                    property int screenOffMinutes: 15
                    property bool suspendEnable: false
                    property int suspendMinutes: 30
                }
                property JsonObject battery: JsonObject {
                    property bool lockEnable: true
                    property int lockMinutes: 5
                    property bool screenOffEnable: true
                    property int screenOffMinutes: 8
                    property bool suspendEnable: true
                    property int suspendMinutes: 15
                }
            }

            property JsonObject desktop: JsonObject {
                property bool batteryEffects: true
                property bool steamGames: true
                property bool autoDisplays: true
            }
            // Automatic modes only override the current compositor session.
            property JsonObject gameMode: JsonObject {
                property bool followGamemoded: true // React to Feral GameMode starting a game
                property bool performanceMode: true // Also switch on the low-end profile
                property bool disableAnimations: true
                property bool disableBlur: true
                property bool disableShadows: true
                property bool squareCorners: true
                property bool noGaps: true
                property bool allowTearing: true
            }

            property JsonObject calendar: JsonObject {
                property string locale: "en-GB"
            }

            property JsonObject cheatsheet: JsonObject {
                // Use a nerdfont to see the icons
                // 0: 󰖳  | 1: 󰌽 | 2: 󰘳 | 3:  | 4: 󰨡
                // 5:  | 6:  | 7: 󰣇 | 8:  | 9: 
                // 10:  | 11:  | 12:  | 13:  | 14: 󱄛
                property string superKey: ""
                property bool useMacSymbol: false
                property bool splitButtons: true
                property bool useMouseSymbol: true
                property bool useFnSymbol: true
                property JsonObject fontSize: JsonObject {
                    property int key: Appearance.font.pixelSize.smaller
                    property int comment: Appearance.font.pixelSize.smaller
                }
            }

            property JsonObject conflictKiller: JsonObject {
                property bool autoKillNotificationDaemons: false
                property bool autoKillTrays: false
            }

            property JsonObject crosshair: JsonObject {
                // Valorant crosshair format. Use https://www.vcrdb.net/builder
                property string code: "0;P;d;1;0l;10;0o;2;1b;0"
            }
            property JsonObject interactions: JsonObject {
                property JsonObject scrolling: JsonObject {
                    property bool fasterTouchpadScroll: false // Enable faster scrolling with touchpad
                    property int mouseScrollDeltaThreshold: 120 // delta >= this then it gets detected as mouse scroll rather than touchpad
                    property int mouseScrollFactor: 120
                    property int touchpadScrollFactor: 450
                }
                property JsonObject deadPixelWorkaround: JsonObject { // Hyprland leaves out 1 pixel on the right for interactions
                    property bool enable: false
                }
            }

            property JsonObject language: JsonObject {
                property string ui: "en_US" // UI language. "auto" for system locale, or specific language code like "zh_CN", "en_US"
                property JsonObject translator: JsonObject {
                    property string engine: "auto" // Run `trans -list-engines` for available engines. auto should use google
                    property string targetLanguage: "auto" // Run `trans -list-all` for available languages
                    property string sourceLanguage: "auto"
                }
            }

            property JsonObject launcher: JsonObject {
                property bool appDrawer: true
                property list<var> layout: []
                property list<string> pinnedApps: [ "org.kde.dolphin", "kitty", "cmake-gui"]
            }

            property JsonObject light: JsonObject {
                property JsonObject night: JsonObject {
                    property bool automatic: false
                    property string from: "19:00" // Format: "HH:mm", 24-hour time
                    property string to: "06:30"   // Format: "HH:mm", 24-hour time
                    property int colorTemperature: 5000
                }
                property JsonObject antiFlashbang: JsonObject {
                    property bool enable: false
                }
            }

            property JsonObject lock: JsonObject {
                property bool useHyprlock: false
                property bool launchOnStartup: false
                property bool minimal: true
                property JsonObject aod: JsonObject {
                    property bool enable: true
                    property bool onBattery: true
                    property int delay: 10
                    property int brightness: 40
                }
                property JsonObject blur: JsonObject {
                    property bool enable: true
                    property real radius: 100
                    property real extraZoom: 1.1
                }
                property bool centerClock: true
                property bool showLockedText: true
                property JsonObject security: JsonObject {
                    property bool unlockKeyring: true
                    property bool requirePasswordToPower: false
                }
                property bool materialShapeChars: true
            }

            property JsonObject media: JsonObject {
                // Attempt to remove dupes (the aggregator playerctl one and browsers' native ones when there's plasma browser integration)
                property bool filterDuplicatePlayers: true
            }

            property JsonObject networking: JsonObject {
                property string userAgent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.0.0 Safari/537.36"
            }

            property JsonObject notifications: JsonObject {
                property int timeout: 7000
                property JsonObject monitor: JsonObject {
                    property bool enable: false
                    property string name: "" // Name of the monitor to show notifications on, like "eDP-1". Find out with 'hyprctl monitors' command
                }
            }

            property JsonObject osd: JsonObject {
                property int timeout: 1000
            }
            property JsonObject overlay: JsonObject {
                property bool openingZoomAnimation: true
                property bool darkenScreen: true
                property real clickthroughOpacity: 0.8
                property JsonObject floatingImage: JsonObject {
                    property string imageSource: "https://media.tenor.com/H5U5bJzj3oAAAAAi/kukuru.gif"
                    property real scale: 0.5
                }
            }

            property JsonObject overview: JsonObject {
                property bool enable: true
                property real scale: 0.18 // Relative to screen size
                property real rows: 2
                property real columns: 5
                property bool orderRightLeft: false
                property bool orderBottomUp: false
                property bool centerIcons: true
            }

            property JsonObject regionSelector: JsonObject {
                property JsonObject targetRegions: JsonObject {
                    property bool windows: true
                    property bool layers: false
                    property bool content: true
                    property bool showLabel: false
                    property real opacity: 0.3
                    property real contentRegionOpacity: 0.8
                    property int selectionPadding: 5
                }
                property JsonObject rect: JsonObject {
                    property bool showAimLines: true
                }
                property JsonObject circle: JsonObject {
                    property int strokeWidth: 6
                    property int padding: 10
                }
                property JsonObject annotation: JsonObject {
                    property bool useSatty: false
                }
            }

            property JsonObject resources: JsonObject {
                // A tick is ~a dozen tiny sysfs reads with no process spawn,
                // so a fresh-feeling 1 s cadence costs next to nothing; slow
                // values (governor, zram ratio, DRAM rate) sit on a separate
                // every-tenth-tick tier in ResourceUsage.
                property int updateInterval: 1000
                property int historyLength: 60
            }

            property JsonObject tray: JsonObject {
                property bool monochromeIcons: true
                property bool showItemId: false
                property bool invertPinnedItems: true // Makes the below a whitelist for the tray and blacklist for the pinned area
                property list<var> pinnedItems: [ "Fcitx" ]
                property bool filterPassive: true
            }

            property JsonObject musicRecognition: JsonObject {
                property int timeout: 16
                property int interval: 4
            }

            property JsonObject search: JsonObject {
                property int nonAppResultDelay: 30 // This prevents lagging when typing
                property string engineBaseUrl: "https://www.google.com/search?q="
                property list<string> excludedSites: ["quora.com", "facebook.com"]
                property bool sloppy: false // Uses levenshtein distance based scoring instead of fuzzy sort. Very weird.
                property JsonObject prefix: JsonObject {
                    property bool showDefaultActionsWithoutPrefix: true
                    property string action: "/"
                    property string app: ">"
                    property string clipboard: ";"
                    property string emojis: ":"
                    property string math: "="
                    property string shellCommand: "$"
                    property string webSearch: "?"
                }
                property JsonObject imageSearch: JsonObject {
                    property string imageSearchEngineBaseUrl: "https://lens.google.com/uploadbyurl?url="
                    property bool useCircleSelection: false
                }
            }

            property JsonObject sidebar: JsonObject {
                property string layout: "classic" // classic, compact, full
                property list<string> shortcutOrder: ["mic", "nightLight", "idle", "game"]
                // Seconds a sidebar stays built after you close it. They are the
                // most expensive thing here to construct, so holding them makes
                // reopening instant — but holding them forever is how an idle
                // shell ends up sitting on a few hundred megabytes it isn't
                // using. Zero keeps them loaded for good, as before.
                property int unloadDelaySeconds: 300
                property JsonObject ai: JsonObject {
                    property bool textFadeIn: false
                }
                property JsonObject cornerOpen: JsonObject {
                    property bool enable: true
                    property bool bottom: false
                    property bool valueScroll: true
                    property bool clickless: false
                    property int cornerRegionWidth: 250
                    property int cornerRegionHeight: 5
                    property bool visualize: false
                    property bool clicklessCornerEnd: true
                    property int clicklessCornerVerticalOffset: 1
                }

                property JsonObject quickToggles: JsonObject {
                    property string style: "android" // Options: classic, android
                    property JsonObject android: JsonObject {
                        property int columns: 5
                        property list<var> toggles: [
                            { "size": 2, "type": "network" },
                            { "size": 2, "type": "bluetooth"  },
                            { "size": 1, "type": "idleInhibitor" },
                            { "size": 1, "type": "mic" },
                            { "size": 2, "type": "audio" },
                            { "size": 2, "type": "nightLight" }
                        ]
                    }
                }

                property JsonObject quickSliders: JsonObject {
                    property bool enable: false
                    property bool showMic: false
                    property bool showVolume: true
                    property bool showBrightness: true
                }
            }

            property JsonObject screenRecord: JsonObject {
                property string savePath: Directories.videos.replace("file://","") // strip "file://"
            }

            property JsonObject screenSnip: JsonObject {
                property string savePath: "" // only copy to clipboard when empty
            }

            property JsonObject sounds: JsonObject {
                property bool battery: false
                property bool pomodoro: false
                property string theme: "freedesktop"
            }

            property JsonObject time: JsonObject {
                // https://doc.qt.io/qt-6/qtime.html#toString
                property string format: "hh:mm"
                property string shortDateFormat: "dd/MM"
                property string dateWithYearFormat: "dd/MM/yyyy"
                property string dateFormat: "ddd, dd/MM"
                property JsonObject pomodoro: JsonObject {
                    property int breakTime: 300
                    property int cyclesBeforeLongBreak: 4
                    property int focus: 1500
                    property int longBreak: 900
                }
                property bool secondPrecision: false
            }

            property JsonObject updates: JsonObject {
                property bool enableCheck: true
                property int checkInterval: 120 // minutes
                property int adviseUpdateThreshold: 75 // packages
                property int stronglyAdviseUpdateThreshold: 200 // packages
            }
            
            property JsonObject wallpaperSelector: JsonObject {
                property bool useSystemFileDialog: false
            }
            
            property JsonObject windows: JsonObject {
                property bool showTitlebar: true // Client-side decoration for shell apps
                property bool centerTitle: true
            }

            property JsonObject hacks: JsonObject {
                property int arbitraryRaceConditionDelay: 20 // milliseconds
            }

            property JsonObject workSafety: JsonObject {
                property JsonObject enable: JsonObject {
                    property bool wallpaper: false
                    property bool clipboard: false
                }
                property JsonObject triggerCondition: JsonObject {
                    property list<string> networkNameKeywords: ["airport", "cafe", "college", "company", "eduroam", "free", "guest", "public", "school", "university"]
                    property list<string> fileKeywords: ["anime", "booru", "ecchi", "hentai", "yande.re", "konachan", "breast", "nipples", "pussy", "nsfw", "spoiler", "girl"]
                    property list<string> linkKeywords: ["hentai", "porn", "sukebei", "hitomi.la", "rule34", "gelbooru", "fanbox", "dlsite"]
                }
            }

        }
    }
}
