#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SECRETS_FILE="${SECRETS_FILE:-$REPO_DIR/secrets.env}"
TARGET_DIR="${TARGET_DIR:-$HOME/.config/mihomo}"

if [[ ! -f "$SECRETS_FILE" ]]; then
  echo "缺少 $SECRETS_FILE，请先执行: cp secrets.env.example secrets.env 并填入订阅链接" >&2
  exit 1
fi

set -a
source "$SECRETS_FILE"
set +a

if [[ -z "${XMYUN_SUB_URL:-}" || -z "${AIRPORT_EXT_SUB_URL:-}" ]]; then
  echo "请在 $SECRETS_FILE 中填写 XMYUN_SUB_URL 和 AIRPORT_EXT_SUB_URL" >&2
  exit 1
fi

if [[ -z "${CONTROLLER_SECRET:-}" ]]; then
  CONTROLLER_SECRET="$(/usr/bin/openssl rand -hex 16)"
  echo "已自动生成 32 位随机 CONTROLLER_SECRET（未打印到终端）"
fi

mkdir -p "$TARGET_DIR" "$TARGET_DIR/proxies"
chmod 700 "$TARGET_DIR/proxies"

python3 -c 'import os, sys, pathlib; p = pathlib.Path(sys.argv[1]).read_text("utf-8"); r = p.replace("__XMYUN_SUB_URL__", os.environ["XMYUN_SUB_URL"]).replace("__AIRPORT_EXT_SUB_URL__", os.environ["AIRPORT_EXT_SUB_URL"]).replace("__CONTROLLER_SECRET__", os.environ["CONTROLLER_SECRET"]); o = pathlib.Path(sys.argv[2]); o.write_text(r, "utf-8"); os.chmod(o, 0o600)' "$REPO_DIR/config.template.yaml" "$TARGET_DIR/config.yaml"
echo "已生成 $TARGET_DIR/config.yaml (0600)"
