#!/usr/bin/env bash
set +x
set -euo pipefail

purge=false
(( $# <= 1 )) || { printf '请使用 --help 查看卸载参数。\n' >&2; exit 2; }
case "${1:-}" in
    '') ;;
    --purge-config) purge=true ;;
    -h|--help) printf '用法  sudo bash mac/uninstall.sh [--purge-config]\n'; exit ;;
    *) printf '未知参数。请使用 --help。\n' >&2; exit 2 ;;
esac
[[ $EUID == 0 ]] || { printf '请用 sudo 执行卸载。\n' >&2; exit 1; }

label=io.github.coderlxm.mihomo-kit
target="system/$label"
data='/Library/Application Support/MihomoKit'
if [[ ! -f $data/.installed ]]; then
    printf '没有找到 Mihomo Kit 安装。\n'
    exit
fi
read -r core_owned < "$data/.installed"
if [[ $core_owned == uninstalled ]]; then
    if $purge; then
        rm -rf -- "$data"
    fi
    printf 'Mihomo Kit 已卸载。\n'
    exit
fi
if /bin/launchctl print "$target" >/dev/null 2>&1; then
    /bin/launchctl bootout "$target" >/dev/null 2>&1 ||
        { printf 'LaunchDaemon 停止失败。\n' >&2; exit 1; }
fi
rm -f -- "/Library/LaunchDaemons/$label.plist" /etc/sudoers.d/mihomo-kit /usr/local/bin/mihomo-ctl
if [[ $core_owned == yes ]]; then
    rm -f -- /usr/local/bin/mihomo
fi
printf 'uninstalled\n' > "$data/.installed"
if $purge; then
    rm -rf -- "$data"
fi
printf 'Mihomo Kit 已卸载。\n'
