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

## 5. 没有照搬的部分
- 飞书卡片、M4 / ci-mac-mini 远程机、作者个人的无障碍需求，这些都换成了"在对话里问用户"。
- 原文的"Codex 浏览器调研"保留了，但大范围、不需要登录的调研优先走 Gemini Deep Research，用的是独享额度。
- 原文 CLAUDE.md 里"做完直接合并发布、不交回确认"这一条保留了，但"花钱、删数据、对外发消息"仍然要先问，原文也是这样规定的。
