# 通道路由表

测试后填写。Claude 派活前先读这个文件；找不到就按 `CLAUDE.md` 的默认规则（脚本优先）。
放在 `~/.config/multi-agent-sop/routing.md`（所有项目通用），项目里有 `.collab/routing.md` 时以项目的为准。

| 角色 | 通道 | 备注 |
|---|---|---|
| 写代码（Codex） | 脚本 `codex-worker`（Linux 虚拟机） | 填：脚本 / Agent Mesh `sop-write` / Mac 命令行 |
| 敏感任务（Codex xhigh） | 脚本 `codex-worker --deep` | |
| 审查 PR | 脚本 `codex-review` | |
| AGY 问答、审文案 | Agent Mesh（`sop-write` + `antigravity`） | 填：脚本 `agy-ask` / Agent Mesh / Mac 命令行 |
| 联网、登录类任务 | 脚本 `codex-worker --browser` | 若 Mesh 的可写模式能联网，可改成 Mesh |
| Gemini App | `gemini-relay` | 固定，没有别的选择 |

## 实测结论（填）
- Agent Mesh 的 Codex 跑在：____（Linux / Mac）
- Agent Mesh 的 AGY 跑在：____（Linux / Mac）
- 共享文件夹：Linux 路径 ____ ⇄ Mac 路径 ____
- 已知问题：____
