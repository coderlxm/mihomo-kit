# Mihomo Kit

用 Mihomo v1.19.34 在 macOS、Windows、iOS 和 Android 上配置代理。桌面可安装裸核、开机自启和离线 zashboard。iOS 使用 Clash Lite 的 50 MB 内存限制适配版和 MRS 规则，Android 使用带 Google Play 防死锁规则的 ClashMetaForAndroid 版。

## 人类 3 步快速上手

1. **克隆并填写订阅。** 获得私有仓库访问权限后，执行 `git clone https://github.com/coderlxm/mihomo-kit.git`，进入 `mihomo-kit`。把 `secrets.env.example` 复制为 `secrets.env`，用本地编辑器填写 `PRIMARY_SUB_URL`。只有一条订阅就留空 `SECONDARY_SUB_URL`。桌面面板密钥 `CONTROLLER_SECRET` 留空时每次渲染会生成新值，更新时如需沿用旧密钥可在编辑器里填入原值。订阅和配置文件请留在本机。
2. **生成并校验。** macOS 需要 Python 3，Windows 可使用 Windows PowerShell 5.1 或 PowerShell 7。先渲染，再用本平台安装脚本的校验模式运行 `mihomo -t`。

   | 目标 | 渲染命令 | 输出 |
   | --- | --- | --- |
   | macOS | `bash mac/render-config.sh` | `output/mac/config.yaml` |
   | Windows x64 | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\windows\render-config.ps1` | `output/windows/config.yaml` |
   | iOS | `bash mac/render-config.sh --target ios` | `output/ios/config.yaml` |
   | Android | `bash mac/render-config.sh --target android` | `output/android/config.yaml` |

   macOS 校验用 `bash mac/setup.sh --check-only`。Windows 校验用 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\windows\setup.ps1 -CheckOnly`。在 Windows 为手机渲染时给渲染命令追加 `-Target ios` 或 `-Target android`。校验手机配置时把对应输出路径传给 `--config`（macOS）或 `-ConfigFile`（Windows）。首次校验需能下载官方核心和规则数据。
3. **安装或导入。**
   - **macOS** 在普通账号的终端执行 `sudo bash mac/setup.sh`，脚本安装 LaunchDaemon、`mihomo-ctl` 和离线面板。用 `mihomo-ctl status`、`mihomo-ctl ui` 查看状态和打开面板。
   - **Windows** 在管理员 PowerShell 中执行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\windows\setup.ps1`，脚本安装到 `C:\ProgramData\mihomo`（随系统 ProgramData 路径）并启动 `MihomoCore` 开机任务。将命令里的脚本换成 `.\windows\mihomo-ctl.ps1`，追加 `-Action Status` 或 `-Action Panel` 查看状态或打开面板。
   - **手机** 私下传送生成的 `config.yaml`，在 Clash Lite 或 ClashMetaForAndroid 中通过本地文件导入，再开启 VPN。Android 如有后台限电，可在系统设置允许客户端后台运行。

桌面面板地址为 `http://127.0.0.1:9090/ui/`。在本地编辑器查看已生成配置里的 `secret` 并粘贴到面板。代理端口为 `7890`，底层控制器监听环回地址。桌面启用 `allow-lan: true`，局域网设备可用桌面的局域网 IP 和代理端口。

## AI 辅助一键配置

在仓库目录打开 Antigravity、Claude Code、Codex 或 Cursor，直接发送下面这句话。

> 按仓库里的 mihomo-kit-setup skill 帮我配好本机 mihomo

让 AI 读取 [AGENTS.md](AGENTS.md) 和 [mihomo-kit-setup](.agents/skills/mihomo-kit-setup/SKILL.md)。平台和订阅数量确认后，用本地编辑器填订阅，告诉 AI “已填好”。

## 策略组怎么选

- **🤖 AI 专用** 默认选 **🚀 节点选择**，跟随全局选择。若以前在面板选过其他策略，手动切回 **🚀 节点选择** 即可恢复跟随。
- **双订阅** 默认走 **⚡ 自动高可用**，优先主订阅，主订阅故障时切备用。要用链路，选 **🛡️ 链式干净落地**，流量经 **🛫 备用订阅前置** 出发，从主订阅节点落地。若链路不通，手动换前置和落地节点。HY2 落地需要前置支持 UDP 转发，链式池会排除 VLESS 落地。
- **单订阅** 默认走 **☁️ 主订阅自动**，也可用 **🎯 手动选择** 固定节点。旧 `secrets.env` 中的 `XMYUN_SUB_URL`、`AIRPORT_EXT_SUB_URL` 仍可用，新变量存在时优先。

重新渲染后再次执行桌面安装命令可更新配置，安装脚本会备份上一份配置到服务目录。卸载用 `sudo bash mac/uninstall.sh`，或在管理员 PowerShell 运行 `windows/uninstall.ps1`。默认保留配置，显式使用 `--purge-config` 或 `-PurgeConfig` 才会删除服务目录。
