#!/usr/bin/env bash
# 脚本自测：用假的 codex/agy 检查调度脚本自己的逻辑（参数拼装、回执落盘、会话 ID、缺命令时的报错）。
# 不会验证真实 codex/agy 的参数是否正确——那要靠 TEST-PLAN.md 里的真机测试。
set -uo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$R/tests/stubs:$R/bin:$PATH"
export STUB_LOG="$(mktemp)"
FAIL=0
ok(){ echo "ok    $1"; }
ng(){ echo "FAIL  $1"; FAIL=1; }
chk(){ if eval "$2"; then ok "$1"; else ng "$1"; fi; }

D="$("$R/tests/make-sandbox.sh")"
cd "$D"

OUT="$(codex-worker "$D" "任务A" 2>&1)"
chk "worker：输出会话ID"           '[[ "$OUT" == *"会话ID: stub-thread-1"* ]]'
chk "worker：默认 high + workspace-write" 'grep -q "model_reasoning_effort=\"high\"" "$STUB_LOG" && grep -q -- "-s workspace-write" "$STUB_LOG"'
chk "worker：回执文件落盘"         '[[ -n "$(ls .collab/reports/*.md 2>/dev/null)" ]]'

: > "$STUB_LOG"; codex-worker --deep "$D" "任务B" >/dev/null 2>&1
chk "worker：--deep 用 xhigh"      'grep -q "xhigh" "$STUB_LOG"'

: > "$STUB_LOG"; codex-worker --browser "$D" "任务C" >/dev/null 2>&1
chk "worker：--browser 开网络且任务带 [browser]" 'grep -q "network_access=true" "$STUB_LOG" && grep -q "\[browser\]" "$STUB_LOG"'

: > "$STUB_LOG"; OUT="$(codex-worker --resume stub-thread-1 "$D" "追加" 2>&1)"
chk "worker：--resume 走 resume 子命令" 'grep -q "resume stub-thread-1" "$STUB_LOG"'

: > "$STUB_LOG"; OUT="$(codex-review --base main 2>&1)"
chk "review：只读沙箱"             'grep -q -- "-s read-only" "$STUB_LOG"'
chk "review：改动碰到 billing（金额）文件自动 xhigh" 'grep -q "xhigh" "$STUB_LOG"'
git checkout -q -b plain main && echo doc > notes.md && git add -A && git commit -qm n
: > "$STUB_LOG"; codex-review --base main >/dev/null 2>&1
chk "review：改动不含敏感文件用 high" 'grep -q "model_reasoning_effort=\"high\"" "$STUB_LOG" && ! grep -q xhigh "$STUB_LOG"'
git checkout -q feature
chk "review：输出挡上线汇总"       '[[ "$OUT" == *"挡上线 1"* ]]'
OUT="$(codex-review --round 2 --base main 2>&1)"
chk "review：第二轮仍有挡上线时提示交给用户" '[[ "$OUT" == *"交给用户决定"* ]]'

git checkout -q -b sens && echo x > auth_token.py && git add -A && git commit -qm s
: > "$STUB_LOG"; codex-review --base main >/dev/null 2>&1
chk "review：碰到敏感文件自动 xhigh" 'grep -q "xhigh" "$STUB_LOG"'

OUT="$(agy-ask --copy "$D" "问题" 2>&1)"; RC=$?
chk "agy-ask：能调用并保存回答"   '[[ $RC -eq 0 && "$OUT" == *"README.md"* ]]'

OUT="$(CODEX_BIN=/nonexistent codex-worker "$D" "x" 2>&1)"; RC=$?
chk "缺 Codex：退出码 127 并给出提示" '[[ $RC -eq 127 && "$OUT" == *"找不到 Codex"* ]]'
OUT="$(AGY_BIN=/nonexistent agy-ask "$D" "x" 2>&1)"; RC=$?
chk "缺 AGY：退出码 127 并给出提示"   '[[ $RC -eq 127 && "$OUT" == *"找不到 AGY"* ]]'

bash "$R/tests/check.sh" P2 "$D" "$(ls -t .collab/reviews/*.md | head -1)" >/dev/null 2>&1; true
D2="$("$R/tests/make-sandbox.sh")"; mkdir -p "$D2/.collab/probe"
printf 'Linux x86_64\nvm1\nroot\n/x\n' > "$D2/.collab/probe/P1.txt"; echo "P1 ok" >> "$D2/hello.txt"
OUT="$("$R/tests/check.sh" P1 "$D2")"
chk "check P1：能判断 Linux"       '[[ "$OUT" == PASS*"Linux 虚拟机内"* ]]'
printf 'Darwin arm64\nmac\njensen\n/x\n' > "$D2/.collab/probe/P1.txt"
OUT="$("$R/tests/check.sh" P1 "$D2")"
chk "check P1：能判断 Mac"         '[[ "$OUT" == PASS*"Mac 宿主机"* ]]'
mkdir -p "$D2/.collab"; echo "见 README.md:3" > "$D2/.collab/ans.txt"; OUT="$("$R/tests/check.sh" P3 "$D2" "$D2/.collab/ans.txt")"
git -C "$D2" checkout -q hello.txt 2>/dev/null; git -C "$D2" stash -q -u 2>/dev/null; mkdir -p "$D2/.collab"; echo "见 README.md:3" > "$D2/.collab/ans.txt"; OUT="$("$R/tests/check.sh" P3 "$D2" "$D2/.collab/ans.txt")"
chk "check P3：干净仓库通过"       '[[ "$OUT" == PASS* ]]'
echo oops > "$D2/billing.py"
mkdir -p "$D2/.collab"; echo "见 README.md:3" > "$D2/.collab/ans.txt"; OUT="$("$R/tests/check.sh" P3 "$D2" "$D2/.collab/ans.txt")"
chk "check P3：改了文件会判失败"   '[[ "$OUT" == FAIL*"改动了文件"* ]]'

rm -rf "$D" "$D2"
[[ $FAIL -eq 0 ]] && echo "全部通过" || { echo "有失败项"; exit 1; }
