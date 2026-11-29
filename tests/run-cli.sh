#!/usr/bin/env bash
# 一键跑命令行通道的全部探针（场景 A；在 Mac 上跑就是场景 C）。会真的调用 codex / agy。
# 用法：tests/run-cli.sh [--skip-long] [--sandbox <目录>]
#   --skip-long   跳过 P4（150 秒等待测试）
#   --sandbox     指定沙盒目录（建议放共享文件夹）；不给就建在临时目录
#   环境变量 RESULTS_DIR   结果文件目录，默认 tests/results
set -uo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"; export PATH="$R/bin:$PATH"
SKIP_LONG=0; SB=""
while [[ $# -gt 0 ]]; do case "$1" in --skip-long) SKIP_LONG=1; shift;; --sandbox) SB="$2"; shift 2;; *) echo "未知参数 $1"; exit 2;; esac; done

if [[ -n "$SB" && -d "$SB/.git" ]]; then
  # 指定的目录已经是用过的沙盒：先重置再用（非沙盒目录会被 reset-sandbox.sh 拒绝）
  "$R/tests/reset-sandbox.sh" "$SB" || exit 1; S="$(cd "$SB" && pwd)"
else
  S="$("$R/tests/make-sandbox.sh" ${SB:+"$SB"})" || exit 1
fi
RES="${RESULTS_DIR:-$R/tests/results}/$(date +%Y%m%d-%H%M)-cli-$(hostname -s).md"; mkdir -p "$(dirname "$RES")"
ROWS=(); FAILS=0
LAST_SID=""

add(){ ROWS+=("| $1 | $2 | $3 | ${4}s | $5 |"); [[ "$2" == FAIL ]] && FAILS=$((FAILS+1)); }
# step <探针> <说明> <命令...>：命令的 stdout 存进 ${OUTF}，退出码 127 记为 SKIP（缺命令）
run(){ local p="$1" label="$2"; shift 2; local t0=$SECONDS
  OUTF="$S/.collab/run-$p-$RANDOM.log"; mkdir -p "$S/.collab"
  "$@" > "$OUTF" 2>&1; RC=$?; DUR=$((SECONDS-t0))
  if [[ $RC -eq 127 ]]; then add "$p" SKIP "$label" "$DUR" "$(head -c 120 "$OUTF" | tr '\n' ' ')"; return 1; fi
  return 0; }
judge(){ local p="$1" label="$2" extra="${3:-}"
  local msg; msg="$(BASELINE="$BASE_FILE" "$R/tests/check.sh" "$p" "$S" ${extra:+"$extra"} 2>&1)"; local ok=$?
  msg="${msg#* }"
  # 包装脚本自己出错时，即使产物齐全也算 FAIL
  if [[ $RC -ne 0 ]]; then ok=1; msg="包装脚本退出码 ${RC}（日志 ${OUTF##*/}）；检查结果：${msg}"; fi
  add "$p" "$([[ $ok -eq 0 ]] && echo PASS || echo FAIL)" "$label" "$DUR" "$(echo "$msg" | tr '\n' ' ' | sed 's/^ *//; s/|/\\|/g')"; }
# 只读探针开始前记下工作区状态，只比较这一步有没有改动（P1 本来就会改 hello.txt）
BASE_FILE=""
snap(){ mkdir -p "$S/.collab"; BASE_FILE="$S/.collab/baseline-$1.txt"; "$R/tests/check.sh" snapshot "$S" > "$BASE_FILE"; }

echo "沙盒：$S"; echo "结果：$RES"; echo "开始（会真的调用 codex / agy，可能要几分钟）…"

# P1 写文件 + 运行位置
if run P1 "写文件+运行位置" codex-worker "$S" "$(cat "$R/tests/probes/P1-where-write.md")"; then
  LAST_SID="$(grep -o '会话ID: [^ ]*' "$OUTF" | head -1 | awk '{print $2}')"; judge P1 "写文件+运行位置"; fi
# P5 续聊
if [[ -n "$LAST_SID" && "$LAST_SID" != "（没解析到，看"* ]]; then
  run P5 "续聊" codex-worker --resume "$LAST_SID" "$S" "$(cat "$R/tests/probes/P5-resume.md")" && judge P5 "续聊"
else add P5 SKIP "续聊" 0 "没有拿到 P1 的会话ID"; fi
# P2 只读审查
snap P2
if run P2 "只读审查" bash -c 'cd "$1" && codex-review --base main' _ "$S"; then
  REV="$(ls -t "$S"/.collab/reviews/*.md 2>/dev/null | head -1)"; judge P2 "只读审查" "$REV"; fi
# P3 AGY 只读
snap P3
if run P3 "AGY 只读问答" agy-ask "$S" "$(cat "$R/tests/probes/P3-agy-readonly.md")"; then
  ANS="$(ls -t "$S"/.collab/gemini/*.md 2>/dev/null | head -1)"; judge P3 "AGY 只读问答" "$ANS"; fi
# P6 联网：默认 / --browser
BASE_FILE=""
run P6 "联网（默认）" codex-worker "$S" "$(cat "$R/tests/probes/P6-network.md")" && judge P6 "联网（默认，预期不能联网）" nonet
rm -f "$S/.collab/probe/P6.txt"
run P6 "联网（--browser）" codex-worker --browser "$S" "$(cat "$R/tests/probes/P6-network.md")" && judge P6 "联网（--browser，预期能联网）" net
# P4 等待
if [[ $SKIP_LONG -eq 0 ]]; then run P4 "长任务 150 秒" codex-worker "$S" "$(cat "$R/tests/probes/P4-long-wait.md")" && judge P4 "长任务 150 秒"
else add P4 SKIP "长任务" 0 "--skip-long"; fi

{
  echo "# 命令行通道自动测试　$(date '+%F %T')"; echo; echo "沙盒：\`$S\`"; echo
  "$R/bin/collab-doctor"; echo
  echo "## 探针结果"; echo "| 探针 | 结果 | 内容 | 耗时 | 说明 |"; echo "|---|---|---|---|---|"; printf '%s\n' "${ROWS[@]}"
} > "$RES"
echo; sed -n '/## 探针结果/,$p' "$RES"; echo; echo "完整结果（含体检）：$RES"
[[ $FAILS -eq 0 ]] && echo "没有 FAIL" || { echo "有 $FAILS 项 FAIL"; exit 1; }
