# 通道路由表

测试后填写。Claude 派活前先读这个文件；找不到就按 `CLAUDE.md` 的默认规则。
放在 `~/.config/multi-agent-sop/routing.md`（所有项目通用），项目里有 `.collab/routing.md` 时以项目的为准。

下面是 2026-11-29 真机实测后的默认值（Cage 虚拟机 + Mac 宿主机 + Agent Mesh），换环境后请按 `tests/TEST-PLAN.md` 重测再改。

| 角色 | 通道 | 备注 |
|---|---|---|
| 写代码（Codex） | 脚本 `codex-worker`（虚拟机里） | Bash 后台运行，跑完通知；已验证 |
| 敏感任务（Codex xhigh） | 脚本 `codex-worker --deep` | |
| 审查 PR | 脚本 `codex-review` | |
| 联网、调研 | 脚本 `codex-worker --browser` | Agent Mesh 的 Codex 不能联网，不要用它 |
| AGY 问答、审文案 | Agent Mesh（`project: sop-write` + `target: antigravity`） | 虚拟机里没有 `agy`；要命令行就用 `run_command` 在 Mac 上跑 `agy-ask` |
| 要在 Mac 上跑的命令 | Cage 的 `run_command` 工具 | 先 `uname -s` 确认是 Darwin；`dir` 只能在项目目录内 |
| Gemini App | `gemini-relay` | 固定，没有别的选择 |

## 实测结论
- Agent Mesh 的 Codex 跑在：**Mac**　Agent Mesh 的 AGY 跑在：**Mac**
- 虚拟机里的 Codex 命令行：能用（已登录），不在 PATH 里；虚拟机里没有 `agy`
- 共享文件夹：Linux 路径和 Mac 路径**相同**（虚拟机里是 sshfs 挂载）
- `mesh_wait_reply` 的 `timeout_seconds` 不能到 120（会报超时），用 45 以内；没有完成通知，长任务走脚本

## 本机路径（每台机器不同，按 `bin/collab-doctor` 的输出填）
- 虚拟机：`CODEX_BIN=/usr/lib/chatgpt/resources/codex`
- Mac：`CODEX_BIN=/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex`，`AGY_BIN=/Applications/Gemini.app/Contents/Helpers/agy`

## 还没验证
- 哪条通道更省 Claude 额度（缺 5 小时额度读数和命令行的 P4）
- 借用 Mac 上已登录的浏览器会话
- `sop-write-xhigh`、`sop-review-xhigh` 两个项目
