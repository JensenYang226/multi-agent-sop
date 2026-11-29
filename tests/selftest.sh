#!/usr/bin/env bash
# 脚本自测：用假的 codex/agy 检查调度脚本自己的逻辑（参数拼装、回执落盘、会话 ID、缺命令时的报错）。
# 不会验证真实 codex/agy 的参数是否正确——那要靠 TEST-PLAN.md 里的真机测试。
set -uo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$R/tests/stubs:$R/bin:$PATH"
export STUB_LOG="$(mktemp)"
unset CODEX_BIN AGY_BIN   # 否则会绕过假命令，调到真的 codex / agy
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

# ---- 沙盒创建与重置 ----
F="$(mktemp -d)"; echo "我的文件" > "$F/README.md"
OUT="$("$R/tests/make-sandbox.sh" "$F" 2>&1)"; RC=$?
chk "make-sandbox：拒绝在有别的文件的目录里建，且不覆盖" '[[ $RC -eq 2 && "$(cat "$F/README.md")" == "我的文件" ]]'
OUT="$("$R/tests/make-sandbox.sh" "$D" 2>&1)"; RC=$?
chk "make-sandbox：已是沙盒时提示用 reset" '[[ $RC -eq 3 && "$OUT" == *reset-sandbox* ]]'
E="$(mktemp -d)"; touch "$E/.DS_Store"
OUT="$("$R/tests/make-sandbox.sh" "$E" 2>&1)"; RC=$?
chk "make-sandbox：只有 .DS_Store 的目录视为空" '[[ $RC -eq 0 && -f "$E/billing.py" ]]'

# 用旧版脚本（没有标记文件）建一个沙盒，模拟 A / C 用脏的状态
O="$(mktemp -d)"; git -C "$R" show 42769a1:tests/make-sandbox.sh > "$O.sh"; bash "$O.sh" "$O" >/dev/null
echo "P1 ok" >> "$O/hello.txt"; mkdir -p "$O/.collab/probe"; echo x > "$O/.collab/probe/P1.txt"; echo junk > "$O/stray.txt"
echo "bad" > "$O/billing.py"; git -C "$O" checkout -q -b scratch
OUT="$("$R/tests/reset-sandbox.sh" "$O" 2>&1)"; RC=$?
chk "reset：旧版沙盒能识别并重置"       '[[ $RC -eq 0 ]]'
chk "reset：工作区干净、在 feature 分支" '[[ -z "$(git -C "$O" status --porcelain)" && "$(git -C "$O" branch --show-current)" == feature ]]'
chk "reset：hello.txt 和 billing.py 恢复" '! grep -q "P1 ok" "$O/hello.txt" && grep -q "int(" "$O/billing.py" && [[ ! -e "$O/stray.txt" ]]'
chk "reset：旧 .collab 已归档、多余分支已删" 'ls "$O".collab-archive-*/probe/P1.txt >/dev/null 2>&1 && [[ -z "$(git -C "$O" branch --list scratch)" ]]'
OUT="$("$R/tests/reset-sandbox.sh" "$F" 2>&1)"; RC=$?
chk "reset：拒绝非沙盒目录（没有 .git）"  '[[ $RC -eq 2 ]]'
git -C "$F" init -q; git -C "$F" -c user.email=a@b -c user.name=n add -A; git -C "$F" -c user.email=a@b -c user.name=n commit -qm "我自己的项目"
OUT="$("$R/tests/reset-sandbox.sh" "$F" 2>&1)"; RC=$?
chk "reset：拒绝别人的 git 仓库，文件不动" '[[ $RC -eq 3 && "$(cat "$F/README.md")" == "我的文件" ]]'
# run-cli 复用已有沙盒
RESULTS="$(mktemp -d)"   # 结果写到临时目录，不碰 tests/results 里你自己的记录
OUT="$(RESULTS_DIR="$RESULTS" "$R/tests/run-cli.sh" --skip-long --sandbox "$O" 2>&1)"
chk "run-cli：指定已有沙盒时先重置再跑"   '[[ "$OUT" == *"已重置"* && "$OUT" == *"探针结果"* ]]'
chk "run-cli：RESULTS_DIR 指定结果目录"   '[[ -n "$(ls "$RESULTS"/*-cli-*.md 2>/dev/null)" ]]'
rm -rf "$F" "$E" "$O" "$O.sh" "$O".collab-archive-* "$RESULTS"

# 回归：macOS 自带的 bash 3.2 会把紧跟在 $变量 后的中文标点当成变量名
chk "脚本里没有紧跟中文字符的裸 \$变量" 'LC_ALL=C perl -ne '\''if (/\$[A-Za-z_]\w*[\x80-\xff]/) { print STDERR "$ARGV: $_"; $bad=1 } END { exit($bad?1:0) }'\'' "$R"/bin/* "$R"/install.sh "$R"/tests/*.sh'

D3="$("$R/tests/make-sandbox.sh")"
chk "沙盒：自带 AGENTS.md 且已提交"   '[[ -f "$D3/AGENTS.md" ]] && git -C "$D3" cat-file -e main:AGENTS.md'
G="$(mktemp -d)"; echo "我的文件" > "$G/notes.md"
OUT="$("$R/tests/run-cli.sh" --skip-long --sandbox "$G" 2>&1)"; RC=$?
chk "run-cli：建沙盒失败就停下"      '[[ $RC -eq 1 && "$OUT" == *"目录不是空的"* && "$OUT" != *"探针结果"* ]]'

# 快照：前面探针留下的改动不算，快照之后的改动才算（包括再次改同一个文件、改新增文件）
mkdir -p "$D3/.collab"; echo "见 README.md:3" > "$D3/.collab/ans.txt"
echo "P1 ok" >> "$D3/hello.txt"; echo a > "$D3/new.txt"
"$R/tests/check.sh" snapshot "$D3" > "$D3/.collab/base.txt"
p3(){ OUT="$(BASELINE="$D3/.collab/base.txt" "$R/tests/check.sh" P3 "$D3" "$D3/.collab/ans.txt")"; }
p3; chk "快照：之前的改动不算在这一步" '[[ "$OUT" == PASS* ]]'
echo again >> "$D3/hello.txt"; p3
chk "快照：再次改同一个文件能发现"   '[[ "$OUT" == FAIL*"改动了文件"* ]]'
printf 'hello\nP1 ok\n' > "$D3/hello.txt"; echo b > "$D3/new.txt"; p3
chk "快照：改动未跟踪文件能发现"     '[[ "$OUT" == FAIL*"改动了文件"* ]]'
OUT="$(BASELINE=/nonexistent "$R/tests/check.sh" P3 "$D3" "$D3/.collab/ans.txt")"
chk "快照：文件丢失时判失败"         '[[ "$OUT" == FAIL*"找不到快照"* ]]'

# 换个名字放到别处，确认用的是环境变量而不是 PATH 里的同名命令（两个都可用，就不会触发全盘查找）
B="$(mktemp -d)"; cp "$R/tests/stubs/codex" "$B/my-codex"; cp "$R/tests/stubs/agy" "$B/my-agy"
OUT="$(CODEX_BIN="$B/my-codex" AGY_BIN="$B/my-agy" "$R/bin/collab-doctor" 2>&1)"
chk "doctor：识别 CODEX_BIN / AGY_BIN" '[[ "$OUT" == *"- codex：$B/my-codex"* && "$OUT" == *"- agy：$B/my-agy"* ]]'

"$R/tests/reset-sandbox.sh" "$D3" >/dev/null 2>&1; RC=$?
chk "reset：新沙盒重置后 AGENTS.md 还在" '[[ $RC -eq 0 && -f "$D3/AGENTS.md" && -z "$(git -C "$D3" status --porcelain)" ]]'

rm -rf "$D" "$D2" "$D3" "$D3".collab-archive-* "$B" "$G"
# ---- lint：bash 3.2（macOS 自带）会把『$变量名』后面紧跟的中文/全角字符当成变量名的一部分，导致 unbound variable ----
LINT="$(python3 - "$R" <<'PY'
import re, sys, glob, os
R = sys.argv[1]
files = glob.glob(R + "/bin/*") + glob.glob(R + "/tests/*.sh") + glob.glob(R + "/tests/stubs/*") + [R + "/install.sh"]
pat = re.compile(r"\$[A-Za-z_][A-Za-z0-9_]*[^\x00-\x7f]")
bad = []
for f in files:
    for i, line in enumerate(open(f, encoding="utf-8"), 1):
        if pat.search(line):
            bad.append("%s:%d" % (os.path.relpath(f, R), i))
print(" ".join(bad))
PY
)"
chk "lint：没有『$变量名』后面紧跟中文或全角字符（出错位置：${LINT:-无}）" '[[ -z "$LINT" ]]'

[[ $FAIL -eq 0 ]] && echo "全部通过" || { echo "有失败项"; exit 1; }
