# 设计说明

## 扫描范围

只检查当前目录本身和它的直接子目录，依据是子目录下存在 `.git`（目录或文件）。这样既能覆盖普通仓库，也能覆盖 `git worktree` 和子模块；同时避免递归遍历造成的延迟。隐藏目录、裸仓库和更深层的仓库不会被列出。

脚本只读取本地状态，不执行 `git fetch`，因此 `SYNC` 反映的是最近一次 fetch 之后的结果。

## 状态采集

- 仓库有效性：`git rev-parse --git-dir` 失败则跳过该目录。
- 分支：优先 `git symbolic-ref --short HEAD`；分离 HEAD 时显示短 commit；没有提交的仓库标注 `(unborn)`。
- 上游：`@{upstream}` 未配置时 `SYNC` 显示 `-`；配置后用 `git rev-list --left-right --count HEAD...@{upstream}` 取得领先和落后数。
- 变更数：解析 `git status --porcelain=v1 -z`。`-z` 避免文件名中的空格和换行破坏解析；遇到重命名/复制记录时额外读取并丢弃旧路径。
- 冲突：未合并条目（`DD`、`AU`、`UD`、`UA`、`DU`、`AA`、`UU`）计入 `MODIFIED`，并让 `STATE` 显示 `conflict`。
- stash：`git stash list` 的行数。

## 输出

列宽在收集完所有仓库后按最长值计算，使用 `printf` 对齐，不依赖 `column` 等外部命令。最后一列不补空格，避免行尾空白。

颜色仅在标准输出是终端、`TERM` 不是 `dumb` 且未设置 `NO_COLOR` 时启用；`--no-color` 可强制关闭。

底部摘要中的 `ahead`/`behind` 是存在对应提交的仓库数量，而不是提交总数。

## 环境假设

面向 Linux/macOS 上的 Bash 4+ 和标准 GNU/BSD 工具。时间、语言和权限等环境因素不影响解析，因为只依赖 git 的机器可读输出。
