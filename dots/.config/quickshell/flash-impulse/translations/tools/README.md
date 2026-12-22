# Flash-Impulse translations

[English workflow](guide/translation-tools-guide.md) · [中文指南](guide/translation-tools-guide-zh_CN.md) · [Translation service](../../services/Translation.qml)

Locale files live one level above this directory, for example [en_US.json](../en_US.json) and [ru_RU.json](../ru_RU.json). Use a checkout with Python 3, Bash and jq. From its root, run these read-only checks.

```bash
shell=dots/.config/quickshell/flash-impulse
tools="$shell/translations/tools"
"$tools/manage-translations.sh" --help
"$tools/manage-translations.sh" -s "$shell" status
```

For a single language, use `"$tools/manage-translations.sh" -s "$shell" update -l ru_RU`. Read the proposed additions and removals before accepting. Avoid automatic cleanup on a working tree with unsaved translations.

| Tool | Purpose |
| --- | --- |
| [manage-translations.sh](manage-translations.sh) | Wrapper for `status`, `extract`, `update`, `clean` and `sync` |
| [translation-manager.py](translation-manager.py) | Finds `Translation.tr` strings in QML and JavaScript and compares them with a locale |
| [translation-cleaner.py](translation-cleaner.py) | Checks unused keys or aligns locales with a reference language |

The application reads your interface language under **Settings → System → Language**. The Documentation button opens the [Russian handbook](https://github.com/flashback7766/Flash-Impulse/blob/main/docs/ru/README.md) in Russian and the [English handbook](https://github.com/flashback7766/Flash-Impulse/blob/main/docs/README.md) otherwise.
