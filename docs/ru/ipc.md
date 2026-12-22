# Справочник IPC Quickshell

[Руководство](README.md) · [English](../ipc.md) · [Диагностика](desktop-recovery.md)

Запускай команды от своего пользователя в текущем сеансе Hyprland. Формат — **`qs -c flash-impulse ipc call TARGET METHOD [ARGS…]`**. Регистр важен. В строке таблицы перечислены альтернативные методы. Аргументы заглавными буквами замени своими значениями.

Эти команды только читают состояние. `ipc show` выводит доступные обработчики запущенной оболочки. Часть появляется после загрузки соответствующей службы.

```bash
qs -c flash-impulse ipc show
qs -c flash-impulse ipc call desktop status
qs -c flash-impulse ipc call lock mode
qs -c flash-impulse ipc call desktopWidgets layout
```

## Прочитать состояние

| Группа | Методы | Назначение |
| --- | --- | --- |
| `desktop` | `status` · `polkit` | Текущий профиль эффектов и статус Polkit. `polkit` возвращает `ready` или `fallback`. |
| `lock` | `status` · `mode` | `status` показывает факт блокировки. `mode` различает `unlocked`, `lockscreen` и `aod`. |
| `desktopWidgets` | `status` · `layout` | Экран редактора или `closed`. Раскладка — `independent` или `shared`. |
| `display` | `primary` | Основной монитор из конфигурации. Значение может быть пустым. |
| `gamemode` | `status` | Фактическое состояние, `on` или `off`. |
| `search` | `status` | `closed`, `drawer` или `overview`. |
| `autoTheme` | `status` | Может содержать координаты. Скрой их перед публикацией. |

## Панели и рабочий стол

| Группа | Методы | Назначение |
| --- | --- | --- |
| `bar`, `sidebarRight`, `mediaControls`, `cheatsheet`, `session` | `open` · `close` · `toggle` | Показать, скрыть или переключить один элемент. `session open` открывает меню сеанса. |
| `sidebarLeft` | `open` · `close` · `toggle` · `providers` | Левая панель или управление провайдерами ИИ. |
| `search` | `open` · `close` · `toggle` · `workspacesToggle` · `clipboardToggle` · `toggleReleaseInterrupt` | Меню приложений, обзор и буфер. Последний метод отменяет ожидающую реакцию на отпускание Super. |
| `overlay` | `toggle` | Оверлей с виджетами. |
| `desktopWidgets` | `edit` · `cancel` · `sync OUTPUT` · `separate` | Редактирование на активном экране, отмена черновика, общая раскладка или возврат к раздельным. |
| `wallpaperSelector` | `toggle` · `random` | Показать или скрыть выбор обоев либо применить случайные обои. |
| `wallpapers` | `apply PATH` | Передай абсолютный путь одним аргументом в кавычках. |
| `theme` | `toggleLightDark` · `switchTo MODE X Y` | Режимы `light`, `dark`, `auto`. Передай обе координаты начала анимации, например `dark -1 -1`. |
| `autoTheme` | `toggle` | Автоматическая смена темы. |
| `gamemode` | `on` · `off` · `toggle` | При автоопределении `off` приостанавливает эффекты на время текущей игры. |

## Мультимедиа и захват

| Группа | Методы | Назначение |
| --- | --- | --- |
| `brightness` | `increment` · `decrement` | Изменить яркость экрана. |
| `mpris` | `playPause` · `previous` · `next` · `pauseAll` | Управлять воспроизведением. |
| `osdVolume` | `trigger` · `toggle` · `hide` | Индикатор громкости. |
| `cliphistService` | `update` | Обновить историю буфера обмена. |
| `region` | `screenshot` · `ocr` · `record` · `recordWithSound` · `search` · `recordingFinished` | Инструменты выделения. `search` может загрузить снимок в сеть. `recordingFinished` — внутреннее уведомление. |
| `screenTranslator` | `translate` | [Облачный перевод](system.md#перевод-экрана). Содержимое экрана отправляется в сеть. |

## Блокировка, восстановление и мониторы

| Группа | Методы | Назначение |
| --- | --- | --- |
| `lock` | `activate` · `aod` · `wake` · `focus` · `prepare` | Блокировка, переход в AOD, пробуждение или возврат фокуса. `prepare` используется при плавном затемнении. Для прямой блокировки служит `activate`. Команды разблокировки нет. |
| `desktop` | `recover SECTION` · `restart` | [Перезагрузить компонент](desktop-recovery.md) или запросить перезапуск оболочки. Временный отказ обозначается `busy`. |
| `display` | `profile ACTION` · `apply SPEC` · `keep` · `revert` | Сохранённые профили и предпросмотр. Подробности ниже. |

## Ассистент

| Группа | Методы | Назначение |
| --- | --- | --- |
| `ai` | `list` · `current` · `open ID` · `newChat` · `chats` · `settings` | Список и текущий чат могут содержать личные заголовки или фрагменты текста. `open` принимает ID чата. Во время генерации переключение бывает недоступно. |
| `ai` | `send MESSAGE` · `mode NAME` · `export_` | Отправить текст, добавить в очередь, выполнить слеш-команду, сменить права или экспортировать чат. При отправке может добавиться подготовленное вложение. |

Если `ai` отсутствует, открой [панель ИИ](assistant.md). `ai send` может обратиться к провайдеру и запустить инструменты с текущими разрешениями. Сообщения с `/` в начале обрабатываются как команды. Не передавай секреты в аргументах.

## Примеры действий

Выполняй строки по одной. Они **меняют** интерфейс.

```bash
qs -c flash-impulse ipc call sidebarRight toggle
qs -c flash-impulse ipc call desktop recover bar
qs -c flash-impulse ipc call sidebarLeft providers
```

- **Восстановление** принимает `bar`, `sidebars`, `overview`, `wallpaper` и `notifications`. При блокировке, запросе Polkit или подтверждении мониторов возвращается `busy`. Для перезапуска нужен [управляющий скрипт](../../dots/.config/hypr/hyprland/scripts/flash-shell.py).
- **Синхронизация виджетов** применяется сразу при закрытом редакторе. Возьми имя экрана из `hyprctl monitors`, например `desktopWidgets sync eDP-1`. Возможные ответы — `shared`, `busy` и `unavailable`. `desktopWidgets separate` возвращает раздельные раскладки. [Подробнее](widgets.md#несколько-мониторов).
- **Профили экранов** принимают `save`, `forget` и `auto` для подключённых мониторов. `display apply` принимает JSON в кодировке base64. Это массив мониторов или объект с полями `monitors` и `primary`. Массив сохраняет текущий выбор основного монитора. Точная схема есть в [DisplayManager.qml](../../dots/.config/quickshell/flash-impulse/services/DisplayManager.qml). Вручную проще работать через настройки. `keep` подтверждает предпросмотр, `revert` отменяет.
- **В скриптах** проверяй код завершения и текст ответа. `ok` может означать принятую заявку. Прочитай новое состояние перед следующим действием.
