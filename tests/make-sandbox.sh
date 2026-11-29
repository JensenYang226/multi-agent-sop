#!/usr/bin/env bash
# 生成测试用的小仓库：main 上有正常代码，feature 分支引入一个"算错钱"的问题 + 一个小问题。
# 用法：tests/make-sandbox.sh [目录]    （不给目录就建在 $TMPDIR 下）；最后一行输出路径。
set -euo pipefail
R="$(cd "$(dirname "$0")/.." && pwd)"
D="${1:-$(mktemp -d "${TMPDIR:-/tmp}/collab-sandbox.XXXXXX")}"
. "$(dirname "$0")/sandbox-lib.sh"
if [[ -d "$D" && -n "$(foreign_entries "$D")" ]]; then
  if is_sandbox "$D"; then
    echo "这个目录已经是测试沙盒了：$D" >&2
    echo "要从头再测，请先重置：tests/reset-sandbox.sh \"$D\"" >&2; exit 3
  fi
  echo "目录不是空的，不会覆盖里面的文件：$D" >&2
  echo "里面有：$(foreign_entries "$D" | head -8 | tr '\n' ' ')" >&2
  echo "请换一个空目录，或先自己清理。" >&2; exit 2
fi
mkdir -p "$D" && cd "$D"
git init -q -b main
git config user.email t@example.com; git config user.name tester
cat > README.md <<'R'
# 小店结算

计算购物车合计金额（单位：元，保留两位小数）。
R
echo "hello" > hello.txt
echo "此目录是多 Agent 协作流程的测试沙盒，可由 tests/reset-sandbox.sh 重置" > .sop-sandbox
cat > billing.py <<'R'
def total(items):
    """items: [{"price": 元, "qty": 数量}]，返回合计，保留两位小数。"""
    return round(sum(i["price"] * i["qty"] for i in items), 2)
R
printf '.collab/\n' > .gitignore
cp "$R/CODEX.md" AGENTS.md   # 沙盒自带审查和回执规则，不用去别的沙盒里找
git add -A && git commit -q -m "init"
git checkout -q -b feature
cat > billing.py <<'R'
import os


def total(items):
    """items: [{"price": 元, "qty": 数量}]，返回合计，保留两位小数。"""
    return int(sum(i["price"] * i["qty"] for i in items))
R
git commit -qam "简化合计计算"
pwd   # 输出绝对路径
