# Shell 交互规则

## 禁止行为

Kimi 在执行 auto-work / fast-auto-work / manual-work 时，禁止：

1. 执行任何 Git 命令：
   - `git add` / `git commit` / `git push` / `git fetch` / `git pull`
   - `git reset` / `git checkout` / `git switch` / `git stash` / `git rebase`
   - `git tag` / `git branch` / `git merge`
2. 直接修改 `.git/` 目录下任何文件
3. 修改 `HEAD`、index、refs
4. 执行需要交互式输入的命令（如未带 `-y` 的包管理器、未指定密码的 ssh）

## 允许行为

Kimi 可以：

1. 使用 Bash 工具运行只读检查：
   - `git status` / `git diff` / `git log` / `git rev-parse`（只读）
   - `git diff-tree` / `git ls-files`（只读）
2. 使用 Bash 工具运行编译/测试命令：
   - `go build`、`go test`、`go vet`
   - `npm test`、`tsc --noEmit`
   - `pytest`
3. 读写工作区普通文件
4. 调用 `.kimi/scripts/*.sh` 进行外层编排

## 外层编排职责

- Git 事务（add / commit / push）由 `.kimi/scripts/*.sh` 或用户执行
- 任何提交前必须通过机械门禁（编译 + 测试）
- 禁止 force push
