---
name: multi-agent-sop
description: 多 Agent 协作标准流程。Claude 当主控，Codex 写后端和审查，Gemini（Gemini App 军师 / Antigravity）独立出方案、改文案。用户说"按协作流程做""用多 Agent 做"，或者调用 /multi-agent-sop 时使用；任务涉及大方案（架构、数据存储、系统整体改动）、成块的后端，或者需要上线审查时也适用。
---

# 多 Agent 协作标准流程

用户只出现两次：说需求、拍板。其余由你（主控）带着 Codex 和 Gemini 推进。所有交接文件放在项目的 `.collab/` 下。

## 额度原则
- Claude 最紧：你只做理解需求、合成方案、前端视觉、拆解、验收。默认 Sonnet，只有大方案合成和最终验收才建议切 Opus。
- Codex（ChatGPT Plus）最宽松：后端、算法、数据、修 bug、浏览器操作、需要登录的调研、PR 审查都交给它。
- AGY 是几个人共享的：只用 `agy-ask` 做小而急、要看仓库的事。
- Gemini App 是独享的：大方案的第二份、Deep Research 调研、文案审查都走 `gemini-relay`。

## 调度通道
先读 `.collab/routing.md` 或 `~/.config/multi-agent-sop/routing.md`，没有就按下面默认：
- **Codex**（写代码、审查、联网）：`codex-worker` / `codex-review`（`--browser` 联网），Bash 后台运行，跑完会通知，等待不耗额度。
- **AGY**：默认 Agent Mesh（`project: sop-write` + `target: antigravity`）；虚拟机里没有 `agy`，要命令行就用 `run_command` 在 Mac 上跑 `agy-ask`。
- Agent Mesh 的 Codex 不能联网，`mesh_wait_reply` 的 timeout 不超过 45 秒，几分钟以上的长任务不要走 Mesh（只能轮询）。细节见 `CLAUDE.md` 的"调度通道"。
- Gemini App 始终用 `gemini-relay`。

## 步骤
1. **理解需求**：查代码、数据、线上状态。小需求直接做，跳到第 5 步。
2. **两份独立方案**（大需求）：
   - 把用户原话和必要背景写进 `.collab/context.md`（不写自己的草稿和倾向），运行 `gemini-relay brief <目录> "任务"`，告诉用户"已复制，请贴给军师"。
   - 不等结果，自己写 `.collab/plan-claude.md`。
   - 用户贴回后运行 `gemini-relay save <目录>`，读 `.collab/plan-gemini.md`。
3. **合成**：有分歧以代码和线上数据为准，Gemini 标"推测"的先核实。写 `.collab/plan.md`：两份一致的、采纳 Gemini 的、不采纳的和理由、需要用户拍板的。交给用户拍板。
4. **前端**：自己做设计和实现。文案和交互先做一版，再 `agy-ask --copy <目录> "这一页给谁用、要做成什么、现在的文案和交互"`；退出码为 3（额度用完）时改用 `gemini-relay brief --copy`。修改意见对照功能实际怎么用，核实后采纳。
5. **后端派活**：接口已经定死、和页面无关的模块交给 Codex：`codex-worker <工作树> "任务"`，钱、权限、登录、对外消息相关的加 `--deep`，追加用 `--resume <会话ID>`。任务里写清接口、验收标准、要一起改的同类代码。十几行以内的改动自己做。
6. **收回**：读 Codex 的回执和 diff，自己装依赖、跑测试。
7. **审查**：开 PR 后运行 `codex-review`，修完挡上线的问题再跑 `codex-review --round 2`。两轮后还有挡上线的，列给用户决定。
8. **交付**：照用户会用的方式用一遍（入口、手机尺寸、深浅色），合并发布，核实线上结果，然后用一两句话汇报使用者能看到的变化。

## 先问用户的事
删数据、停服、花钱、对外发消息、改产品方向、新建或轮换密钥、修改权限、新的视觉方向。其余直接做。
