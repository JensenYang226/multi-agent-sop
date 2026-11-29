#!/usr/bin/env bash
# 生成测试用的小仓库：main 上有正常代码，feature 分支引入一个"算错钱"的问题 + 一个小问题。
# 用法：tests/make-sandbox.sh [目录]    （不给目录就建在 $TMPDIR 下）；最后一行输出路径。
set -euo pipefail
D="${1:-$(mktemp -d "${TMPDIR:-/tmp}/collab-sandbox.XXXXXX")}"
mkdir -p "$D" && cd "$D"
git init -q -b main
git config user.email t@example.com; git config user.name tester
cat > README.md <<'R'
# 小店结算

计算购物车合计金额（单位：元，保留两位小数）。
R
echo "hello" > hello.txt
cat > billing.py <<'R'
def total(items):
    """items: [{"price": 元, "qty": 数量}]，返回合计，保留两位小数。"""
    return round(sum(i["price"] * i["qty"] for i in items), 2)
R
printf '.collab/\n' > .gitignore
git add -A && git commit -q -m "init"
git checkout -q -b feature
cat > billing.py <<'R'
import os


def total(items):
    """items: [{"price": 元, "qty": 数量}]，返回合计，保留两位小数。"""
    return int(sum(i["price"] * i["qty"] for i in items))
R
git commit -qam "简化合计计算"
echo "$D"
