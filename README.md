# git-repos-status

列出当前目录及一级子目录中每个 git 仓库的分支、与上游的领先/落后提交数、暂存/未暂存/未跟踪文件数、stash 数量和整体状态。

## 用法

在要查看的目录中运行：

```bash
~/project/git-repos-status/git-repos-status.sh
```

脚本扫描的是运行时的工作目录，而不是脚本所在目录。

```text
$ git-repos-status.sh
Repositories in /home/user/project

REPOSITORY      BRANCH  SYNC    STAGED  MODIFIED  UNTRACKED  STASH  STATE
---------------------------------------------------------------------------
api             main    ↑2 ↓0        0         1          3      1  dirty
web             main    ↑0 ↓0        0         0          0      0  clean

2 repositories · 1 clean · 1 dirty · 1 ahead
```

选项：

- `--no-color`：关闭颜色；管道输出时默认自动关闭。
- `-h`, `--help`：显示帮助。

`SYNC` 为 `-` 表示没有配置上游分支。`STATE` 为 `conflict` 表示存在未解决的合并冲突。

## 环境要求

- Bash 4 或更新版本
- Git

## Copyright

Copyright (c) 2026
