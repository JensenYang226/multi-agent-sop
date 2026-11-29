# 多 Agent 协作标准流程（multi-agent-sop）

> 按 Claude Pro + ChatGPT Plus + Google AI Pro 的额度调整

思路来自数字生命卡兹克的文章[《毫无保留地分享一下，我是如何让Claude、GPT和Gemini完美协同的》](https://x.com/Khazix0918/status/2124680457623425334)，规则按自己的额度重写。原文作者的 Claude 额度明显很宽裕，而这里只有 Claude Pro，所以**结构照搬，分工门槛重新划**。

## 1. 原文结构（保留不变的部分）

```
我：说需求 ──► Claude 主控：理解、查代码/数据
                 ├─ Claude 出一份方案
                 └─ Gemini 独立出一份（只给原话+背景，不给 Claude 草稿）
              ──► Claude 逐条对比合成（写明一致/采纳/不采纳及理由）
我：拍板 ──► Claude 出前端设计 ──► Gemini 审文案和交互 ──► Claude 核实后采纳
          ──► Claude 定接口+验收标准 ──派活单──► Codex 写成块的后端
          ──► Claude 读 diff、自己跑测试
          ──► PR ──► Codex 审查（最多 2 轮，分两级）──► CI ──► 合并发布 ──► 核实线上
```

用户只出现两次：说需求、拍板。

## 2. 和原文不同的地方：额度分配

| 额度池 | 稀缺度 | 原文用法 | 本仓库的用法 |
|---|---|---|---|
| **Claude Pro**（Claude Code） | 🔴 最紧，5 小时窗口 + 周上限 | 主控，几十行的改动也自己做 | 主控，但**只做理解、合成、前端视觉、验收**。后端代码超过一个小函数就派给 Codex；联网调研不自己做。默认 Sonnet，只有大方案合成和最终验收才切 Opus |
| **ChatGPT Plus**（Codex CLI） | 🟡 相对宽松 | 后端写代码用 xhigh，审查用 Sol | **主要干活的**：后端、算法、数据、修 bug、浏览器操作、联网调研、PR 审查。写代码默认 `high`，只有钱、权限、登录、对外发消息相关的才用 `xhigh` |
| **AGY**（Antigravity，3–4 人共享） | 🟠 紧，不可控 | `agy-ask` 跑大方案 + 审文案 | **只做小而急、又必须看仓库的事**：带着目录审一页的文案和交互。不跑大方案，避免把共享成员的额度用光 |
| **Gemini App**（Pro 独享） | 🟢 最宽松，只能手动 | 未使用 | **接替 agy-ask 跑大方案**（只需要原话+背景，不用看仓库，正好适合手动转交）；大型调研用 Deep Research，省下 Codex 额度；看截图审视觉和文案 |

### 为什么 Gemini App 适合当"大方案军师"
原文要求给 Gemini 的只能是"原话和必要背景"，不能给代码和草稿。这正好意味着它不需要访问仓库，手动粘贴一次就够了。大方案本身也不急（Claude 同时在出自己那份），等你转交几分钟没有影响。

### 某个池子用完时
| 用完 | 怎么办 |
|---|---|
| Claude 5 小时窗口 | 正在跑的 Codex 任务不受影响；纯后端的活可以直接在 Codex 里继续，Codex 读 `CODEX.md`。前端和验收等窗口刷新。实在急，可以在 Antigravity 里用它的 Claude 模型应急（另一个池，但也是共享的） |
| Codex | 只剩小改动给 Claude Sonnet；大块后端排队，不让 Claude 硬写（太耗 Claude 额度） |
| AGY | 文案审查改走 Gemini App（贴截图和文案） |
| Gemini App | 跳过军师环节，Claude 自己出方案，在合成说明里标"本次无第二方案" |

**每周节奏**：Claude 周额度在周三前用到大约 60% 就收紧，大方案合成也改用 Sonnet；Codex 的 `xhigh` 只留给敏感文件。

## 3. 文件清单

| 文件 | 作用 |
|---|---|
| `CLAUDE.md` | 主控规则（基于原文改写），可以链接成 `~/.claude/CLAUDE.md` |
| `CODEX.md` | Codex 规则（干活和审查），可以链接成 `~/.codex/AGENTS.md` |
| `GEMINI.md` | AGY 里 Gemini 的规则，`agy-ask` 会自动带上 |
| `gemini-skills/junshi/SKILL.md` | Gemini App 的「军师」skill（上传到 Gemini 即可） |
| `skills/multi-agent-sop/` | Skill：在任意任务里用 `/multi-agent-sop` 调起整套流程（Claude Code 和 Codex 都能用） |
| `bin/codex-worker` | 派活：固定档位，只能写工作树 |
| `bin/codex-review` | PR 审查：分两级，按改动的文件决定推理深度 |
| `bin/agy-ask` | 只读调用 AGY 里的 Gemini（**需要按 agy CLI 的实际参数改一行**） |
| `bin/gemini-relay` | 打包 brief（开头带 `/junshi`）→ 复制到剪贴板 → 打开 Gemini；回复从剪贴板写回文件（macOS） |
| `routing.example.md` | 通道路由表模板：测试后填写，Claude 按它选通道（安装时复制到 `~/.config/multi-agent-sop/routing.md`） |
| `bin/collab-doctor` | 体检：codex/agy 在不在、在哪台机器、登录状态、Agent Mesh 桥接端口 |
| `tests/` | 自测脚本（`selftest.sh`）、探针任务、检查脚本和真机测试计划（`TEST-PLAN.md`） |
| `install.sh` | 一键安装（全部用软链接，`git pull` 后自动更新） |

## 4. 安装与调用

```bash
git clone https://github.com/JensenYang226/multi-agent-sop.git ~/multi-agent-sop
```

```bash
~/multi-agent-sop/install.sh
```

只装脚本和 Skill，不动你现有的全局规则。想让每个项目都默认按这套规则走，加 `--rules`（原文件会先备份）：

```bash
~/multi-agent-sop/install.sh --rules
```

然后：
1. 打开 https://gemini.google.com → 设置 → Skills → 上传 `gemini-skills/junshi/SKILL.md`（上传目前只有网页版和 Mac 版支持；也可以选"手动创建"，把名字 `junshi`、描述和正文粘进去）。以后在对话里输入 `/junshi` 就能调用。
2. 按 `agy --help` 改 `bin/agy-ask` 里的 `AGY_RUN` 那一行。
3. 用 `codex exec --help` 核对 `codex-worker` / `codex-review` 用到的参数；模型名可以用环境变量 `CODEX_WORKER_MODEL`、`CODEX_REVIEW_MODEL`、`AGY_MODEL` 设置。

**以后怎么用**
- 本机：在任何项目里对 Claude Code 说"按协作流程做"，或者输入 `/multi-agent-sop`。
- Claude Code 云端会话：让它把这个仓库加进会话（add repo），再按 `skills/multi-agent-sop/SKILL.md` 执行。云端没有你本机的 Codex / Gemini 登录状态，通常只能用到流程和规则部分。
- 更新规则：直接在仓库里改、提交，各台机器 `git pull` 就生效。

## 5. 在 Claude Cage 里用（2026-11-29 真机实测）

[Agent Mesh](https://github.com/pomelopaw/agent-mesh) 是 Cage 的插件。三条通道都测过，结论如下：

| | Linux 虚拟机里的命令行 | Mac 上的命令行（Cage 用 `run_command` 调用） | Agent Mesh |
|---|---|---|---|
| Codex 跑在哪 | 虚拟机 | Mac | **Mac** |
| AGY 跑在哪 | ❌ 虚拟机里没有 `agy` | Mac（`agy` 在 Gemini.app 里） | **Mac** |
| 写文件、续聊、只读审查 | ✅ | ✅ | ✅ |
| 能联网吗 | 默认不能，`--browser` 能 | 默认不能，`--browser` 能 | ❌ **不能**（只有只读、读写两档，没有联网档） |
| 长任务怎么等 | 后台运行，跑完通知 | 同左 | ❌ 没有通知，只能 `mesh_wait_reply` 轮询；120 秒会报超时，要 ≤45 秒 |
| 取消任务 | 手动结束进程 | 同左 | ✅ `mesh_cancel_conversation` 能中止正在跑的命令 |
| 一次任务耗时 | 约 15–40 秒 | 约 20–60 秒 | 约 15–30 秒 |

虚拟机和 Mac 看到的是同一个共享文件夹，路径也完全一样（虚拟机里是 sshfs 挂载，文件的 SHA-256 一致），所以 Agent Mesh 不用做路径映射。

**默认分工**：Codex 用脚本（虚拟机里的命令行），AGY 用 Agent Mesh。需要在 Mac 上执行时，Cage 里的 Claude 用 `run_command`。Claude 5 小时额度的读数这次没记录，所以"哪条通道更省 Claude 额度"还没有实测数据，只有轮询次数：Mesh 跑一个 161 秒的任务调了 3 次 `mesh_wait_reply`。

**设置步骤**
1. Claude Cage → 插件 → 插件市场，安装 Agent Mesh。
2. 要用 AGY 的话，在装了 Antigravity 的那台机器上运行 Agent Mesh 仓库里的 `sidecar/bridge_sidecar.py`（监听本机 `127.0.0.1:18765`）。不用 AGY 可以跳过。
3. 在 Agent Mesh 面板建协作项目。**一个项目里只能放一个 Codex**（添加时没有名字输入框，名字取自文件夹名；同一工作区再添加会替换原来的），所以每种档位建一个项目，用**项目 Key** 区分，Claude 调用时传 `project` 参数：

| 项目 Key | 工作区 | 协作者 | 沙箱 | 推理深度 | 用途 |
|---|---|---|---|---|---|
| `sop-write` | 项目目录 | Codex ＋ Antigravity | 读写 | high | 日常后端、数据、修 bug；AGY 也放这个项目（`target: antigravity`） |
| `sop-write-xhigh` | 同一目录 | Codex | 读写 | xhigh | 钱、权限、登录、对外消息相关的任务 |
| `sop-review` | 同一目录 | Codex | 只读 | high | PR 审查 |
| `sop-review-xhigh` | 同一目录 | Codex | 只读 | xhigh | 改动碰到敏感文件时的审查 |

项目 Key 在"编辑协作项目"弹窗里可以改（默认是项目名的小写）。Claude 所在的会话要在这个目录下打开，插件才能知道当前项目。如果界面不允许两个项目用同一个目录，可以给审查用的项目另配一个目录（比如同一仓库的另一个 git worktree）。

4. 照常使用：说"按协作流程做"或者 `/multi-agent-sop`。`CLAUDE.md` 的默认分工见上；用 Agent Mesh 时先做完自己的事，再等结果，`timeout_seconds` 不超过 45。

**要注意的**
- 协作项目是按项目配置的，每个新项目都要在面板里建一次。
- AGY 那边插件没法强制只读，规则里要求任务第一行写明只读，交回后用 `git status` 核对。
- 工作区外层不是 git 仓库、沙盒在子目录里也能正常工作，但子目录里的 `AGENTS.md` 不会被 Codex 自动读取，任务里要写明规则。
- `mesh_list_conversations` 会把同一批数据重复返回并带完整 prompt，很费上下文，规则里要求不调用。
- 可选：Agent Mesh 支持自定义 OpenAI 兼容接口。Gemini API（AI Studio）也提供 OpenAI 兼容接口，可以作为一个能自动调用的 Gemini 协作者。但它用的是 API 额度（免费层或按量付费），**不是** AI Pro 订阅的额度，限额和数据政策请自己确认。

## 6. 没有照搬的部分
- 飞书卡片、M4 / ci-mac-mini 远程机、作者个人的无障碍需求，这些都换成了"在对话里问用户"。
- 原文的"Codex 浏览器调研"保留了，但大范围、不需要登录的调研优先走 Gemini Deep Research，用的是独享额度。
- 原文 CLAUDE.md 里"做完直接合并发布、不交回确认"这一条保留了，但"花钱、删数据、对外发消息"仍然要先问，原文也是这样规定的。
