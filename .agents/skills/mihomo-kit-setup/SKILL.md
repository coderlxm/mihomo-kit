---
name: mihomo-kit-setup
description: 为用户在 macOS、Windows、iOS 或 Android 上渲染、校验和安装 Mihomo Kit，按订阅数量选择配置并保护本地凭据。
---

# 配置 Mihomo Kit

1. **先确认两个问题。** 目标是 macOS、Windows、iOS Clash Lite 还是 Android ClashMetaForAndroid？有一条还是两条 Mihomo 订阅？使用用户已经给出的答案。
2. **准备本地凭据。** 将 `secrets.env.example` 复制为仓库根目录的 `secrets.env`。已有文件时直接沿用。请用户用本地编辑器填入主订阅，有第二条时再填写备用订阅。桌面面板密钥可以留空让脚本生成。让用户只回复“已填好”，不要在对话或终端展示文件，也不要把值作为命令参数传递。
3. **渲染和静态校验。** 依照 [README](../../../README.md) 执行对应平台命令。macOS 用 `bash mac/render-config.sh --target mac`，Windows 用 `windows/render-config.ps1`，手机则选择 `ios` 或 `android` 目标。随后运行本平台安装脚本的 `--check-only` 或 `-CheckOnly`，用 `--config` 或 `-ConfigFile` 指定手机输出。已有 v1.19.34 时可在临时目录复制输出配置并直接运行 `mihomo -t -d DIR -f DIR/config.yaml`。丢弃 Mihomo 原始输出，报告退出码。校验失败时先核对配置目标和公开规则数据是否可下载。
4. **无损验证。** 在临时目录用虚拟订阅复现渲染，核对策略组、规则顺序、监听设置和权限。需要试跑时，先用另一份临时配置关闭 TUN 和 DNS 监听，把控制器和混合端口绑定在环回的空闲端口，只对临时进程发本地请求。现有服务、现有 VPN、系统代理和已有配置按 [AGENTS.md](../../../AGENTS.md) 保护。结束后清理临时进程和文件。
5. **安装自启或手机导入。** 用户已要求在目标机安装时，macOS 用 `sudo bash mac/setup.sh`，Windows 用管理员 PowerShell 执行 `windows/setup.ps1`。由用户处理系统提权对话框。遇到其他代理服务或 VPN 正在运行时，保留现状并告知用户发生冲突。手机通过可信的本地传输方式导入，在客户端授权 VPN。如客户端提供按需连接，再按用户需要开启。Android 可检查系统电池管理是否允许客户端后台运行。
6. **交付核对。** 汇报配置路径、单/双订阅、校验结果、是否启动或导入。桌面用控制命令检查服务状态并打开面板，让用户在本地编辑器查看并填写面板密钥。说明 **🤖 AI 专用** 默认跟随 **🚀 节点选择**。双订阅说明主订阅优先、备用前置加主订阅落地、HY2 的 UDP 要求和如何切换节点。手机确认用户能切换策略并实际发起连接。每次交付都清点凭据文件与临时目录，报告真实运行验证完成到了哪一步。
