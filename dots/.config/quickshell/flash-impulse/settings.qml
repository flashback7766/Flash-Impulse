//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QSG_USE_SIMPLE_ANIMATION_DRIVER=1
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Adjust this to make the app smaller or larger
//@ pragma Env QT_SCALE_FACTOR=1

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
// Register the power profile model used by the lazily loaded Battery page.
import qs.modules.common.models.quickToggles
import qs.modules.settings

ApplicationWindow {
    id: root
    objectName: "flashImpulseSettings"
    // Only the selected page is created. Keep the searchable metadata
    // independent of its services and controls.
    readonly property var pages: [
        {
            id: "home",
            name: Translation.tr("Home"),
            icon: "home",
            category: "",
            description: Translation.tr("Wallpaper, layout and performance"),
            keywords: "quick start overview dashboard game mode performance режим игры производительность главная игровой режим игра скорость эффекты",
            component: "modules/settings/pages/Home.qml"
        },

        {
            id: "style",
            name: Translation.tr("Theme & color"),
            icon: "palette",
            category: Translation.tr("Appearance"),
            description: Translation.tr("Light and dark, when to switch, and how colors are derived"),
            keywords: "dark light auto sunset schedule palette scheme accent transparency material you тема темы тёмная светлая закат расписание палитра прозрачность акцент скругление",
            component: "modules/settings/pages/Theme.qml"
        },
        {
            id: "wallpaper",
            name: Translation.tr("Wallpaper"),
            icon: "wallpaper",
            category: Translation.tr("Appearance"),
            description: Translation.tr("The image behind everything, and how it reacts to the workspace"),
            keywords: "background image parallax selector picker moon orbit earth mars geometry snow mountain saturn super wallpaper apk zip луна земля марс сатурн геометрия горы фон обои заставка параллакс картинка изображение",
            component: "modules/settings/pages/Wallpaper.qml"
        },
        {
            id: "fonts",
            name: Translation.tr("Fonts"),
            icon: "text_fields",
            category: Translation.tr("Appearance"),
            description: Translation.tr("Typefaces for the shell, numbers, code and reading"),
            keywords: "font typeface family monospace reading expressive title шрифт шрифты размер моноширинный",
            component: "modules/settings/pages/Fonts.qml"
        },
        {
            id: "colorgen",
            name: Translation.tr("Color generation"),
            icon: "colors",
            category: Translation.tr("Appearance"),
            description: Translation.tr("How the palette is extracted from the wallpaper"),
            keywords: "material colors generate contrast harmony terminal генерация цвета терминал контраст",
            component: "modules/settings/pages/ColorGeneration.qml"
        },
        {
            id: "desktopclock",
            name: Translation.tr("Desktop clock"),
            icon: "clock_loader_40",
            category: Translation.tr("Appearance"),
            description: Translation.tr("The clock widget drawn on the wallpaper"),
            keywords: "clock analog digital cookie dial hands date quote widget часы время виджет рабочий стол",
            component: "modules/settings/pages/DesktopClock.qml"
        },
        {
            id: "desktopweather",
            name: Translation.tr("Desktop weather"),
            icon: "weather_mix",
            category: Translation.tr("Appearance"),
            description: Translation.tr("The weather widget drawn on the wallpaper"),
            keywords: "weather widget forecast desktop погода виджет рабочий стол",
            component: "modules/settings/pages/DesktopWeather.qml"
        },

        {
            id: "bar",
            name: Translation.tr("Bar"),
            icon: "toast",
            iconRotation: 180,
            category: Translation.tr("Shell"),
            description: Translation.tr("Where the bar sits and what shape it takes"),
            keywords: "bar panel position top bottom left right corner style float hide background бар панель верхняя нижняя скрывать положение островки",
            component: "modules/settings/pages/Bar.qml"
        },
        {
            id: "barmodules",
            name: Translation.tr("Bar contents"),
            icon: "widgets",
            category: Translation.tr("Shell"),
            description: Translation.tr("Which modules are on it, and how wide the capsules get"),
            keywords: "tray systray utility buttons screenshot color picker keyboard weather tooltip notification count modules resources media clock battery status icons width verbose бар панель модули трей кнопки ресурсы иконки ширина",
            component: "modules/settings/pages/BarModules.qml"
        },
        {
            id: "workspaces",
            name: Translation.tr("Workspaces"),
            icon: "workspaces",
            category: Translation.tr("Shell"),
            description: Translation.tr("How many are shown, and how they are numbered"),
            keywords: "workspace numbers app icons scroll рабочие столы пространства номера приложения прокрутка",
            component: "modules/settings/pages/Workspaces.qml"
        },
        {
            id: "sidebars",
            name: Translation.tr("Sidebars"),
            icon: "side_navigation",
            category: Translation.tr("Shell"),
            description: Translation.tr("The left AI panel and the right quick-settings panel"),
            keywords: "sidebar left right quick toggles sliders corner open translator сайдбар боковая панель правая левая переключатели переводчик",
            component: "modules/settings/pages/Sidebars.qml"
        },
        {
            id: "overview",
            name: Translation.tr("Overview & launcher"),
            icon: "overview_key",
            category: Translation.tr("Shell"),
            description: Translation.tr("App drawer, pinned apps and workspace grid"),
            keywords: "overview launcher launchpad app drawer folders search grid rows columns scale обзор меню сетка папки масштаб столы строки столбцы запуск приложений",
            component: "modules/settings/pages/Overview.qml"
        },
        {
            id: "notifications",
            name: Translation.tr("Notifications"),
            icon: "notifications",
            category: Translation.tr("Shell"),
            description: Translation.tr("Popup behaviour and timeouts"),
            keywords: "notification popup timeout do not disturb уведомления время не беспокоить",
            component: "modules/settings/pages/Notifications.qml"
        },
        {
            id: "osd",
            name: Translation.tr("On-screen display"),
            icon: "voting_chip",
            category: Translation.tr("Shell"),
            description: Translation.tr("The volume and brightness overlay"),
            keywords: "osd volume brightness overlay timeout громкость яркость индикатор",
            component: "modules/settings/pages/Osd.qml"
        },
        {
            id: "lockscreen",
            name: Translation.tr("Lock screen"),
            icon: "lock",
            category: Translation.tr("Shell"),
            description: Translation.tr("What the lock screen shows, and how it behaves"),
            keywords: "lock screen idle blur security password fingerprint interactive wallpaper orbit moon луна always on aod brightness экран блокировки яркость аод обои часы пароль отпечаток размытие",
            component: "modules/settings/pages/LockScreen.qml"
        },
        {
            id: "overlays",
            name: Translation.tr("Overlays"),
            icon: "point_scan",
            category: Translation.tr("Shell"),
            description: Translation.tr("Crosshair and floating image, drawn over everything"),
            keywords: "overlay crosshair floating image gaming прицел оверлей картинка",
            component: "modules/settings/pages/Overlays.qml"
        },
        {
            id: "screencapture",
            name: Translation.tr("Screen capture"),
            icon: "screenshot_frame_2",
            category: Translation.tr("Shell"),
            description: Translation.tr("Region selection for screenshots and Google Lens"),
            keywords: "screenshot snip region selector google lens circle to search ocr скриншот снимок захват экрана распознавание текста",
            component: "modules/settings/pages/ScreenCapture.qml"
        },
        {
            id: "cheatsheet",
            name: Translation.tr("Cheat sheet"),
            icon: "keyboard",
            category: Translation.tr("Shell"),
            description: Translation.tr("The keybind reference and its keyboard glyphs"),
            keywords: "cheatsheet keybinds shortcuts super key periodic table шпаргалка горячие клавиши сочетания бинды",
            component: "modules/settings/pages/CheatSheet.qml"
        },

        {
            id: "audio",
            name: Translation.tr("Audio"),
            icon: "volume_up",
            category: Translation.tr("System"),
            description: Translation.tr("Equalizer, stereo width and volume limits"),
            keywords: "audio volume sound protection overdrive increment eq equalizer bass spatial stereo room звук громкость защита лимит шаг эквалайзер бас объём стерео",
            component: "modules/settings/pages/Audio.qml"
        },
        {
            id: "battery",
            name: Translation.tr("Power & Battery"),
            icon: "battery_android_full",
            category: Translation.tr("System"),
            description: Translation.tr("Power profiles, adaptive charging, and cooling modes"),
            keywords: "battery power charge low critical suspend automatic suspend threshold fan cooling ppd батарея заряд аккумулятор вентилятор питание",
            component: "modules/settings/pages/Battery.qml"
        },
        {
            id: "time",
            name: Translation.tr("Time & date"),
            icon: "nest_clock_farsight_analog",
            category: Translation.tr("System"),
            description: Translation.tr("Clock format across the shell"),
            keywords: "time date format 24 hour clock часы время дата формат",
            component: "modules/settings/pages/TimeDate.qml"
        },
        {
            id: "language",
            name: Translation.tr("Language"),
            icon: "language",
            category: Translation.tr("System"),
            description: Translation.tr("Interface language, and generating a missing translation"),
            keywords: "language locale translation translate gemini язык перевод локализация",
            component: "modules/settings/pages/Language.qml"
        },
        {
            id: "sounds",
            name: Translation.tr("Sounds"),
            icon: "notification_sound",
            category: Translation.tr("System"),
            description: Translation.tr("Feedback sounds for shell events"),
            keywords: "sound effects feedback click notification звуки эффекты уведомления",
            component: "modules/settings/pages/Sounds.qml"
        },
        {
            id: "privacy",
            name: Translation.tr("Privacy & policies"),
            icon: "shield_person",
            category: Translation.tr("System"),
            description: Translation.tr("What the shell is allowed to do, and what it hides at work"),
            keywords: "policy ai weather privacy work safety nsfw blur keywords network конфиденциальность приватность скрыть размытие",
            component: "modules/settings/pages/Privacy.qml"
        },
        {
            id: "displays",
            name: Translation.tr("Displays"),
            icon: "monitor",
            category: Translation.tr("System"),
            description: Translation.tr("Arrangement, resolution, refresh rate and scale per screen"),
            keywords: "display monitor screen resolution refresh rate hz scale orientation rotate arrangement multi-monitor монитор экран разрешение частота герцы масштаб поворот",
            component: "modules/settings/pages/Displays.qml"
        },
        {
            id: "idlepower",
            name: Translation.tr("Idle & power"),
            icon: "bedtime",
            category: Translation.tr("System"),
            description: Translation.tr("When the screen locks, turns off and sleeps — on battery and plugged in"),
            keywords: "idle sleep suspend lock timeout screen off power battery ac простой ожидание сон блокировка питание экран",
            component: "modules/settings/pages/IdlePower.qml"
        },
        {
            id: "nightlight",
            name: Translation.tr("Night light"),
            icon: "nightlight",
            category: Translation.tr("System"),
            description: Translation.tr("Warming the display after dark"),
            keywords: "night light color temperature blue anti flashbang gamma ночной свет температура фильтр гамма",
            component: "modules/settings/pages/NightLight.qml"
        },
        {
            id: "input",
            name: Translation.tr("Input & scrolling"),
            icon: "swipe",
            category: Translation.tr("System"),
            description: Translation.tr("How the shell reads your wheel and your touchpad"),
            keywords: "scroll scrolling mouse touchpad wheel dead pixel workaround мышь тачпад прокрутка скролл колесо скорость",
            component: "modules/settings/pages/Input.qml"
        },
        {
            id: "apps",
            name: Translation.tr("Default apps"),
            icon: "apps",
            category: Translation.tr("System"),
            description: Translation.tr("Which program opens when a panel offers to open one"),
            keywords: "apps default terminal task manager network bluetooth password users volume mixer приложения по умолчанию терминал диспетчер задач микшер",
            component: "modules/settings/pages/Apps.qml"
        },

        {
            id: "ai",
            name: Translation.tr("AI"),
            icon: "neurology",
            category: Translation.tr("Services"),
            description: Translation.tr("Defaults for the assistant in the left sidebar"),
            keywords: "ai assistant gemini openai claude model system prompt mcp tools ии чат ассистент промпт модель инструменты",
            component: "modules/settings/pages/Ai.qml"
        },
        {
            id: "search",
            name: Translation.tr("Search"),
            icon: "search",
            category: Translation.tr("Services"),
            description: Translation.tr("Launcher prefixes, web search and what gets searched"),
            keywords: "search launcher prefix web engine math clipboard emoji поиск буфер обмена эмодзи префиксы",
            component: "modules/settings/pages/Search.qml"
        },
        {
            id: "weatherservice",
            name: Translation.tr("Weather service"),
            icon: "cloud",
            category: Translation.tr("Services"),
            description: Translation.tr("Where weather comes from and how often it refreshes"),
            keywords: "weather location city units metric imperial interval погода город местоположение единицы измерения",
            component: "modules/settings/pages/WeatherService.qml"
        },
        {
            id: "network",
            name: Translation.tr("Network"),
            icon: "cell_tower",
            category: Translation.tr("Services"),
            description: Translation.tr("User agent for HTTP requests from shell services"),
            keywords: "network http user agent requests сеть запросы заголовок браузер агент",
            component: "modules/settings/pages/Network.qml"
        },
        {
            id: "resources",
            name: Translation.tr("Resources"),
            icon: "memory",
            category: Translation.tr("Services"),
            description: Translation.tr("How often CPU, memory and GPU are polled"),
            keywords: "resources cpu memory gpu vram polling interval ресурсы нагрузка видеокарта память процессор графики история интервал",
            component: "modules/settings/pages/Resources.qml"
        },
        {
            id: "files",
            name: Translation.tr("Save paths"),
            icon: "folder",
            category: Translation.tr("Services"),
            description: Translation.tr("Where screenshots and recordings are written"),
            keywords: "path folder screenshot recording save directory папка путь сохранение скриншот запись экрана",
            component: "modules/settings/pages/Files.qml"
        },
        {
            id: "musicrecognition",
            name: Translation.tr("Music recognition"),
            icon: "music_cast",
            category: Translation.tr("Services"),
            description: Translation.tr("Identifying whatever is currently playing"),
            keywords: "music recognition shazam identify song listen музыка песня распознавание",
            component: "modules/settings/pages/MusicRecognition.qml"
        },

        {
            id: "updates",
            name: Translation.tr("Updates"),
            icon: "deployed_code_update",
            category: Translation.tr("Services"),
            description: Translation.tr("Checking for pending packages"),
            keywords: "updates packages pacman check interval threshold обновления пакеты проверка",
            component: "modules/settings/pages/Updates.qml"
        },

        {
            id: "diagnostics",
            name: Translation.tr("Diagnostics"),
            icon: "monitor_heart",
            category: Translation.tr("About"),
            description: Translation.tr("Session health, automatic profiles and recovery"),
            keywords: "crash GPU Hyprland Qt Polkit battery games monitors shortcuts recovery диагностика вылеты батарея экраны сбой восстановление перезапуск профили мониторы",
            component: "modules/settings/pages/Diagnostics.qml"
        },
        {
            id: "advanced",
            name: Translation.tr("Advanced"),
            icon: "construction",
            category: Translation.tr("About"),
            description: Translation.tr("Titlebars, conflicting programs, and timing workarounds"),
            keywords: "advanced titlebar window conflict kill daemon tray media duplicate race condition hack дополнительно заголовок окна конфликты трей",
            component: "modules/settings/pages/Advanced.qml"
        },
        {
            id: "about",
            name: Translation.tr("About"),
            icon: "info",
            category: Translation.tr("About"),
            description: Translation.tr("This system, and the dotfiles behind it"),
            keywords: "about version distro kernel dotfiles update git о системе версия ядро дистрибутив доты",
            component: "modules/settings/pages/About.qml"
        }
    ]

    readonly property string initialPageId: {
        const requested = Quickshell.env("FLASH_IMPULSE_SETTINGS_PAGE")
        return requested && pages.some(p => p.id === requested) ? requested : "home"
    }
    property string currentPageId: initialPageId
    readonly property var currentPage: pages.find(p => p.id === currentPageId) ?? pages[0]
    property var history: [{ id: initialPageId, offset: 0 }]
    property int cursor: 0
    readonly property bool compact: width < 976
    property bool drawer: false
    readonly property int rail: 256
    readonly property int gutter: Impulse.pageMargin(pane.width)

    // Keep only the reading position for each visit. A page can be visited
    // twice, with different offsets, without keeping its services alive.
    function rememberPosition() {
        const view = pageLoader.item
        if (view && pageLoader.restored)
            history[cursor].offset = Math.max(0, view.contentY - view.originY)
    }
    function closeDrawer() {
        drawer = false
        pane.forceActiveFocus()
    }
    function goToPage(id) {
        if (!pages.some(p => p.id === id)) return
        if (id !== currentPageId) {
            rememberPosition()
            history = history.slice(0, cursor + 1).concat({ id, offset: 0 }).slice(-80)
            cursor = history.length - 1
            currentPageId = id
        }
        closeDrawer()
    }
    function stepPage(delta) {
        const list = nav.results
        if (!list.length) return
        const index = list.findIndex(p => p.id === currentPageId)
        goToPage(list[index < 0 ? (delta > 0 ? 0 : list.length - 1) : (index + delta + list.length) % list.length].id)
    }
    function jump(delta) {
        if (cursor + delta < 0 || cursor + delta >= history.length) return
        rememberPosition()
        cursor += delta
        nav.clearFilter()
        currentPageId = history[cursor].id
        closeDrawer()
    }
    function searchSettings() {
        if (compact) drawer = true
        Qt.callLater(() => nav.focusSearch())
    }

    visible: true
    title: "Flash-Impulse Settings"
    minimumWidth: 700
    minimumHeight: 500
    width: 1160
    height: 806
    color: Impulse.base
    onClosing: Qt.quit()
    onCompactChanged: drawer = false
    Component.onCompleted: MaterialThemeLoader.reapplyTheme()

    Shortcut { sequences: ["Ctrl+F", "Ctrl+K"]; onActivated: root.searchSettings() }
    Shortcut { sequences: ["Ctrl+Tab", "Ctrl+PgDown"]; onActivated: root.stepPage(1) }
    Shortcut { sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]; onActivated: root.stepPage(-1) }
    Shortcut { sequence: "Alt+Left"; onActivated: root.jump(-1) }
    Shortcut { sequence: "Alt+Right"; onActivated: root.jump(1) }
    Shortcut { sequence: "Escape"; enabled: root.drawer && !nav.searchFocused; onActivated: root.closeDrawer() }

    component Tool: ImpulseButton {
        id: tool
        required property string symbol
        required property string hint
        Accessible.name: hint
        implicitWidth: Impulse.compactHeight
        implicitHeight: Impulse.compactHeight
        MaterialSymbol {
            anchors.centerIn: parent
            text: tool.symbol
            iconSize: 19
            color: tool.hovered ? Impulse.ink : Impulse.muted
        }
        StyledToolTip { text: tool.hint }
    }

    FocusScope {
        id: pane
        anchors.fill: parent
        anchors.leftMargin: root.compact ? 0 : root.rail
        focus: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.gutter - Impulse.iconGap
                Layout.rightMargin: root.gutter - Impulse.iconGap
                // Keep compact navigation reachable without a titlebar.
                visible: Config.options.windows.showTitlebar || root.compact
                Layout.preferredHeight: Config.options.windows.showTitlebar ? 60 : 44
                spacing: Impulse.tightGap
                Tool {
                    symbol: "menu"
                    hint: Translation.tr("Settings")
                    visible: root.compact
                    onClicked: root.drawer = true
                }
                Tool { symbol: "arrow_back"; hint: Translation.tr("Back") + "  ·  Alt ←"; enabled: root.cursor > 0; onClicked: root.jump(-1) }
                Tool { symbol: "arrow_forward"; hint: Translation.tr("Forward") + "  ·  Alt →"; enabled: root.cursor + 1 < root.history.length; onClicked: root.jump(1) }
                Item { visible: Config.options.windows.centerTitle; Layout.fillWidth: true }
                ImpulseText {
                    Layout.leftMargin: 10
                    text: root.currentPage.category && root.currentPage.category !== root.currentPage.name
                        ? root.currentPage.category : Translation.tr("Settings")
                    font.pixelSize: 13
                    color: Impulse.muted
                }
                MaterialSymbol { text: "chevron_right"; iconSize: 16; color: Impulse.muted }
                ImpulseText { text: root.currentPage.name; weight: 620; font.pixelSize: 13 }
                Item { Layout.fillWidth: true }
                Tool { visible: root.compact; symbol: "search"; hint: Translation.tr("Search settings") + "  ·  Ctrl F"; onClicked: root.searchSettings() }
                Tool {
                    visible: Config.options.windows.showTitlebar
                    symbol: "close"
                    hint: Translation.tr("Close")
                    onClicked: root.close()
                }
            }
            Rectangle { visible: Config.options.windows.showTitlebar || root.compact; Layout.fillWidth: true; implicitHeight: 1; color: Impulse.line }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.gutter
                Layout.rightMargin: root.gutter
                Layout.topMargin: Impulse.pageInset
                spacing: Impulse.tightGap
                ImpulseText {
                    Layout.fillWidth: true
                    text: root.currentPageId === "home" ? Translation.tr("Your desktop") : root.currentPage.name
                    weight: 695
                    font.pixelSize: 29
                    font.letterSpacing: -0.7
                }
                ImpulseText {
                    Layout.fillWidth: true
                    visible: root.currentPageId !== "home"
                    text: root.currentPage.description
                    wrapMode: Text.Wrap
                    color: Impulse.muted
                }
            }
            Loader {
                id: pageLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: Config.ready
                source: root.currentPage.component
                property bool restored: false
                function restorePosition() {
                    // One deferred callback for the most recently loaded
                    // page. Let its layout settle before clamping the offset.
                    if (!item || status !== Loader.Ready) return
                    const saved = root.history[root.cursor].offset
                    if (saved > 0) {
                        item.contentY = item.originY + Math.min(saved, Math.max(0, item.contentHeight - item.height))
                    }
                    restored = true
                }
                onLoaded: {
                    if (item.navigate) item.navigate.connect(root.goToPage)
                    restored = false
                    Qt.callLater(restorePosition)
                    // Repeated keyboard navigation must not flash each
                    // intermediate page or rewind an unfinished transition.
                    if (Impulse.motion && !arrive.running) arrive.start()
                }
                transform: Translate { id: offset }
                ParallelAnimation {
                    id: arrive
                    ImpulseMove { target: offset; property: "y"; from: 7; to: 0; time: 235 }
                    ImpulseMove { target: pageLoader; property: "opacity"; from: 0.56; to: 1; time: 180 }
                }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: "#86000000"
        opacity: root.compact && root.drawer ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { ImpulseMove { time: 160 } }
        MouseArea { anchors.fill: parent; onClicked: root.closeDrawer() }
    }
    SettingsNavigation {
        id: nav
        width: root.rail
        height: parent.height
        property real reveal: root.drawer ? 1 : 0
        x: root.compact ? -width * (1 - reveal) : 0
        enabled: !root.compact || root.drawer
        Behavior on reveal { enabled: root.compact && Impulse.motion; ImpulseMove { time: 255 } }
        pages: root.pages
        currentId: root.currentPageId
        onNavigate: destination => root.goToPage(destination)
        onDismiss: root.closeDrawer()
    }
}
