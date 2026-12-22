# 更新 Flash-Impulse 翻译

[工具说明](../README.md) · [English](translation-tools-guide.md)

## 查看当前状态

从仓库根目录运行以下命令。需要 Bash、Python 3 和 jq。请先保存现有修改。显式指定 `-s` 可以把扫描范围限制在 Flash-Impulse 配置目录内。

```bash
shell=dots/.config/quickshell/flash-impulse
locales="$shell/translations"
tools="$locales/tools"
git status --short -- "$locales"
"$tools/manage-translations.sh" -s "$shell" status
"$tools/manage-translations.sh" -s "$shell" extract
```

`status` 显示提取到的文本数和各语言文件的条目数。数量相同并不能保证翻译完整。`extract` 显示临时提取结果。扫描器会在 QML 和 JavaScript 中查找使用字符串字面量的 `Translation.tr(...)` 调用。请人工检查动态键、多行文本、注释以及所有待删除项。

## 更新单个语言文件

```bash
"$tools/manage-translations.sh" -s "$shell" update -l zh_CN
python3 -m json.tool "$locales/zh_CN.json" >/dev/null
git diff -- "$locales/zh_CN.json"
```

更新其他语言时请同时修改语言参数和文件名。省略 `-l` 会处理多个语言文件。保留 `%1` 等占位符、转义字符、链接、格式标记和快捷键。检查上下文、复数形式、窄窗口与大字体下的显示效果。在独立测试环境中切换界面语言，再部署到实际配置。

## 维护与恢复

- `clean` 查找未使用的键。仅确认已经核对过的删除项。`update` 和 `clean` 可能写入 `.json.bak` 备份，运行前仍建议单独保存原文件。
- `sync` 默认以 `en_US` 为基准，补齐缺失的值，并可在确认后删除多余的键。补入的英文文本仍需翻译。包装脚本中的 `-l` 只对 `update` 生效。
- `-y` 跳过确认。请仅在可丢弃的副本中使用，并避免提交自动生成的备份。
- 直接运行 Python 工具时请显式传入路径。下面的命令只提取文本和查看帮助。

```bash
python3 "$tools/translation-manager.py" --source-dir "$shell" \
  --translations-dir "$locales" --extract-only --show-temp
python3 "$tools/translation-cleaner.py" --help
```

如果需要恢复，先比较修改后的 JSON 和备份，只恢复需要的键。提交前检查 `git diff`。仓库中的修改部署到当前配置后才会生效。
