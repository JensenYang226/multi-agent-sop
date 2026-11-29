#!/usr/bin/env bash
# 把一个用过的测试沙盒恢复成初始状态（feature 分支上带"算错钱"改动，工作区干净，.collab 清空）。
# 只对本测试建的沙盒生效；其他目录一律拒绝，不会误删。旧的 .collab 会先挪到旁边的归档目录。
# 用法：tests/reset-sandbox.sh <沙盒目录>
set -euo pipefail
D="${1:-}"; [[ -d "$D/.git" ]] || { echo "用法：reset-sandbox.sh <沙盒目录>（目录里要有 .git）" >&2; exit 2; }
D="$(cd "$D" && pwd)"
. "$(dirname "$0")/sandbox-lib.sh"
is_sandbox "$D" || { echo "拒绝：$D 不像是本测试建的沙盒（没有标记，历史里也没有那条初始提交）。" >&2; exit 3; }
cd "$D"

FEAT="$(git log --all --format='%H %s' | awk '$2=="简化合计计算"{print $1; exit}')"
[[ -n "$FEAT" ]] || { echo "找不到初始的 feature 提交，无法重置。请删除目录后重新用 make-sandbox.sh 建。" >&2; exit 3; }
MAIN="$(git rev-list --max-parents=0 "$FEAT" | head -1)"

if [[ -d .collab ]] && [[ -n "$(ls -A .collab 2>/dev/null)" ]]; then
  ARC="$D.collab-archive-$(date +%Y%m%d-%H%M%S)"; mv .collab "$ARC"; echo "旧的 .collab 已归档到：$ARC"
fi
git checkout -q -f --detach "$FEAT"
for b in $(git for-each-ref --format='%(refname:short)' refs/heads); do git branch -q -D "$b" 2>/dev/null || true; done
git branch -q main "$MAIN"; git branch -q feature "$FEAT"; git checkout -q feature
git reset -q --hard "$FEAT"
git clean -fdxq -e .claude -e .DS_Store
echo "已重置：${D}（分支 feature，工作区干净）"; git status -sb | head -3
