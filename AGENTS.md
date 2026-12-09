# Mihomo Kit 项目约定

- 在仓库中只维护占位模板和通用脚本。真实订阅 URL、token、controller secret 和个人账号名不得写入模板、脚本、提交、Git diff、终端输出、日志摘录或聊天。禁止提交 `secrets.env`、渲染后的 `config.yaml`、订阅缓存和生成目录。用户通过本地编辑器填写凭据，AI 只检查文件是否存在并检查脚本的退出状态。涉及真实配置的命令关闭 shell 跟踪并丢弃原始输出。
- `PRIMARY_SUB_URL` 必填。有 `SECONDARY_SUB_URL` 时启用主订阅、备用订阅、链式前置与自动故障转移。留空时使用单订阅。兼容旧的 `XMYUN_SUB_URL` 和 `AIRPORT_EXT_SUB_URL`，新变量存在时优先，包括空值。桌面 `CONTROLLER_SECRET` 留空时随机生成，手机由客户端管理控制器。根目录 `config.template.yaml` 与 `templates/mac-dual.template.yaml` 同步。
- 交付时说明 **🤖 AI 专用** 默认跟随 **🚀 节点选择**，面板保存过选择的用户可以手动切回。双订阅的 **⚡ 自动高可用** 优先主订阅。选择 **🛡️ 链式干净落地** 时，前置来自备用订阅，落地来自主订阅。前置要能访问落地地址并支持落地协议所需传输，HY2 需要 UDP 转发。链式池排除 VLESS 落地，失败时可手选两端节点。桌面混合端口默认向局域网开放，控制器只监听本机。
- 无损校验使用独立临时目录、虚拟订阅和 `mihomo -t -d DIR -f DIR/config.yaml`。真实导入文件也可在隔离目录做静态校验，输出只报告退出码。优先使用安装脚本的 `--check-only` 或 `-CheckOnly`。使用临时配置做运行验证时关闭 TUN 和 DNS 监听，控制器与混合端口绑定环回和空闲端口，用完结束临时进程并清理目录。保护正在使用的服务和配置，更新系统服务只在用户请求安装的目标机上进行。
- 修改脚本后，检查 Bash 语法和 PowerShell 脚本的 UTF-8 BOM。校验六份模板、订阅数量切换及根模板同步。提交前扫描工作树、暂存区和 Git 差异，发现疑似秘密时只报告数量和检查范围。
- 用户要求 AI 辅助配置时，按 [.agents/skills/mihomo-kit-setup/SKILL.md](.agents/skills/mihomo-kit-setup/SKILL.md) 操作。
