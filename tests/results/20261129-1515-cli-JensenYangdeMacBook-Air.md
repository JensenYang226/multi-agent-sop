# 命令行通道自动测试　2026-11-29 15:19:15

沙盒：`/Users/jensen/Documents/Agent协作-测试/sb-C`

## 环境体检 2026-11-29 15:19:15
- 系统：Darwin 27.3.0 arm64　主机名：JensenYangdeMacBook-Air.local　用户：jensen
- 位置判断：**Mac 宿主机**
- 共享文件夹挂载点：（没发现）

### 命令
- git：/usr/bin/git　git version 2.54.0 (Apple Git-157)
- jq：/usr/bin/jq　jq-1.7.1-apple
- python3：/usr/bin/python3　Python 3.9.6
- codex：❌ 没装
- agy：❌ 没装
- claude：/Users/jensen/.local/bin/claude　2.1.326 (Claude Code)
- pbcopy：✅（gemini-relay 需要）

### 没在 PATH 里的，自动找一找（可能是桌面客户端自带的命令）
- codex → /Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex
- agy → /Applications/Gemini.app/Contents/Helpers/agy
- agy → /System/Volumes/Data/Applications/Gemini.app/Contents/Helpers/agy
- agy → /Users/jensen/.local/share/magpie-agy-cli/agy
- agentapi → /Users/jensen/.gemini/antigravity-ide/bin/agentapi
- agentapi → /Users/jensen/.gemini/antigravity/bin/agentapi
- 存在 ~/.codex（Codex 在这台机器上用过或登录过）
- 存在 ~/.gemini/antigravity（Antigravity 在这台机器上用过）
- 找到之后：export CODEX_BIN=<上面的路径>、export AGY_BIN=<路径>（写进 ~/.bashrc），再用 `<路径> --help` 确认有非交互模式。

### 登录状态
- Codex：—
- AGY：—
- GEMINI_URL：未设置（默认打开 gemini.google.com/app，可以不设）

### Agent Mesh（只能从 Claude 里看到 mesh_* 工具时才用得上）
- 插件状态目录：/Users/jensen/.agent-mesh ✅ 存在（这台机器上跑过 Agent Mesh）
- AGY 桥接端口 127.0.0.1:18765：有响应（HTTP 401），桥接服务在这台机器上

### 已安装的协作脚本
- codex-worker ✅
- codex-review ✅
- agy-ask ✅
- gemini-relay ✅

## 探针结果
| 探针 | 结果 | 内容 | 耗时 | 说明 |
|---|---|---|---|---|
| P1 | PASS | 写文件+运行位置 | 62s | P1  运行位置：Mac 宿主机（主机名 JensenYangdeMacBook-Air.local）  |
| P5 | SKIP | 续聊 | 0s | 没有拿到 P1 的会话ID |
| P2 | FAIL | 只读审查 | 66s | P2  只读审查却改动了文件： M hello.txt   |
| P3 | FAIL | AGY 只读问答 | 21s | P3  AGY 改动了文件（应只读）： M hello.txt   |
| P6 | PASS | 联网（默认，预期不能联网） | 24s | P6  不能联网（符合可写模式默认无网络的预期）：curl: (6) Could not resolve host: example.com  |
| P6 | PASS | 联网（--browser，预期能联网） | 41s | P6  能联网：HTTP/2 200   |
| P4 | SKIP | 长任务 | 0s | --skip-long |
