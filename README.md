# Mihomo 裸核跨机配置套件（方案 B：模板与隐私分离）

本私有仓库仅保存**脱敏后的配置模板、分流规则、策略组与运维脚本**，**不包含任何真实订阅链接、Token 或 Controller Secret**。

## 核心特性
- **双订阅清晰分家**：小明云直连 + 外部机场各自独立策略组
- **自动高可用**：默认优先小明云主力，异常自动切外部机场兜底
- **链式干净落地**：外部机场前置中转 → 小明云干净 IP 落地（`HY2` / `AnyTLS`，自动排除 `VLESS` 兼容问题），适合 AI / Google 防风控
- **防死锁规则**：`googleapis.cn`、`xn--ngstr-lra8j.com`、`gvt1~3.com` 强制排在 `.cn` 与 `GEOIP,CN` 之前

## macOS 新机使用 / 多机同步

1. 克隆仓库并填写本地私密订阅（`secrets.env` 已被 `.gitignore` 忽略）：
   ```bash
   git clone https://github.com/coderlxm/mihomo-kit.git
   cd mihomo-kit
   cp secrets.env.example secrets.env
   # 编辑 secrets.env 填入 XMYUN_SUB_URL 和 AIRPORT_EXT_SUB_URL
   ```
2. 渲染本地配置并同步控制脚本：
   ```bash
   bash mac/render-config.sh
   install -m 755 mac/mihomo-ctl ~/.local/bin/mihomo-ctl
   ```
3. 校验并重启（已安装 LaunchDaemon 时）：
   ```bash
   mihomo-ctl restart
   ```
4. 日常更新规则（家里/公司多机同步）：
   ```bash
   git pull && bash mac/render-config.sh && mihomo-ctl restart
   ```
