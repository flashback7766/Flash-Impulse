# Updating a translation

[Tools](../README.md) · [中文](translation-tools-guide-zh_CN.md)

## Inspect the checkout

Start at the repository root. Use a clean branch and save outstanding changes before running a command that writes locale files. Pass `-s` explicitly to limit extraction to the Flash-Impulse profile.

```bash
shell=dots/.config/quickshell/flash-impulse
locales="$shell/translations"
tools="$locales/tools"
git status --short -- "$locales"
"$tools/manage-translations.sh" -s "$shell" status
"$tools/manage-translations.sh" -s "$shell" extract
```

`status` counts extracted strings and entries per file. Counts alone cannot measure coverage. `extract` shows the temporary result. The scanner looks for literal `Translation.tr(...)` calls in QML and JavaScript. Check dynamic keys, multi-line text, comments and any proposed deletion manually.

## Update one locale

```bash
"$tools/manage-translations.sh" -s "$shell" update -l ru_RU
python3 -m json.tool "$locales/ru_RU.json" >/dev/null
git diff -- "$locales/ru_RU.json"
```

Change the language argument and file name together. Omitting `-l` processes multiple languages. Preserve positional placeholders like `%1`, escape sequences, links, markup and keyboard shortcuts. Check plural forms and the actual label in the UI. Review long strings at narrow widths and large font sizes. Verify a language change in an isolated profile before deployment.

## Maintenance

- `clean` checks for unused keys. Confirm only reviewed deletions. `update` and `clean` can write a `.json.bak` file. Save an independent copy before running them.
- `sync` uses `en_US` by default. It fills missing values from the reference and can remove extra keys after confirmation. Copied English text still needs translation. The wrapper's `-l` filter applies to `update`.
- `-y` skips prompts. Only use it after reviewing changes in a disposable copy. Avoid committing generated backups.
- Use explicit paths with the Python commands. For example, the equivalent read-only extraction is below.

```bash
python3 "$tools/translation-manager.py" --source-dir "$shell" \
  --translations-dir "$locales" --extract-only --show-temp
python3 "$tools/translation-cleaner.py" --help
```

For recovery, compare the changed JSON with your saved copy and restore only the intended keys. Check `git diff` before committing. A translation added to the checkout becomes visible after deploying the updated locale to the active profile.
