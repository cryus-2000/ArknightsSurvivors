# 规格卡 · 协作、合入与发版（现行口径，11-30）

> 来源：41 §1–§3 / §5、06、33；记忆 parallel-sessions / use-role-sessions / no-self-merge-main / own-worktree / guard-worktree-cd / no-reset-soft-squash / gd-uid-policy / no-handwritten-import-uid / merge-check-branch / merge-verify-before-ship / merge-verify-commit-sha / cloud-ci-merge / push-approval / version-bump / terse-reports / hash-after-commit / cc-means-separate-send / git-gc-disk / quota-pace / effort-cost。入口文件 AGENTS.md / CLAUDE.md 优先于本卡。测试在 [test.md](test.md)，审片在 [review.md](review.md)。

## 1. 角色

- **协调人**（兼制作人，9-29）：接需求、派活、审核、合 main、发版；不改游戏代码；先给自己的判断，产品方向由用户定。
- **工作会话**按领域分（41 §3）；领域活发【任务】给角色会话，子代理只做一次性机械活（用户 10-14）。同时干活的会话控制在额度允许内（11-03）。
- **Codex**：`codex/art` 交美术（1.5 GB 源 zip 永不合 main、不推远端）；代码改动走 `codex/<topic>` 按 106 §6。生图 / 帧条有 GCP 额度就用 GCP，不再写 Codex 单（用户 11-25）。
- 思考额度：难活用 Opus + high，max 只在用户明说时开（10-25）。

## 2. 消息

- 第一行一句完整的话，带标签【任务】【收到】【完成】【卡住】【需决定】【抄送】【协调】（41 §2）。
- **抄送要单独发**：正文写「抄 X」X 收不到。
- 汇报只报完成：分支 + 提交号 + 数字，三行以内，长内容进 docs；**提交号等 commit 结果出来再写**。
- 一律中文回复（用户 10-10）。

## 3. 工作树与分支

- 每个会话在自己的工作树 `.claude/worktrees/<名>`、自己的分支改；**主工作区只给协调人合入 / 发版，不留未提交改动**。进工作树一律 `cd X || exit 1`。
- 角色会话**不自己合 main、不推分支**：做完报分支 + 提交号。
- 整理提交只用 rebase，**禁止 `reset --soft main` 再重提**；合入前看 `git diff --stat main...<分支>`。
- 提交只含自己的改动；`.gd.uid` 随脚本同一提交；`.import` 不手写 uid。
- 一个领域同一时间一条在途分支，做完即报即合，别攒（11-26：分支太多导致合并回退）。
- 合并冲突按「冲突点清单」（如 421 §2）逐处取，**别整份取一边**；合完抽查关键数据（例：萨米 `enemies.json` 的 `tex` 必须是 `e_sami_*`，11-25 曾被整份退回水月占位）。

## 4. 合入与发版（协调人）

1. 主工作区先 `git branch --show-current` 确认在 main。
2. `git merge --no-edit <分支>`，再 `git merge-base --is-ancestor <sha> main` **前台读到**才算合入。
3. 推 `ci/<sha>` → 云端重录金样 + 真全量 → main 快进。
4. 发版合批（约 2 小时或用户要看时）：`tools/ship.py`；纯文档 / 美术可 `--skip-check`。它会自己跑连打三局查漏、整局巡检（查过同一份内容就跳过）、走一遍正式包，有一样不过就停（33）。国内包走百度云，由用户手传，汇报给本地 Windows 包完整路径。
5. **推 main / itch / 送审 Toy 要用户点头**；整合分支、ci 分支、对内包可自主（用户 10-10 起，取代自动发版）。**合入等用户说「合」**的活（特效、萨米等）不先合。
6. **版本号只由用户决定**：只在用户公布更新时 +0.1，推送不自动加（11-17）。
7. 整夜授权按当晚用户说的范围执行，推送与设计项仍等用户；醒来三行汇报。

## 5. 磁盘

- E 盘紧：**别跑 `git gc` / repack**（cruft 重打包要 30+ GB 临时空间，11-20 差点爆盘）；用 `git prune --expire=1.day.ago`；大下载、渲染、录像放 F 盘（`F:\ArknightsSurvivors_outputs`）。
- 会话 / 子代理用完即归档并删工作树；删前看 `status`，未提交的先备份。
- 分支清理记录：421（11-27 删本地分支 243 条，留底 `build/branch_tombstone_1127.txt`）。

## 6. 文档

- 规范只写在 `docs/spec/` 卡里；用户定了新口径，定的会话改对应卡那一行（写日期和出处），不在别的文档另写一份。
- 设计稿 / 实施记录开新号；做完把现行口径并进卡，记录类可删（00_index 规矩）。
- AGENTS.md / CLAUDE.md 改动要用户直接确认，不凭协调人转达改。
