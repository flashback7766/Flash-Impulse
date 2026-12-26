<div align="center">
  <img src="brand/logo.svg" width="76" alt="">

# Flash-Impulse

**Рабочий стол для Hyprland на Quickshell**

[Установка](#установка) · [Суперобои](#суперобои) · [Луна](#moon) · [Руководство](docs/ru/README.md) · [Клавиши](docs/ru/shortcuts.md) · [Восстановление](docs/ru/desktop-recovery.md) · [English](README.md)

[![CI](https://github.com/flashback7766/Flash-Impulse/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/flashback7766/Flash-Impulse/actions/workflows/ci.yml)
[![Лицензия](https://img.shields.io/badge/license-GPL--3.0-383b40)](LICENSE)

</div>

<picture>
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/desktop-light.jpg">
  <img src="docs/screenshots/desktop-dark.jpg" width="100%" alt="Рабочий стол Orbit с часами, графиками нагрузки CPU, RAM и GPU и индикатором батареи">
</picture>

Нажми правой кнопкой на обои и расставь виджеты. Можно поставить терминал рядом с часами, перенести раскладку на все мониторы или настроить каждый экран отдельно. Клик по виджету часов сразу блокирует сеанс и включает AOD. Встроенные обои **Orbit** меняются вместе с состоянием сеанса. С [суперобоями Xiaomi](#суперобои) можно спуститься в марсианский каньон или встретить закат на Снежной горе.

## Установка

Основные системы — Arch Linux и CachyOS. Если настраиваешь свою текущую учётную запись или используешь другой дистрибутив, сначала прочитай [руководство по установке](docs/ru/installation.md).

> [!IMPORTANT]
> Установка может заменить целые каталоги, включая `~/.config/quickshell`. Заранее сохрани свои файлы. Установщик копирует [только часть конфигов](docs/ru/installation.md#резервная-копия), а ещё может менять пакеты, группы и службы.

```bash
git clone --recurse-submodules https://github.com/flashback7766/Flash-Impulse.git ~/Flash-Impulse
cd ~/Flash-Impulse
./install.sh install --dry-run
```

Изучи план, затем запусти **`./install.sh`** от обычного пользователя. Компоненты выбираются **пробелом**. После установки выйди из сеанса и выбери **Hyprland** на экране входа. Конфиги рассчитаны на обычный сеанс без UWSM.

Уже пользуешься Flash-Impulse? Вот как [обновиться](docs/ru/installation.md#обновление), [откатить изменения](docs/ru/installation.md#откат) или [вернуть пропавшую оболочку](docs/ru/desktop-recovery.md).

## Первые пять минут

| Действие | Что откроется |
| --- | --- |
| Короткое нажатие **Super** | Сетка приложений. Начни печатать для поиска или перетащи значок на другой для создания папки. **Ctrl+Пробел** внутри сетки открывает палитру команд. |
| **Super+I** | [Настройки с поиском](docs/ru/settings.md). Бар и правую панель можно менять независимо. |
| **Super+N** | Быстрые переключатели, уведомления, Wi-Fi, Bluetooth и микшер. |
| **Super+Enter** · **Super+Ё** | Обычный и выпадающий терминалы. В английской раскладке для второго используется клавиша Grave. |
| **Super+Tab** · **Super+V** | Обзор рабочих столов и история буфера обмена. |
| **Super+L** · **Super+Alt+L** | Обычная блокировка и блокировка с немедленным переходом в AOD. |
| **Super+/** | Шпаргалка по клавишам. По умолчанию **Alt+Shift** переключает английскую и русскую раскладки. |

| [Меню приложений](docs/ru/desktop.md#меню-приложений) | [Настройки рабочего стола](docs/ru/settings.md) |
| --- | --- |
| ![Сетка приложений на фоне Orbit](docs/screenshots/app-drawer.jpg) | ![Выбор темы, расположения бара и игрового режима](docs/screenshots/settings-dark.png) |

## Суперобои

Начни день на орбите Земли, пролетай над кольцами Сатурна или наблюдай за светом на Снежной горе. **Земля, Марс, Сатурн, Снежная гора, Геометрия и Луна** работают в Quickshell. Одна камера ведёт тебя от AOD через экран блокировки к рабочему столу.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/super-wallpapers.jpg">
  <img src="docs/screenshots/super-wallpapers.webp" width="100%" alt="Переходы в Quickshell для Земли, Марса, Сатурна, Снежной горы и Геометрии">
</picture>

Импортируй свой APK или ZIP с портом в **Super+I → Оформление → Обои**. Для объёмных сцен нужен **Qt Quick 3D**. Если обои уже установлены, повтори импорт тех же файлов, чтобы получить исходные траектории, рельеф и шесть ракурсов Сатурна. Orbit доступна сразу.

[Посмотреть галерею](docs/ru/super-wallpapers.md#импорт) · [Проверенные сборки Xiaomi и Ouxyl](docs/ru/super-wallpapers.md#проверенные-пакеты) · [Как устроен порт](docs/ru/super-wallpapers.md#как-устроен-порт)

## Moon

Мы перенесли **суперобои Xiaomi «Луна»** в Quickshell. При пробуждении ты увидишь Луну в одном из 15 ракурсов. Разблокируй экран, и камера отлетит, развернётся и спустится к одному из пяти мест посадки. Тот же рельеф останется за значками в меню приложений.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/screenshots/moon-lock.jpg">
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/moon-flight-light.webp">
  <img src="docs/screenshots/moon-flight-dark.webp" width="100%" alt="Запись Quickshell. Пролёт от блокировки к лунной поверхности, переход в AOD и пробуждение">
</picture>

У всех мониторов общая камера. Каждый экран подстраивает кадр под свои пропорции. Для импорта графики нужен свой APK Moon. Встроенные обои Orbit работают сразу после установки.

[Подключить Луну](docs/ru/moon.md#setup) · [Посмотреть кадры](docs/ru/moon.md) · [Как устроен порт](docs/ru/moon.md#как-устроен-порт)

## Блокировка и AOD

| [Экран блокировки](docs/ru/lock-screen.md) | [Режим AOD](docs/ru/lock-screen.md#aod) |
| --- | --- |
| ![Orbit и одно поле пароля](docs/screenshots/lock-screen.jpg) | ![Часы над затмением в Orbit](docs/screenshots/always-on.jpg) |

Блокируются сразу все мониторы. Единственное поле пароля следует за курсором или касанием. По умолчанию AOD включается через **10 секунд** и ограничивает яркость поддерживаемых экранов до **40%**. Кнопка питания сохраняет системное действие.

## Настрой под себя

- Добавь на рабочий стол **[виджеты](docs/ru/widgets.md)**, например интерактивный терминал, Fastfetch, заметки или плеер. У каждого свои размеры, шрифты, прозрачность и размытие.
- Настрой **[десятиполосный эквалайзер](docs/ru/system.md#звук)**, проверь [скорость сети и загрузку GPU](docs/ru/system.md#ресурсы) или приостанови [автоматический игровой режим](docs/ru/system.md#игры-и-питание).
- Открой **[ИИ-панель](docs/ru/assistant.md)** через **Super+A**, затем нажми **Ctrl+M → Провайдеры**. По желанию подключи локальную модель или внешний сервис. Перед включением инструментов проверь [режим разрешений](docs/ru/assistant.md#разрешения).
- Управляй панелями, блокировкой и раскладками виджетов **[из скриптов через IPC](docs/ru/ipc.md)**.

[Все инструкции](docs/ru/README.md) · [Участие в разработке](.github/CONTRIBUTING.md) · [Состояние проекта](ROADMAP.md) · [Сообщить об ошибке](https://github.com/flashback7766/Flash-Impulse/issues)

## Авторы и лицензия

Проект ведёт [flashback7766](https://github.com/flashback7766). В основе — [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) и [better-ii-ai](https://github.com/flashback7766/Flash-Impulse/commit/2d6096ba7d0d360457b316cac4eb0321a83d43dd). Спасибо авторам и участникам обоих проектов.

[GPL-3.0](LICENSE) · [Сторонние компоненты](licenses/README.md) · [Оформление](brand/README.md)
