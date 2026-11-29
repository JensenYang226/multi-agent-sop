# 沙盒公共函数（被 make-sandbox.sh / reset-sandbox.sh 引用）
# 判断目录是不是本测试建的沙盒：有标记文件，或提交历史里有那条"简化合计计算"
is_sandbox() {
  [[ -f "$1/.sop-sandbox" ]] && return 0
  git -C "$1" log --all --format=%s 2>/dev/null | grep -qx '简化合计计算'
}
# 目录里除了 .DS_Store / .claude 以外还有没有别的东西
foreign_entries() { ls -A "$1" 2>/dev/null | grep -v -x -e .DS_Store -e .claude || true; }
