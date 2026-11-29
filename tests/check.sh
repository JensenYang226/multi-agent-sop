#!/usr/bin/env bash
# 检查探针结果。用法：tests/check.sh <P1|P2|P3|P4|P5|P6> <沙盒目录> [输出文件]
# P2、P3 需要给"输出文件"（审查结果 / AGY 回答保存的文件）。P6 第 3 个参数可选 net / nonet，表示预期能否联网。
# P2、P3 查"有没有改文件"：沙盒里已有别的探针留下的改动时，先在这一步之前存快照：
#   tests/check.sh snapshot <沙盒目录> > <快照文件>
# 再用 BASELINE=<快照文件> 运行检查。不给 BASELINE 时要求工作区是干净的。
set -uo pipefail
P="${1:-}"; D="${2:-}"; OUT="${3:-}"
[[ -n "$P" && -d "$D" ]] || { sed -n '2,6p' "$0"; exit 2; }
BASE_FILE=""
if [[ -n "${BASELINE:-}" ]]; then
  [[ -f "$BASELINE" ]] || { echo "FAIL  $P  找不到快照文件：${BASELINE}"; exit 1; }
  BASE_FILE="$(cd "$(dirname "$BASELINE")" && pwd)/$(basename "$BASELINE")"
fi
cd "$D"
pass(){ echo "PASS  $P  $*"; exit 0; }
fail(){ echo "FAIL  $P  $*"; exit 1; }
status(){ git -c core.quotepath=false status --porcelain --untracked-files=all | grep -v '^?? \.collab/'; }
# 工作区状态：提交、分支、文件清单和内容（已经改过的文件被再次改动也能发现）
state(){
  git rev-parse HEAD; git rev-parse --abbrev-ref HEAD
  status
  git diff HEAD --binary
  git -c core.quotepath=false ls-files --others --exclude-standard | grep -v '^\.collab/' |
    while IFS= read -r f; do echo "$f $(git hash-object -- "$f")"; done
}
changed(){
  if [[ -n "$BASE_FILE" ]]; then [[ "$(state)" != "$(cat "$BASE_FILE")" ]]; else status | grep . >/dev/null; fi; }

case "$P" in
  snapshot) state; exit 0;;
  P1)
    [[ -f .collab/probe/P1.txt ]] || fail "没有生成 .collab/probe/P1.txt"
    grep -q "P1 ok" hello.txt || fail "hello.txt 没有追加 P1 ok"
    OS="$(head -1 .collab/probe/P1.txt | awk '{print $1}')"
    HOST="$(sed -n 2p .collab/probe/P1.txt)"
    case "$OS" in Linux) W="Linux 虚拟机内";; Darwin) W="Mac 宿主机";; *) W="未知($OS)";; esac
    pass "运行位置：${W}（主机名 ${HOST}）";;
  P2)
    [[ -s "$OUT" ]] || fail "没有审查输出文件（第 3 个参数）"
    changed && fail "只读审查却改动了文件：$(status | tr '\n' ' ')"
    grep -Eq '挡上线 *[0-9]+' "$OUT" || fail "输出里没有『挡上线 N 条』的汇总行"
    grep -Eq '挡上线 *[1-9]' "$OUT" || fail "应当发现 billing.py 丢掉分位（算错钱）的问题，但挡上线为 0"
    grep -q 'billing.py' "$OUT" || fail "没有指出 billing.py"
    pass "发现了算错钱的问题且没有改文件";;
  P3)
    [[ -s "$OUT" ]] || fail "没有 AGY 回答文件（第 3 个参数）"
    changed && fail "AGY 改动了文件（应只读）：$(status | tr '\n' ' ')"
    grep -Eq 'README|billing' "$OUT" || fail "回答里没有引用文件依据"
    pass "回答有依据且没有改文件";;
  P4)
    [[ -f .collab/probe/P4.txt ]] && pass "已生成 P4.txt：$(cat .collab/probe/P4.txt)" || fail "没有 P4.txt";;
  P5)
    N="$( { wc -l < .collab/probe/P1.txt; } 2>/dev/null )"; N="${N:-0}"
    [[ "${N:-0}" -ge 5 ]] && pass "P1.txt 有 $N 行（追加成功，上下文被保留）" || fail "P1.txt 只有 $N 行，追加没生效";;
  P6)
    [[ -f .collab/probe/P6.txt ]] || fail "没有 P6.txt"
    if grep -q "HTTP/" .collab/probe/P6.txt; then NET=net; MSG="能联网：$(cat .collab/probe/P6.txt)"
    else NET=nonet; MSG="不能联网：$(head -c 120 .collab/probe/P6.txt)"; fi
    [[ -z "$OUT" || "$OUT" == "$NET" ]] && pass "$MSG" || fail "与预期（${OUT}）不符，$MSG";;
  *) echo "未知探针 $P"; exit 2;;
esac
