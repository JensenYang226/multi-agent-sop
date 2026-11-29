#!/usr/bin/env bash
# 一键安装：脚本放进 ~/bin，规则文件和 Skill 用软链接装好（git pull 后自动生效）。
# 用法：./install.sh            安装脚本 + Skill（不覆盖已有的全局规则文件）
#       ./install.sh --rules    同时把 CLAUDE.md / CODEX.md 链接为全局规则（会备份原文件）
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"

mkdir -p ~/bin ~/.claude/skills ~/.codex/skills
for f in "$REPO"/bin/*; do ln -sf "$f" ~/bin/"$(basename "$f")"; chmod +x "$f"; done
ln -sfn "$REPO/skills/multi-agent-sop" ~/.claude/skills/multi-agent-sop
ln -sfn "$REPO/skills/multi-agent-sop" ~/.codex/skills/multi-agent-sop

if [[ "${1:-}" == "--rules" ]]; then
  for pair in "CLAUDE.md:$HOME/.claude/CLAUDE.md" "CODEX.md:$HOME/.codex/AGENTS.md"; do
    src="$REPO/${pair%%:*}"; dst="${pair#*:}"
    if [[ -e "$dst" && ! -L "$dst" ]]; then cp "$dst" "$dst.bak.$(date +%s)"; echo "已备份 $dst"; fi
    ln -sf "$src" "$dst"
  done
fi

mkdir -p ~/.config/multi-agent-sop
[[ -e ~/.config/multi-agent-sop/routing.md ]] || cp "$REPO/routing.example.md" ~/.config/multi-agent-sop/routing.md

case ":$PATH:" in *":$HOME/bin:"*) ;; *) echo "提示：把 ~/bin 加入 PATH：echo 'export PATH=\"\$HOME/bin:\$PATH\"' >> ~/.zshrc";; esac
echo "安装完成。还需要：1) 在 gemini.google.com → 设置 → Skills 上传 gemini-skills/junshi/SKILL.md；2) 按 agy --help 改 bin/agy-ask 里的 AGY_RUN 并提交。"
