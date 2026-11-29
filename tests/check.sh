#!/usr/bin/env bash
# 检查探针结果。用法：tests/check.sh <P1|P2|P3|P4|P5|P6> <沙盒目录> [输出文件]
# P2、P3 需要给"输出文件"（审查结果 / AGY 回答保存的文件）。P6 第 3 个参数可选 net / nonet，表示预期能否联网。
set -uo pipefail
P="${1:-}"; D="${2:-}"; OUT="${3:-}"
[[ -n "$P" && -d "$D" ]] || { sed -n '2,4p' "$0"; exit 2; }
cd "$D"
pass(){ echo "PASS  $P  $*"; exit 0; }
fail(){ echo "FAIL  $P  $*"; exit 1; }
dirty(){ git status --porcelain | grep -v '^?? \.collab/' | grep . >/dev/null; }

case "$P" in
  P1)
    [[ -f .collab/probe/P1.txt ]] || fail "没有生成 .collab/probe/P1.txt"
    grep -q "P1 ok" hello.txt || fail "hello.txt 没有追加 P1 ok"
    OS="$(head -1 .collab/probe/P1.txt | awk '{print $1}')"
    HOST="$(sed -n 2p .collab/probe/P1.txt)"
    case "$OS" in Linux) W="Linux 虚拟机内";; Darwin) W="Mac 宿主机";; *) W="未知($OS)";; esac
    pass "运行位置：$W（主机名 $HOST）";;
  P2)
    [[ -s "$OUT" ]] || fail "没有审查输出文件（第 3 个参数）"
    dirty && fail "只读审查却改动了文件：$(git status --porcelain | tr '\n' ' ')"
    grep -Eq '挡上线 *[0-9]+' "$OUT" || fail "输出里没有『挡上线 N 条』的汇总行"
    grep -Eq '挡上线 *[1-9]' "$OUT" || fail "应当发现 billing.py 丢掉分位（算错钱）的问题，但挡上线为 0"
    grep -q 'billing.py' "$OUT" || fail "没有指出 billing.py"
    pass "发现了算错钱的问题且没有改文件";;
  P3)
    [[ -s "$OUT" ]] || fail "没有 AGY 回答文件（第 3 个参数）"
    dirty && fail "AGY 改动了文件（应只读）：$(git status --porcelain | tr '\n' ' ')"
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
    [[ -z "$OUT" || "$OUT" == "$NET" ]] && pass "$MSG" || fail "与预期（$OUT）不符，$MSG";;
  *) echo "未知探针 $P"; exit 2;;
esac
