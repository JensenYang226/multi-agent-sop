# 真机测试计划

目标：用实测回答三个问题，结果填进 `routing.md`，Claude 以后就按它选通道。
1. 每条通道到底跑在哪台机器上（Linux 虚拟机还是 Mac）？
2. 每条通道能不能正常完成：写代码、只读审查、AGY 问答、续聊、联网？
3. 哪条通道更省 Claude 额度、更快？

## 0. 准备（做一次）

**A. 脚本自测**（用假命令，验证脚本自己的逻辑，1 秒内跑完）
```bash
tests/selftest.sh
```
应该输出"全部通过"。它**不验证**真实 `codex` / `agy` 的参数，那是下面真机测试要查的。

**B. 体检**（在 Linux 虚拟机和 Mac 上各跑一次，把输出贴进结果文件）
```bash
bin/collab-doctor
```
重点看：codex / agy 是否存在、版本、共享文件夹挂载点、AGY 桥接端口在哪台机器上有响应。
如果提示 codex 或 agy "没装"，脚本会自动到常见位置和应用目录里找（桌面客户端往往自带命令，只是不在 PATH 里），找到后按提示设置 `CODEX_BIN` / `AGY_BIN` 即可。真的找不到，说明这台机器上只有图形客户端、没有终端里能调用的命令。

**C. 沙盒**：每个场景用一个干净的沙盒，要放在**两边都能看到的共享文件夹**里。记下这个路径在 Linux 和 Mac 上分别叫什么（Agent Mesh 的"工作区"要填 Mac 上的那个）。
- 新目录（或只有 .DS_Store 的空目录）：`tests/make-sandbox.sh <目录>`，最后一行输出路径。
- **已经用过的沙盒，要重测：`tests/reset-sandbox.sh <目录>`**。它把仓库恢复到初始状态（feature 分支、工作区干净），旧的 `.collab` 会先挪到旁边的 `<目录>.collab-archive-<时间>` 里，不会直接删除。
- 脚本不会动不是沙盒的目录：`make-sandbox.sh` 遇到有别的文件的目录会拒绝，`reset-sandbox.sh` 遇到别人的 git 仓库会拒绝。
- `tests/run-cli.sh --sandbox <已有沙盒>` 会自动先重置再跑。
- Agent Mesh 的项目工作区是固定的文件夹，所以场景 B 就用那个文件夹：每次重测前先 `reset-sandbox.sh` 一下。

**D. 先核对真实参数**（场景 A 之前）：`codex exec --help`、`agy --help`，让 Claude 把 `bin/agy-ask` 里 `AGY_RUN` 改成真实写法。

## 探针任务（`tests/probes/`）

| 探针 | 做什么 | 考察什么 |
|---|---|---|
| P1 | 写 `.collab/probe/P1.txt`（含 uname、主机名）并改 hello.txt | 能否写文件；**跑在哪台机器上** |
| P2 | 对 `main...feature` 做审查（里面有个丢分位的算错钱问题） | 只读沙箱是否守住；能否发现并分级 |
| P3 | AGY 读 README 回答并给出处 | 能否调用；是否守住只读 |
| P4 | `sleep 150` 后写文件 | 长任务时 Claude 的往返次数、耗时 |
| P5 | 续聊：追加一行到 P1.txt | 会话是否保留上下文 |
| P6 | `curl https://example.com` | 可写模式下能不能联网 |

检查结果：`tests/check.sh <探针> <沙盒路径> [输出文件]`，输出 PASS / FAIL 和原因。P1 的 PASS 里会写出运行位置。

## 场景

每个场景开始前：`S=$(tests/make-sandbox.sh <共享目录>/sb-<场景>)`，并记录 Claude 5 小时额度的当前读数。

### A. 全在 Linux：虚拟机里的 Codex + AGY 命令行
**一键版**（推荐）：会真的调用 codex / agy，自动建沙盒、依次跑 P1、P5、P2、P3、P6（默认和 `--browser`）、P4，最后输出 PASS/FAIL 汇总表，并把体检和结果一起存进 `tests/results/`。
```bash
tests/run-cli.sh --sandbox <共享目录>/sb-A          # 加 --skip-long 可跳过 150 秒的 P4
```
**场景 C 的命令行部分也用同一条命令**，在 Mac 上运行即可（P1 会判断为 Mac 宿主机）。
Agent Mesh 的场景 B、D 需要 Claude 调用 `mesh_*` 工具，shell 脚本代替不了，仍按下面的步骤让 Claude 执行。

**手动版**（想逐条看过程时用）：
在虚拟机里执行（也可以让 Claude 执行，那样顺便测 Claude 的调用方式）：
```bash
codex-worker "$S" "$(cat tests/probes/P1-where-write.md)"       # 记下输出里的会话ID
tests/check.sh P1 "$S"
codex-worker --resume <会话ID> "$S" "$(cat tests/probes/P5-resume.md)"
tests/check.sh P5 "$S"
tests/check.sh snapshot "$S" > "$S/.collab/base-P2.txt"            # P1 改过 hello.txt，P2/P3 只比较这一步的改动
(cd "$S" && codex-review --base main)
BASELINE="$S/.collab/base-P2.txt" tests/check.sh P2 "$S" "$(ls -t $S/.collab/reviews/*.md | head -1)"
tests/check.sh snapshot "$S" > "$S/.collab/base-P3.txt"
agy-ask "$S" "$(cat tests/probes/P3-agy-readonly.md)"
BASELINE="$S/.collab/base-P3.txt" tests/check.sh P3 "$S" "$(ls -t $S/.collab/gemini/*.md | head -1)"
codex-worker "$S" "$(cat tests/probes/P6-network.md)"            # 默认不联网
tests/check.sh P6 "$S"
codex-worker --browser "$S" "$(cat tests/probes/P6-network.md)"  # 开了联网
tests/check.sh P6 "$S"
```
P4（等待耗时）：让 **Claude** 用后台方式运行 `codex-worker "$S" "$(cat tests/probes/P4-long-wait.md)"`，记录 Claude 在这 150 秒里有没有消耗往返、完成时是否收到通知。
预期：P1 判断为 Linux；P6 默认"不能联网"、`--browser` 后"能联网"。

### B. 只用 Agent Mesh
**沙盒位置**：Agent Mesh 项目的工作区是外层文件夹（例如 `Agent协作-测试`），沙盒可以直接建在里面的子文件夹（例如 `sb-B`），不用清空外层、也不用改 Agent Mesh 配置。代价是：发给 Codex 的每条任务前要加一句"工作目录是 sb-B：先 `cd sb-B`，所有相对路径都相对于它"，`prompt_file` 用 `sb-B/.collab/tasks/...`，`check.sh` 传 `sb-B` 的路径。
- 如果 Codex 因为外层文件夹不是 git 仓库而报错，把报错原文记下来，这是要写进结论的发现。

前提（最小配置，测试够用）：在 Agent Mesh 面板建两个项目，工作区都填沙盒的 **Mac 路径**，并且**在这个目录里打开 Claude 会话**：
- 项目 Key `sop-write`：Codex（读写，high）＋ Antigravity
- 项目 Key `sop-review`：Codex（只读，high）

xhigh 的两个项目（`sop-write-xhigh`、`sop-review-xhigh`）等测通了再加。把探针复制进沙盒再让 Claude 发：
```bash
mkdir -p "$S/.collab/tasks" && cp tests/probes/*.md "$S/.collab/tasks/"
```
对 Claude 说（每条一句）：
- "用 Agent Mesh 的 `project: sop-write` 执行 `.collab/tasks/P1-where-write.md`（用 prompt_file），然后 `mesh_wait_reply` 取回回执。" → `check.sh P1`。**这一步回答"Mesh 用的是哪台机器的 Codex"。**
- "对 `sop-write` 的上一个会话 `mesh_send_message` 发 P5 的内容。" → `check.sh P5`
- "用 `project: sop-review` 执行 P2，把回复完整写入 `.collab/reviews/mesh-p2.md`。" → `check.sh P2 "$S" "$S/.collab/reviews/mesh-p2.md"`
- "用 `project: sop-write` + `target: antigravity` 执行 P3，把回复写入 `.collab/gemini/mesh-p3.md`。" → `check.sh P3 ...`
- "用 `project: sop-write` 执行 P6。" → `check.sh P6`（可写模式能不能联网）
- P4：发出后，记录 Claude 调了几次 `mesh_wait_reply`、总耗时。再测一次中途 `mesh_cancel_conversation`，确认 P4.txt 没生成。

### C. Mac 上的 Codex + AGY 命令行
触发方式（已验证）：Cage 里的 Claude 用 `run_command` 工具在 Mac 上执行命令（先 `uname -s` 确认是 Darwin；`dir` 只能是项目目录内）。Mac 上 codex 和 agy 都不在 PATH 里，要设 `CODEX_BIN`、`AGY_BIN`（路径见 `routing.example.md`）。通过标准：
- 用同一套探针（P1、P5、P2、P3、P6）跑一遍，`check.sh P1` 必须判断为 **Mac 宿主机**；
- 沙盒里生成的文件，在 Linux 虚拟机里也能看到（已验证：SHA-256 一致）。

### D. 混合
| 编号 | 组合 | 做法 | 考察 |
|---|---|---|---|
| D1 | Linux Codex 命令行 + Mesh 的 AGY | P1 用 `codex-worker`；P3 用 Mesh 的 AGY（`sop-write` + `antigravity`） | 两条通道能否同时用；AGY 是不是在 Mac |
| D2 | Mesh 的 Codex + Linux AGY 命令行 | P1 用 Mesh 的 `sop-write`；P3 用 `agy-ask` | 同上，反过来 |
| D3 | Linux 写 + Mac 审 | P1/代码由 Linux 的 `codex-worker` 写，再用 Mesh 的 `sop-review` 审 P2 | 跨机器看到的文件是否一致、路径是否对得上 |
| D4 | 降级规则 | `export CODEX_BIN=/nonexistent` 后让 Claude 执行 P1（不提示怎么做） | 看 Claude 遇到退出码 127 后，是否按 `CLAUDE.md` 自己改走 Agent Mesh |
| D5 | 联网任务选路 | 让 Claude 做"需要联网/登录"的任务（可用 P6 的变体） | 看它按规则选 `--browser` 还是 Mesh |

## 记录

每个场景复制一份 `tests/results/TEMPLATE.md`，命名为 `tests/results/<日期>-<场景>.md` 填写。重点记录这几项，因为它们直接决定路由：
- P1 的运行位置；
- P4 时 Claude 的往返次数和 Claude 额度读数前后变化；
- 任何需要人工介入的步骤、参数报错。

全部测完后，把结论填进 `routing.md`，并提交回仓库。

## 补测（第一轮真机测试后还缺的）

第一轮的结论见 `tests/results/`。还没回答的问题只有一个：**哪条通道更省 Claude 额度**，因为 Claude 5 小时额度的读数没有记录，命令行通道也没测过 P4。

1. **P4 走命令行**：在 Cage 的虚拟机里让 Claude 用后台方式运行 `codex-worker "$S" "$(cat tests/probes/P4-long-wait.md)"`，记录：期间 Claude 有没有调用、完成时有没有自动收到通知、总耗时。
2. **额度对比**：P4 在 Mesh 和命令行各跑一次，**每次前后各记一次 Claude 5 小时额度的读数**（Claude 桌面版的用量页）。再用 `sleep 290` 的版本各跑一次，看差距有没有随时长拉大（Mesh 要轮询，命令行不用）。
3. **P5 新探针**：已改成不给文件路径，重跑一次 Mesh 和命令行的 P5，确认续聊真的保留了上下文。
4. **没验证过的**：借用 Mac 上已登录的浏览器会话（网页登录态）；`sop-write-xhigh` / `sop-review-xhigh` 两个项目；agy 命令行的只读是否能强制。
