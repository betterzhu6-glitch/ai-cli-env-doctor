# AI CLI Environment Doctor

![Supports](assets/badge-tools.svg)
![Platform](assets/badge-platform.svg)
![Dependencies](assets/badge-deps.svg)
[![License](assets/badge-license.svg)](LICENSE)

> 一款零依赖、全平台通用的 **AI 编程终端环境体检工具**，一次性覆盖 **OpenAI Codex CLI**、**Anthropic Claude Code** 与 **Google Gemini CLI**。快速定位国内及跨区域开发环境下最常见的 `403 Forbidden`、终端未继承代理、`AggregateError [ETIMEDOUT]`、`localhost:1455` 回调失败、API Key 环境变量冲突、IPv6 双栈泄漏与 NTP 时钟偏差。
>
> **快捷入口**：[⚡ 立刻运行体检](#-一快速开始零依赖) · [🔧 三大 CLI 报错速查](#-三三大-cli-2026-高频报错速查表) · [🚨 Tibo 重置查询](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/tibo-reset/) · [💰 Codex 6 档比价](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/codex-recharge/) · [⏱️ 5h/周额度倒计时](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/quota-checker/) · [🛠️ 交互式排障树](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/troubleshooting/) · [💳 Codex 充值教程](https://gptwelfare.com/guides/codex-recharge/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=top-codex-recharge) · [📦 Releases](https://github.com/betterzhu6-glitch/ai-cli-env-doctor/releases)

---

## 一、快速开始（零依赖）

支持 **全量检测（`all`）** 或 **单项检测（`codex` / `claude` / `gemini`）**，运行结束后自动输出 `[针对性修复方案]` 并保持窗口不闪退（按回车退出）。

### Windows（PowerShell 5.1 / PowerShell 7+）

```powershell
# 全量体检（Codex CLI + Claude Code + Gemini CLI）
powershell -ExecutionPolicy Bypass -File .\scripts\doctor.ps1

# 仅体检指定工具（例如排查 Claude Code 403）
powershell -ExecutionPolicy Bypass -File .\scripts\doctor.ps1 -Target Claude

# 脱敏模式（截图、录屏或提 Issue 时自动隐藏真实 IP 与代理凭据）
powershell -ExecutionPolicy Bypass -File .\scripts\doctor.ps1 -Redact

# 自动化 / CI 模式（跳过结束停留）
powershell -ExecutionPolicy Bypass -File .\scripts\doctor.ps1 -Redact -NoPause
```

> 不想安装 Git？可直接从 **[Releases](https://github.com/betterzhu6-glitch/ai-cli-env-doctor/releases/latest)** 下载 `doctor.ps1`，右键选择 **「使用 PowerShell 运行」**（首次如提示执行策略更改，输入 `Y` 回车即可）。

### macOS / Linux / WSL2

```bash
chmod +x scripts/doctor.sh

# 全量体检
./scripts/doctor.sh

# 单项体检（codex / claude / gemini）
./scripts/doctor.sh --target claude

# 脱敏模式（截图/提 Issue）
./scripts/doctor.sh --redact
```

---

## 二、7 大体检模块说明

| 模块 | 检测内容 | 精准定位的典型问题 |
| :--- | :--- | :--- |
| **`[1/7]` Node.js 与 CLI 版本** | 检测 `node` 主版本号及 `codex` / `claude` / `gemini` 安装路径 | Node `< v18/v20` 报错、`command not found`、`npm EACCES` |
| **`[2/7]` 代理与终端继承** | 检查 `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY` 及 Windows WinINET 系统代理 | 浏览器能开但终端秒报 `403` / `ETIMEDOUT`；代理拦截 `localhost` 回调 |
| **`[3/7]` 环境变量冲突与端口** | 检测 `OPENAI_API_KEY` 与 `auth.json` 冲突、`1455` 端口占用、`ANTHROPIC_API_KEY` 残留、`GOOGLE_CLOUD_PROJECT` | 订阅号误报 `insufficient_quota`、`This organization has been disabled`、端口占用 |
| **`[4/7]` 出口 IPv4 与 ASN** | 通过 `ipinfo.io` 识别国家/地区与高密度共享机房 ASN | 受限地区拦截、高危机房 IP 引发 WAF 403 或强制二次验证 |
| **`[5/7]` IPv6 双栈泄漏** | 探测本机是否存在未走代理的直连 IPv6 流量 | IPv4/IPv6 地区漂移触发异地风控 |
| **`[6/7]` 三大端点连通性** | 实测 `chatgpt.com`、`auth.openai.com`、`api.anthropic.com`、`claude.ai`、`generativelanguage.googleapis.com` | 跨国路由分流、Cloudflare 403 人机墙、TLS 超时 |
| **`[7/7]` 系统时钟偏移（NTP）** | 对比本机与服务端 UTC 时间差（阈值 ≤ 30 秒） | OAuth `state` / JWT 令牌校验失败导致登录回跳 |

---

## 三、三大 CLI 2026 高频报错速查表

### 1. Anthropic Claude Code

| 报错原句 / 现象 | 常见根因 | 快速修复方案 |
| :--- | :--- | :--- |
| `OAuth error: Failed to fetch user roles: Request failed with status code 403` | 终端未走代理（只开了系统代理）、出口为受限区或高危共享机房 IP | 运行 `doctor` 核对 `[2/7]`、`[4/7]`，开启代理 **TUN 模式** 或显式设置 `HTTPS_PROXY` 后重试 `claude /login` |
| `/login` 卡在 `Waiting for authentication...` | 本地回环回调被防火墙/代理/SSH 拦截 | 复制终端里的授权链接到浏览器登录，再把回调 code 粘贴回终端；同时配置 `NO_PROXY="localhost,127.0.0.1,::1"` |
| `Permission denied (EACCES)` 或旧 npm 版冲突 | 使用过 `sudo npm i -g` 导致全局目录权限错乱 | 卸载旧 npm 版，改用官方原生安装器：`curl -fsSL https://claude.ai/install.sh \| bash`（Win：`irm https://claude.ai/install.ps1 \| iex`） |
| 已有 Pro/Max 订阅却报 `This organization has been disabled` 或额度异常 | 环境变量残留旧的 `ANTHROPIC_API_KEY` 覆盖了 OAuth 登录态 | 执行 `unset ANTHROPIC_API_KEY`（PowerShell：`Remove-Item Env:ANTHROPIC_API_KEY`），如需走兼容网关再单独配置 `ANTHROPIC_BASE_URL` + `ANTHROPIC_AUTH_TOKEN` |

### 2. OpenAI Codex CLI

| 报错原句 / 现象 | 常见根因 | 快速修复方案 |
| :--- | :--- | :--- |
| 跳转 `http://localhost:1455/auth/callback` 报 `ERR_CONNECTION_REFUSED` | 远程 SSH / Docker / WSL2 无法回连本机 `1455` 端口，或端口被占 | 优先改用 `codex login --device-auth`；或用 `ssh -L 1455:localhost:1455` 转发端口并配置 `NO_PROXY` |
| `token endpoint returned status 403` / `unsupported_country` | 终端直连或路由分流被 WAF 拦截 | 开启 TUN 模式统一路由，或通过 `printenv OPENAI_API_KEY \| codex login --with-api-key` 切换 API Key 登录 |
| 已开 ChatGPT Plus 却报 `insufficient_quota` | 同时存在 `OPENAI_API_KEY` 与 `~/.codex/auth.json` | 清理 `OPENAI_API_KEY` 环境变量并检查 `~/.codex/config.toml` 自定义 provider |
| 强制跳手机验证（`add-phone` / `fraud_guard` / 收不到短信） | 出口 IP 风控分过高、路由分流或号段类型被拒收 | 参见深度专题仓库 **[codex-login-troubleshooter](https://github.com/betterzhu6-glitch/codex-login-troubleshooter)** |

### 3. Google Gemini CLI

| 报错原句 / 现象 | 常见根因 | 快速修复方案 |
| :--- | :--- | :--- |
| 浏览器授权成功后终端报 `AggregateError [ETIMEDOUT]` | Node 进程未走代理导致直连 Google API 超时 | 开启代理 **TUN 模式**，或在当前终端显式注入 `HTTP_PROXY` / `HTTPS_PROXY` 后运行 `gemini -d` 确认日志 |
| `GOOGLE_CLOUD_PROJECT environment variable not found` 或 403 权限拒绝 | 企业 Workspace / Code Assist 鉴权模式需要显式项目 ID | 设置 `export GOOGLE_CLOUD_PROJECT="your-project-id"`，或切换个人 AI Studio `GEMINI_API_KEY` 模式 |
| 安装或启动报语法/模块错误 | 本地 Node.js 版本低于 v20 | 通过 `nvm install 20 && nvm use 20` 升级 Node.js 后重新执行 `npm i -g @google/gemini-cli` |

---

## 四、关联开源项目、免费图文指南与按需配套入口

### 1. 同系列开源排错仓库
- **Codex CLI 登录与手机验证 7 项深度排查**：[betterzhu6-glitch/codex-login-troubleshooter](https://github.com/betterzhu6-glitch/codex-login-troubleshooter)
- **Codex 中文免费工具站（8 页工具集合 + 隐私加固自检脚本）**：[betterzhu6-glitch/codex-cli-setup-and-billing-guide-zh](https://github.com/betterzhu6-glitch/codex-cli-setup-and-billing-guide-zh) ｜ [在线工具总览](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/) ｜ [Tibo 重置](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/tibo-reset/) ｜ [6 档点数比价](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/codex-recharge/) ｜ [Plus vs Pro 对比](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/plus-vs-pro/) ｜ [API 费用计算](https://betterzhu6-glitch.github.io/codex-cli-setup-and-billing-guide-zh/api-cost/)
- **Gemini Pro 学生认证与日区实操指南**：[betterzhu6-glitch/gemini-pro-jp-student-guide](https://github.com/betterzhu6-glitch/gemini-pro-jp-student-guide)

### 2. 三大 CLI 免费图文教程与按需核对入口（实时价格与库存以页面为准）

| 对应工具 / 痛点 | 免费图文教程（AI 福利站） | 按需核对入口（GoodShopit 现货） |
| :--- | :--- | :--- |
| **OpenAI Codex CLI**（`add-phone` 过验 / Plus 与点数选型） | [Codex 怎么充值（2026 完整教程）](https://gptwelfare.com/guides/codex-recharge/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-codex-recharge) ｜ [GPT 怎么充值避坑指南](https://gptwelfare.com/guides/gpt-recharge/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-gpt-recharge) ｜ [Codex 福利与接码指南](https://gptwelfare.com/guides/codex-welfare-sms-guide/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-codex-sms) | [Codex 单次接码·渠道2](https://goodshopit.online/products/codex-phone-once-channel-2?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-codex-sms) ｜ [ChatGPT Plus 本人直充](https://goodshopit.online/products/goodshop-gpt-plus-direct?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-gpt-plus) ｜ [Codex API 10M 包](https://goodshopit.online/products/goodshop-prodseller-codex10m?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-codex-api) |
| **Anthropic Claude Code**（订阅 / API 余额边界排查） | [Claude 充值与 API 教程](https://gptwelfare.com/guides/claude-recharge/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-claude-recharge) | [Claude 充值专区](https://goodshopit.online/categories/claude-recharge?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-cat-claude) |
| **Google Gemini CLI / Antigravity**（日美区直充 / 接码） | [Gemini 认证与日区教程](https://gptwelfare.com/guides/gemini-student-guide/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-gemini-guide) ｜ [手机接码避坑指南](https://gptwelfare.com/guides/sms-verification-guide/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sms-guide) | [Gemini 日区本人直充](https://goodshopit.online/products/google-ai-jp?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-gemini-jp) ｜ [Gemini 美区本人直充](https://goodshopit.online/products/google-ai-us?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-gemini-us) ｜ [Google 一次性接码](https://goodshopit.online/products/goodshop-google-sms-once?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=table-sku-google-sms) |
| **AI 福利站总导航** | [AI 福利站首页（gptwelfare.com）](https://gptwelfare.com/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=footer-welfare-home) | [GoodShopit 自助商城](https://goodshopit.online/?utm_source=github&utm_medium=readme&utm_campaign=ai-cli-env-doctor&utm_content=footer-shop-home) |

> **安全声明**：请勿在任何 GitHub Issue 或公开社群泄露账号密码、`accessToken`、`Session JSON` 或短信验证码。脚本 `-Redact` / `--redact` 脱敏模式会自动隐藏真实 IP、代理凭据与全部外部扩展链接。

### 3. 社区图文专栏与深度排坑实录
- **CSDN 博客**：[三大 AI 编程 CLI（Codex / Claude Code / Gemini CLI）401/403/429 排错全指南](https://blog.csdn.net/qq_60901210/article/details/173005885) ｜ [Codex CLI 环境变量冲突与登录排坑](https://blog.csdn.net/qq_60901210/article/details/172894553)
- **知乎专栏**：[2026 国内 GPT 怎么充值不踩坑？美区苹果礼品卡内购全步骤 + 4 条防封红线](https://zhuanlan.zhihu.com/p/2119950981580571862) ｜ [ChatGPT Plus、Codex 点数与 API 计费边界拆解](https://zhuanlan.zhihu.com/p/2117437100450752411)
- **腾讯云开发者社区**：[2026 国内 GPT 怎么充值与 OpenAI 结算架构排查](https://cloud.tencent.com/developer/article/2821724) ｜ [Codex CLI 计费与登录排坑](https://cloud.tencent.com/developer/article/2815527) ｜ [Codex add-phone 排查](https://cloud.tencent.com/developer/article/2815782)
- **稀土掘金**：[OpenAI Codex CLI 429/1455/配置冲突排查实测](https://juejin.cn/post/7723080415805112339) ｜ [Codex CLI 计费与 ChatGPT Plus 实测排坑](https://juejin.cn/post/7720539940791320614)

---

## Contributing & Feedback

欢迎在 Issues 中提交脱敏后的诊断输出（`./scripts/doctor.sh --redact` 或 `.\scripts\doctor.ps1 -Redact`），或通过 PR 补充新的 AI 编程 CLI 诊断模块（如 Cursor / Windsurf / OpenCode 等）。
