#!/usr/bin/env bash
set +x
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
target=mac
secrets_file=${SECRETS_FILE:-"$repo/secrets.env"}
output_dir=${TARGET_DIR:-}
while (( $# )); do
    case "$1" in
        --target|--secrets-file|--output-dir)
            (( $# >= 2 )) || { printf '参数缺少值。\n' >&2; exit 2; }
            case "$1" in
                --target) target=$2 ;;
                --secrets-file) secrets_file=$2 ;;
                --output-dir) output_dir=$2 ;;
            esac
            shift 2 ;;
        -h|--help)
            printf '用法  %s [--target mac|ios|android] [--secrets-file FILE] [--output-dir DIR]\n' "${0##*/}"
            exit ;;
        *) printf '未知参数。请使用 --help。\n' >&2; exit 2 ;;
    esac
done
case "$target" in
    mac|ios|android) ;;
    *) printf '目标平台须为 mac、ios 或 android。\n' >&2; exit 2 ;;
esac
output_dir=${output_dir:-"$repo/output/$target"}
command -v python3 >/dev/null || { printf '请先安装 Python 3。\n' >&2; exit 1; }

python3 - "$repo/templates" "$target" "$secrets_file" "$output_dir" <<'PY'
import json
import os
from pathlib import Path
import re
import secrets
import sys
import tempfile
from urllib.parse import urlsplit


def read_values(path):
    values = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, sep, value = line.partition("=")
        key, value = key.strip(), value.strip()
        if not sep or not re.fullmatch(r"[A-Z][A-Z0-9_]*", key) or key in values:
            raise ValueError("secrets.env 每行须为唯一的 KEY=VALUE。")
        if value[:1] in ('"', "'") and value.endswith(value[0]) and len(value) >= 2:
            value = value[1:-1]
        if any(ord(char) < 32 or ord(char) == 127 for char in value):
            raise ValueError("secrets.env 的值含控制字符。")
        values[key] = value
    return values


def check_url(value, key):
    try:
        parsed = urlsplit(value)
        if parsed.scheme in ("https", "http") and parsed.hostname and not any(
            char.isspace() for char in value
        ):
            return
    except ValueError:
        pass
    raise ValueError(f"请在 secrets.env 填写有效的 {key}（HTTP 或 HTTPS）。")


def render():
    templates, target, source, output = sys.argv[1:]
    source = Path(source)
    if not source.is_file():
        raise ValueError("找不到 secrets.env，请先从示例复制并填写。")
    values = read_values(source)
    primary = values.get("PRIMARY_SUB_URL", values.get("XMYUN_SUB_URL", ""))
    secondary = values.get("SECONDARY_SUB_URL", values.get("AIRPORT_EXT_SUB_URL", ""))
    check_url(primary, "PRIMARY_SUB_URL")
    if secondary:
        check_url(secondary, "SECONDARY_SUB_URL")
    mode = "dual" if secondary else "single"
    template = {"mac": f"mac-{mode}", "ios": "ios-clashlite", "android": "android-clashmeta"}[target]
    content = (Path(templates) / f"{template}.template.yaml").read_text(encoding="utf-8")
    if target != "mac":
        content = re.sub(r"(?m)^([ \t]*)# mihomo-kit:single (.*\n)", r"\1\2" if not secondary else "", content)
        if secondary:
            content = content.replace(" # mihomo-kit:dual", "")
            content = re.sub(r"(?m)^# mihomo-kit:dual-(?:begin|end)\n", "", content)
        else:
            content = re.sub(r"(?m)^.* # mihomo-kit:dual\n", "", content)
            content = re.sub(r"(?ms)^# mihomo-kit:dual-begin\n.*?^# mihomo-kit:dual-end\n", "", content)
    replacements = {
        "PRIMARY_SUB_URL": primary,
        "SECONDARY_SUB_URL": secondary,
        "CONTROLLER_SECRET": values.get("CONTROLLER_SECRET") or secrets.token_hex(24),
    }
    content = re.sub(r'"__(PRIMARY_SUB_URL|SECONDARY_SUB_URL|CONTROLLER_SECRET)__"',
                     lambda match: json.dumps(replacements[match[1]], ensure_ascii=False), content)

    output = Path(output)
    os.umask(0o077)
    output.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=".config-", dir=output)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as stream:
            stream.write(content)
        os.replace(temporary, output / "config.yaml")
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    print(f"已生成 {target}-{mode} 的 config.yaml（0600）。")


try:
    render()
except ValueError as error:
    if type(error) is ValueError:
        sys.exit(str(error))
    sys.exit("渲染失败，请检查文件编码。")
except (OSError, KeyError):
    sys.exit("渲染失败，请检查模板、输入文件和输出目录权限。")
PY
