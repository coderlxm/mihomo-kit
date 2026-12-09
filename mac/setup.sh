#!/usr/bin/env bash
set +x
set -euo pipefail
umask 077

repo="$(cd "$(dirname "$0")/.." && pwd)"
source_config="$repo/output/mac/config.yaml"
check_only=false
while (( $# )); do
    case "$1" in
        --check-only) check_only=true; shift ;;
        --config)
            (( $# >= 2 )) || { printf '请指定待校验的配置文件。\n' >&2; exit 2; }
            source_config=$2; shift 2 ;;
        -h|--help)
            printf '用法  sudo bash mac/setup.sh [--config FILE]\n'
            printf '校验  bash mac/setup.sh --check-only [--config FILE]\n'
            exit ;;
        *) printf '未知参数。请使用 --help。\n' >&2; exit 2 ;;
    esac
done

fail() { printf '%s\n' "$1" >&2; exit 1; }
[[ $(uname -s) == Darwin ]] || fail '此安装脚本用于 macOS。'
command -v python3 >/dev/null || fail '请先安装 Python 3。'

label=io.github.coderlxm.mihomo-kit
target="system/$label"
plist="/Library/LaunchDaemons/$label.plist"
sudoers=/etc/sudoers.d/mihomo-kit
data='/Library/Application Support/MihomoKit'
core=/usr/local/bin/mihomo
ctl=/usr/local/bin/mihomo-ctl
version=v1.19.34
ui_version=v3.30.0

if ! $check_only; then
    [[ $EUID == 0 && -n ${SUDO_USER:-} && $SUDO_USER != root ]] ||
        fail '请从普通账户使用 sudo 运行安装脚本。'
    uid=$(/usr/bin/id -u "$SUDO_USER" 2>/dev/null) || fail '无法识别 sudo 的原始账户。'
    /usr/bin/pgrep -x MacPacketTunnel >/dev/null 2>&1 &&
        fail '检测到 Shadowrocket 隧道，请先断开。'
    managed_pid=$(/bin/launchctl print "$target" 2>/dev/null |
        /usr/bin/awk '$1 == "pid" && $2 == "=" { print $3 }' || true)
    for pid in $(/usr/bin/pgrep -x mihomo 2>/dev/null || true); do
        [[ $pid == "$managed_pid" ]] || fail '检测到另一套 Mihomo 正在运行。'
    done
    if [[ ! -f $data/.installed ]]; then
        if [[ -e $data || -e $plist || -e $sudoers || -e $ctl || -n $managed_pid ]]; then
            fail '安装位置已有文件，请先迁移现有安装。'
        fi
    fi
fi

work=$(mktemp -d /tmp/mihomo-kit.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/profile"
if $check_only; then
    /bin/cp -- "$source_config" "$work/profile/config.yaml" 2>/dev/null || fail '请先渲染配置。'
else
    /usr/bin/sudo -u "$SUDO_USER" /bin/cat -- "$source_config" >"$work/profile/config.yaml" 2>/dev/null ||
        fail '原始账户无法读取待安装配置。'
fi

case "$(uname -m)" in
    arm64) arch=arm64 ;;
    x86_64)
        if [[ $(/usr/sbin/sysctl -in hw.optional.arm64 2>/dev/null) == 1 ]]; then
            arch=arm64
        else
            arch=amd64-compatible
        fi ;;
    *) fail '不支持此 macOS CPU 架构。' ;;
esac
case "$arch" in
    arm64) core_sha=1a7a20eca63fbbaec90137717465bfde488d0db2a3a79b8fadebf9b2545b6e4c ;;
    amd64-compatible) core_sha=703bceaa494732fa456f47e6ac2f06bf0bc5593d4c927d5f61e10f1a31039c37 ;;
esac

download() {
    local url=$1 file=$2 expected=$3
    /usr/bin/curl --fail --silent --location --retry 2 --connect-timeout 15 --max-time 180 "$url" -o "$file" 2>/dev/null ||
        fail '下载官方发布包失败。'
    [[ $(/usr/bin/shasum -a 256 "$file" | /usr/bin/awk '{print $1}') == "$expected" ]] ||
        fail '官方发布包的 SHA-256 校验失败。'
}

asset="mihomo-darwin-$arch-$version.gz"
download "https://github.com/MetaCubeX/mihomo/releases/download/$version/$asset" "$work/core.gz" "$core_sha"
/usr/bin/gzip -dc "$work/core.gz" >"$work/mihomo"
chmod 700 "$work/mihomo"
"$work/mihomo" -t -d "$work/profile" -f "$work/profile/config.yaml" >/dev/null 2>&1 ||
    fail 'Mihomo 配置校验失败。请核对渲染目标和地理规则下载网络。'
if $check_only; then
    printf 'Mihomo %s 配置校验通过。\n' "$version"
    exit
fi

core_owned=yes
if [[ -f $data/.installed ]]; then
    read -r core_owned < "$data/.installed"
fi
if [[ $core_owned == uninstalled || ! -f $data/.installed ]]; then
    core_owned=yes
    if [[ -e $core || -L $core ]]; then
        /usr/bin/cmp -s "$core" "$work/mihomo" || fail '系统已有另一版本的 Mihomo 核心。'
        core_owned=no
    fi
fi

download "https://github.com/Zephyruso/zashboard/releases/download/$ui_version/dist.zip" "$work/ui.zip" \
    1f91c014e61e768240a86ad0a9bd565b247ec5a0e26b125fb5d19076682905b7
/usr/bin/ditto -x -k "$work/ui.zip" "$work/panel" >/dev/null 2>&1 || fail '面板解压失败。'
[[ -f $work/panel/dist/index.html ]] || fail '面板发布包缺少入口。'

python3 - "$work/job.plist" "$label" "$core" "$data" <<'PY'
from pathlib import Path
import plistlib
import sys

output, label, core, home = sys.argv[1:]
data = Path(home)
with open(output, "wb") as stream:
    plistlib.dump({
        "Label": label,
        "ProgramArguments": [core, "-d", home, "-f", str(data / "config.yaml")],
        "WorkingDirectory": home,
        "RunAtLoad": True,
        "KeepAlive": {"SuccessfulExit": False},
        "ThrottleInterval": 10,
        "StandardOutPath": str(data / "mihomo.log"),
        "StandardErrorPath": str(data / "mihomo.log"),
    }, stream)
PY
/usr/bin/plutil -lint "$work/job.plist" >/dev/null 2>&1 || fail 'LaunchDaemon 配置校验失败。'
printf '#%s ALL=(root) NOPASSWD: /bin/launchctl bootstrap system %s, /bin/launchctl bootout %s, /bin/launchctl kickstart -k %s, /bin/launchctl print %s\n' \
    "$uid" "$plist" "$target" "$target" "$target" >"$work/sudoers"
/usr/sbin/visudo -cf "$work/sudoers" >/dev/null 2>&1 || fail 'sudoers 校验失败。'

/usr/bin/install -d -o root -g wheel -m 0700 "$data"
/usr/bin/install -d -m 0755 /usr/local/bin /Library/LaunchDaemons /etc/sudoers.d
if /bin/launchctl print "$target" >/dev/null 2>&1; then
    /bin/launchctl bootout "$target" >/dev/null 2>&1 || fail '原 LaunchDaemon 停止失败。'
fi
printf '%s\n' "$core_owned" > "$data/.installed"
if [[ $core_owned == yes ]]; then
    /usr/bin/install -o root -g wheel -m 0755 "$work/mihomo" "$core"
fi
if [[ -f $data/config.yaml ]] && ! /usr/bin/cmp -s "$data/config.yaml" "$work/profile/config.yaml"; then
    /usr/bin/install -o root -g wheel -m 0600 "$data/config.yaml" "$data/config.previous.yaml"
fi
/usr/bin/install -o root -g wheel -m 0600 "$work/profile/config.yaml" "$data/config.yaml"
for geo in geoip.dat geosite.dat country.mmdb; do
    if [[ -f $work/profile/$geo && ! -f $data/$geo ]]; then
        /usr/bin/install -o root -g wheel -m 0600 "$work/profile/$geo" "$data/$geo"
    fi
done
/usr/bin/touch "$data/mihomo.log"
chmod 0600 "$data/mihomo.log"
rm -rf -- "$data/ui"
mv -- "$work/panel/dist" "$data/ui"
/usr/bin/install -o root -g wheel -m 0755 "$repo/mac/mihomo-ctl" "$ctl"
/usr/bin/install -o root -g wheel -m 0440 "$work/sudoers" "$sudoers"
/usr/bin/install -o root -g wheel -m 0644 "$work/job.plist" "$plist"
/bin/launchctl bootstrap system "$plist" >/dev/null 2>&1 || fail '已写入安装文件，LaunchDaemon 加载失败。'

for attempt in {1..30}; do
    code=$(/usr/bin/curl --noproxy '*' --max-time 1 --silent --output /dev/null --write-out '%{http_code}' \
        http://127.0.0.1:9090/version || true)
    case "$code" in
        200|401) printf 'Mihomo 已启动并设置开机自启。用 mihomo-ctl ui 打开面板。\n'; exit ;;
    esac
    sleep 1
done
fail 'LaunchDaemon 已注册，控制器尚未就绪。可用 mihomo-ctl status 查看状态。'
