---
name: AI CLI Diagnostic Report
about: 提交脱敏后的 Codex / Claude Code / Gemini CLI 环境诊断日志
title: "[Env Issue] "
labels: diagnostics
---

> **安全提醒**：提交前请务必使用脱敏模式（`--redact` / `-Redact`），切勿粘贴任何 API Key、`auth.json` 或代理账号密码。

### 1. 目标工具与系统
- **受影响 CLI**：`Codex CLI` / `Claude Code` / `Gemini CLI`
- **操作系统**：(如 Windows 11 / macOS 15 / Ubuntu 24.04 / WSL2)

### 2. 报错原句
（粘贴终端中看到的完整报错信息）

### 3. 脱敏体检输出
请运行 `./scripts/doctor.sh --redact` 或 `.\scripts\doctor.ps1 -Redact` 并粘贴输出：

```text
（粘贴脱敏后的输出结果）
```
