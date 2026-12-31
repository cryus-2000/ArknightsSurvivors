# 33 · 打包发布版本

> 2026-09-26。给朋友 / 测试者发可直接运行的 Windows 版本。

## 一条命令

**下面三样检查，走 `tools/ship.py` 发版时它自己跑**（12-29，docs/463、465）。有一样不过就停，不推 itch。急着发、确实要跳过：`--no-play "原因"`，原因写进日志。

| 什么时候 | 命令 | 查什么 | 大约 |
|---|---|---|---|
| 出包前 | `python tools/leak_check.py` | 同一个进程连打三局，看打完的局有没有东西留在内存里 | 1 分钟 |
| 出包前 | `python tools/autoplay_sweep.py` | 机器人用正式模式从开局打到结算，两个主题各四条结局路线。批跑和无头检查不进精英化演示、结算这些画面；脚本错误在编辑器版只打印一行，在发行版会让游戏直接退出。同一份游戏内容查过一次，发版时就不再查 | 25 分钟 |
| 出包后 | `python tools/package_walk.py <zip>` | 真的打开正式包，按键走完一局再退出；加 `--new` 走新玩家那条路 | 6 分钟 |

**不经 `ship.py`、单独出包给人试的，这三样自己跑。**

发布（对外 + 对内 + 网页，同一提交，逐个验证）：

```bash
python tools/release_all.py --ref <冻结提交>
```

`tools/release_all.py`（2026-09-30）串行做：出对外包 → `verify_encrypted_game.py` 验证 → 出对内包（`--ea`）→ 验证 →
出对外网页版 → `verify_web_build.py` 验证 → 出对内网页版（`export_web.py --ea`）→ 验证，
任一步失败就中止。产物统一收进 `build/release/final_<提交>/`：两个 zip、`web/`、`web_internal/`、汇总 `release_<提交>.json`（zip 的路径 / 大小 / sha256、
验证报告、存档目录、是否全部解锁、网页最大单文件）、各份验证报告与各次启动日志，以及对内包验证过的解压目录 `internal/`。
两个 Windows 包必须串行：导出与验证共用 `build/_export/`，验证读的是刚导出的那份打包源码。验证报告与日志按 audience 分开命名
（`encrypted_game_verification_<public|internal>_<提交>.json`、`web_verification_<public|internal>_<提交>.json`），同一提交的各份不会互相覆盖。
`--only public|internal|web|web_internal` 只出其中一份（其余不动，汇总并进同一个 `release_<提交>.json`）；`--no-web` 两个网页版都不出。

**网页版的 audience**（2026-10-01）：`export_web.py` 和 Windows 包一样往打包副本的 `data/build.json` 写 `commit / built / audience / encrypted=false / platform=web`；
`--ea` 出对内网页版（`audience = internal`、`channel = EA`）：Boss 演练开、启动即全部解锁（只在内存），与对内 Windows 包同一套 `settings.gd` 判断；不带 `--ea` 为对外网页版。
网页存档在浏览器 IndexedDB，按网站源（协议 + 域名 + 端口）隔离——**对内网页版必须放在与对外版不同的域名 / 端口下**，否则两版共用一份存档。
`tools/verify_web_build.py` 把分片拼回 `index.pck`，用 4.7.2 release 诊断模板（`encrypted_release.diagnostic_verifier`；普通 release 模板关了 `--main-pack`）在临时用户目录里加载跑探针：
`build.json` 的 audience / commit / platform、发布版开发参数屏蔽、全部解锁与演练入口和 audience 一致；对外包新存档进度为空，对内包写一次存档后文件里进度仍为空；单文件 ≤ 25 MB。

**一键启动对内测试版**（1.1.1）：仓库根目录 `启动对内测试版.bat`（进 git），双击即运行 `build/release/final_*/internal/` 里最新的一份
（按目录修改时间）；找不到就提示先跑 `python tools/release_all.py --ref main --only internal`。解压目录在 `build/` 下，不进 git。

只出一个包：

```bash
python tools/export_build.py
```

输出 `build/release/方舟幸存者_Public_Encrypted_<日期>_<提交>.zip`，解压后双击「开始游戏.bat」即可。

- 只打包**已提交**的内容（`git archive HEAD`）：其他会话在工作区里没提交的改动不会混进去。要打包新改动，先提交。
- `--ref <提交或分支>` 打指定版本；`--no-zip` 只生成目录（`build/_export/方舟幸存者/`）。

## 包的结构

默认对外包使用正式 PCK 资源与目录加密，脚本、配置、音频、美术全部封装；玩家不需要密码。默认导出缺少专用模板或密钥就中止，不回退成明文包。

```
方舟幸存者/
  开始游戏.bat
  说明.txt
  release_manifest.json
  game/ArknightsSurvivors.exe
  game/ArknightsSurvivors.pck
```

`--ea` 生成 `Internal_EA_Encrypted` 内测包；`--unencrypted` 只生成本地 `Diagnostic` 诊断包，不可作为对外发布包。构建信息显式记录 audience 和 encrypted。

## 一次性准备：加密导出模板

**12-31 起模板带引擎提速补丁**（`tools/engine/`，docs/467）。源码包、编译器已在本机时不再下载：编译器和 scons 会到 `E:/ai_project/toolchains` 里找。

使用与编辑器一致的 Godot 4.7.2 源码和私有 AES 密钥编译 Windows release 模板。执行 `python tools/prepare_encrypted_template.py`，完成后执行 `python tools/verify_encrypted_template.py` 验证正确模板能启动、普通模板不能读取加密 PCK。操作细节见 [加密交接](encrypted_release_20260928.md)。

源码、编译工具链、模板和密钥存放在当前用户 `.codex/private/ArknightsSurvivors`，不进入 Git 或发布包。加密增加直接提取资源的难度，不代表无法逆向。换机器时必须安全保管或重新生成密钥并重编模板，不能只复制普通导出模板。

**新电脑（用户名 Admin）12-26 已备好**：钥匙是在本机新生成的，和旧电脑那把不同，不影响玩家。对外模板和诊断模板都编好了，可以直接跑 `export_build.py`；Windows 普通模板也装进了 `%APPDATA%/Godot/export_templates/4.7.2.stable`（官方模板包支持只取其中一个文件，实际下 38 MB）。源码和编译器编完就删了，要重编按本节再跑一遍。验证整包要用诊断模板：`prepare_encrypted_template.py --verification-template`。

通过环境变量 `GODOT` 指定本机匹配的 Godot 编辑器路径。导出前运行项目检查，导出后检查加密标志、包内容、首次启动与实际资源读取。

## 版权与授权

包里的特效帧条是从第三方素材加工后的游戏资源（按各自许可可用于游戏发布），原始素材包（`art/third_party/`）不随包分发。致谢在游戏内「致谢」页。本作为非商业同人。

## 发布检查清单（每次发给玩家前逐条过，2026-09-26 起）

1. **名字**：`project.godot` 的 `config/name` =「方舟幸存者」（窗口标题、网页 `<title>`）；Windows 预设 `application/product_name` = Arknights Survivors；压缩包 / 文件夹 / 说明.txt 首行 =「方舟幸存者」（`export_build.py` 的 `NAME` / `README`）。
2. **存档目录固定**：`project.godot` 开 `config/use_custom_user_dir=true`、`config/custom_user_dir_name="ArknightsSurvivors"`，与显示名解耦，以后改名不再换目录。Windows 存档在 `%APPDATA%\ArknightsSurvivors`（实测 `OS.get_user_data_dir()`）；网页版存 IndexedDB（按网站域名隔离，与目录名无关）。发布说明写一句：此前版本的设置 / 存档在旧目录，更新后会恢复默认一次。
3. **初始状态**：发布版必须是图鉴未解锁、难度重置。用 release 模板导出；`tools/check_release.py`（玩法系统；`export_build.py` / `export_web.py` 导出前自动对打包源码跑，不过就中止）；用全新的浏览器配置 / 全新的 Windows 用户目录实测首次打开是未解锁状态。
4. **无数据上传 / 导出入口**（EA 小范围试玩阶段，用户 2026-09-26 定）：发布版里不得有任何网络上报，也不得有数据导出按钮。**例外（2026-10-13，docs/89）**：B站 Toy 环境里的云存档同步（把本地进度存到平台云存储，非数据上报），只在 Toy 环境启用。
5. **包体**：两个包都不带审阅用拼图、测试与工具脚本，字体按实际用字子集化（见下「包体瘦身」）；网页包由 `tools/export_web.py` 分片，脚本检查单文件 ≤25 MB（docs/22）。
6. **不擅自发布**：~~上传 / 发链接前由用户确认~~ → 2026-10-10 起按下文「一键发版」：合入 main、快检与本清单通过后由协调人跑 `tools/ship.py` 发 itch，不再逐次问；其他新渠道（首次上架、改商店页、对外发链接）仍先问用户。


## 双版本发布约定（2026-09-27，用户确认）

以后同一提交的 release 分为两个独立的包，包名与说明.txt 必须标明用途：

| 项目 | 对外版（Public） | 对内测试版（Internal） |
| --- | --- | --- |
| 初始进度 | 新存档保持正常未解锁状态，按游戏规则解锁 | 保留测试功能，不把测试解锁状态带到对外包 |
| Boss 演练 | 不显示入口，运行入口也必须拒绝进入 | 保留 Boss、形态、主控和成长选择，便于检查 |
| 常规玩法 | 正常成长、图鉴及难度解锁流程 | 与对外版使用同一套战斗、美术与数值 |
| 包名 | 包含 Public / 对外版 | 包含 Internal / 内测版 |
| 存档 | 正常玩家存档 | 与对外版隔离，演练不得污染正式进度 |

“未解锁”指首次启动的默认进度，不是每次启动清空玩家已有存档。对内版启动即「全部解锁」（1.1.1，用户 09-30 改）：难度三档、图鉴、结局线全开，与调试版同一套 `Cfg._apply_unlock_all`，只在内存、不写入存档（存档里仍是真实进度），标题右上角显示「测试版 · 已全部解锁（不写入存档）」；对外版恒不解锁。`check_release.py` 静态断言对外分支、`verify_encrypted_game.py` 在打包后实测（对内：`unlock_all` 为真、图鉴全开、写一次存档后文件里进度仍为空；对外：`unlock_all` 为假、图鉴干员页只开名册里的开局 5 人与博士，其余页全锁）。

**对内版名册（2026-10-22，用户要在对内包里测寻访）**：「全部解锁」不再包含干员名册。对内发布包（非调试版、`audience = internal`，`Cfg.internal_roster()`）新存档名册开局 10 人（10-24 用户改：开局 5 人 + `Roster.INTERNAL_START` 5 人，先锋 / 重装 / 术师 / 辅助 / 狙击 / 医疗 / 近卫 / 特种 8 个职业全覆盖：流明、斯卡蒂、归溟幽灵鲨、推进之王、乌尔比安），每份存档首次启动补齐这 5 人并发 20 张寻访凭证（`Cfg.INTERNAL_TICKETS`，`[roster] int_grant` 记已发，只发一次），寻访与局终发券照常写进存档（对内包存档目录与对外包隔离）；图鉴干员页仍全可看，难度 / 图鉴 / 结局全开、Boss 演练、对局记录不变；标题右上角改为「测试版 · 图鉴与难度全开（不写入存档）」。调试版（源码运行）的全部解锁仍包含名册（`Cfg.roster_all_open()`）。`verify_encrypted_game.py` 对内实测：名册开局 10 人且 5 名补发干员已写进存档、凭证 20 张且已写进存档（`internal_roster_start10` / `internal_roster_member` / `internal_roster_saved` / `internal_roster_tickets*`）。

EA 是开发阶段标记，不等于内测权限。不能仅凭 EA 标记向对外包开放 Boss 演练。构建信息应显式区分 Public / Internal；导出器、主页可见性和演练入口校验统一使用该标记。

交付前分别检查：两个包对应同一提交；全新存档启动；对外版无 Boss 演练入口且不能绕过进入；对内版能进入和退出演练；内测进度不会影响对外存档。未完成这些检查时，不得把已有单一 EA 包称为已符合双版本约定。

当前章节记录发布要求；现有 --ea 参数本身不能证明已经生成上述两个版本。落实构建区分后，应在交接中列出两个包的路径与验证结果。

**落实情况（2026-09-30，架构 / 部署）**：
- 演练入口按 `build.json` 的 `audience == "internal"` 放开（`settings.gd` `Cfg.can_boss_trial()`；主页入口、演练设置窗、`run/boss_trial.gd` 开局都走它）。原来按 `channel == "EA"` 判断，与本节「EA 标记不等于内测权限」不符。调试版（编辑器 / 源码运行）仍一律开放。
- 对内包存档目录改为 `%APPDATA%\ArknightsSurvivors_Internal_<短 sha>`（10-24 起带提交号，`export_build.py` 只改打包副本的 `project.godot`；此前是不带后缀的 `_Internal`），**每个新的对内包从干净存档开始，不读旧包存档**（用户 10-24）；同一个包里的进度照常保存。对外包仍是 `%APPDATA%\ArknightsSurvivors`。同一台机器两个包都装时，对内包的正常游玩不会解锁对外包的图鉴 / 难度；对内包说明.txt 写明。
- 对内包不再迁移存档（10-24 删除 `_migrate_internal_save`）：新包只读自己的 `_Internal_<sha>` 目录。`verify_encrypted_game.py` 的 `check_migration` 改为「放旧存档（开发目录 / 别的提交的 _Internal_*）启动，旧的原样不动、内容不得混进新目录」。`runs_report.py` 会找所有 `_Internal*` 目录。
- `verify_encrypted_game.py` 另起隔离的 APPDATA 放一份旧目录存档启动打包游戏：对内包必须复制成功、旧存档原样、日志有那一行，`_Internal` 已有存档时不被覆盖；对外包不得建 `_Internal` 目录。
- 本地对局记录（docs/40，2026-10-10）：对内包写 `%APPDATA%\ArknightsSurvivors_Internal\runs\runs.jsonl`（`Cfg.runs_log_enabled()`），标题页脚与设置页有「测试版：本地记录对局摘要（不上传）」提示和「打开记录文件夹」按钮，`说明.txt` 写明；对外包恒不写。`check_release.py` 第 6 项静态断言，`verify_encrypted_game.py` 实测 `runs_log_audience`。
- `verify_encrypted_game.py` 在加密包里实测：全新存档（图鉴 / 藏品 / 结局为空、难度 0）、发布版屏蔽开发参数、`can_boss_trial()` 与 audience 一致、存档目录与 audience 一致、对外包图鉴只有干员页开放、普通模板读不了加密 PCK、zip 与验证过的目录逐文件一致。


### 对外版范围澄清（2026-09-27）

对外版始终使用最新游戏内容，不是回退版本或删减玩法版本。区别只在图鉴初始解锁状态、关闭 Boss 演练，以及一结局以外路线按正常条件解锁。所有干员、怪物、Boss 行为、动画、美术、属性特效、弹幕、数值、商店、成长、倍速及其他已完成修复均与同提交的最新版保持一致。不删除其他结局的内容，只保持其初始未解锁状态。

9b2161a 的 EA 与 Public 包由同一提交构建；文件列表相同，外置美术资源完全一致。Public 不启用 EA 演练权限，初始进度已经用全新存档验证。

### 图鉴最终标准

对外新存档：干员图鉴全部开放（包括动作与技能演示）；敌人、精英、Boss、道具、藏品、结局图鉴全部初始未解锁。敌人和场景 / 掉落物在正式冒险中发现后收录，藏品获得、结局达成后收录。演练与图鉴演示不写入遭遇进度。其他游戏内容与最新提交一致；Boss 演练关闭，非一结局路线遵循正常解锁条件。


## 网页部署：阿里云 OSS + CDN（2026-10-01 骨架，未接通）

`tools/deploy_web.py`：把 `build/release/final_<提交>/web/`（对外）和 `web_internal/`（对内）传到阿里云 OSS，再刷新 CDN。
**缺省只做 dry-run**（列出对象、响应头、要刷新的地址，不连阿里云）；地域、域名由用户定了之后再接通，真上传要用户确认发布。

```bash
python tools/deploy_web.py --ref <提交>                               # dry-run
python tools/deploy_web.py --ref <提交> --apply --confirm <提交>        # 真上传（用户确认后）
```

- **工具选型：官方 Python SDK**（`alibabacloud-oss-v2` + `alibabacloud-cdn20180510`，`--apply` 时才导入）。不选 ossutil：要逐个对象设 `Content-Type` / `Cache-Control`、上传后逐个 HEAD 核对大小，SDK 一个脚本就能做完，也不用另装 exe；OSS 走 V4 签名。
- **两个源隔离存档**：网页存档在浏览器 IndexedDB，按网站源（协议 + 域名 + 端口）隔离。所以对外、对内必须是**两个不同的 CDN 域名**（可以是同一主域名下的两个子域名）；Bucket 可以共用，前缀要不同，也可以分两个 Bucket。脚本检查两边域名相同就拒绝。
- **对内包不会传错地方**：每个目标只接受 `release_all.py` 出的、`web_verification_<audience>_<提交>.json` 验证通过且 audience 与目标一致的那份。`--apply` 时缺报告或对不上直接拒绝，dry-run 只警告。
- **缓存与布局**（网页包文件名不带内容哈希，所以按提交号分目录）：

  | 对象 | Cache-Control | 说明 |
  | --- | --- | --- |
  | `<前缀>/index.html` | `no-cache` | 部署时在 `<head>` 后插入 `<base href="v/<提交>/">`，页面里的相对地址（index.js、引擎取的 index.pck / index.wasm、加载器的分片）都落到版本目录 |
  | `<前缀>/version.json` | `no-cache` | 提交号、audience、部署时间 |
  | `<前缀>/v/<提交>/*` | `public, max-age=31536000, immutable` | 其余文件；新版本是新路径，旧版本留着可以回滚（只要把 index.html 换回去） |

- **压缩**：分片 `index.pck.NN.gz` / `index.wasm.NN.gz` 本身已经是 gzip，按 `application/octet-stream` 原样存，不设 `Content-Encoding`；加载器按 1f8b 魔数自己解压，CDN 若再压缩或解压也兼容。html / js / json / txt 在 CDN 控制台开「智能压缩」（gzip + brotli），按类型生效。
- **CDN 刷新**：上传后刷新 `<域名>/<前缀>/`（目录）、`index.html`、`version.json`；版本目录是新路径，不用刷新。
- **配置**：全部走环境变量，或者写进仓库根目录的 `.deploy.env`（已在 `.gitignore`，模板是 `.deploy.env.example`）。包括 `OSS_ACCESS_KEY_ID / OSS_ACCESS_KEY_SECRET`、`DEPLOY_REGION`，以及 `DEPLOY_PUBLIC_*` / `DEPLOY_INTERNAL_*` 各自的 `BUCKET / PREFIX / DOMAIN`。AccessKey 用 RAM 子账号，只给这两个 Bucket 写权限和 CDN 刷新权限；脚本不打印、不写日志。
- **待用户决定**：地域；两个域名（是否备案、HTTPS 证书）；对内网页版要不要加访问限制（CDN URL 鉴权或 Referer 白名单，否则拿到地址就能玩全解锁版）；旧版本目录保留多久（以后可以加 OSS 生命周期规则自动清理）。
- **本地布局实测（2026-10-01，5844334）**：`--stage build/deploy_stage` 按 OSS 布局落到本地，用静态服务在内置浏览器打开 `/public/index.html` 与 `/internal/index.html`：所有请求（index.js、wasm / pck 分片、图片）都落到 `v/5844334/` 下，两版都进到标题画面；对外版菜单没有「Boss 演练」，对内版有，右上角显示「测试版 · 已全部解锁（不写入存档）」。
- **还没实测**：`--apply` 这条路径（SDK 调用写好了，没连过阿里云）；接通后先对一个测试 Bucket 跑一遍，再确认 304 / 缓存头是否符合预期。加载器取分片时带 `cache: 'no-cache'`，版本目录长缓存后每片仍会发一次条件请求，CDN 回 304，开销很小，后续可以去掉。

## itch.io（2026-10-01 预备，未上传）

**只发对外版**：Windows 加密包推到 `<ITCH_TARGET>:windows`，网页版推到 `<ITCH_TARGET>:html5`。对内版（全部解锁、演练开）不上 itch，脚本只认 audience = public 且验证通过的产物。

```bash
python tools/release_all.py --ref <提交> --only public          # 对外 Windows 包（加密）
python tools/release_all.py --ref <提交> --only web             # 对外网页版（含 verify_web_build）
python tools/deploy_itch.py --ref <提交>                        # dry-run：生成 itch 网页 zip，打印 butler 命令（不上传）
python tools/deploy_itch.py --ref <提交> --apply --confirm <提交>  # 真推（用户确认发布后）
```

- **itch 网页 zip**：`final_<提交>/方舟幸存者_itch_html5_<提交>.zip`，把 `web/` 的内容直接放在 zip 根目录（`index.html` 在根、没有外层文件夹）。脚本会检查 itch 的限制：最多 1000 个文件、单文件 ≤ 200 MB。gz 分片按「存储」放进 zip，不再二次压缩。
- **不需要 SharedArrayBuffer**：Web 导出预设是单线程模板（`variant/thread_support=false`、`ensure_cross_origin_isolation_headers=false`），不依赖 SharedArrayBuffer，也不需要 COOP / COEP 头。所以 itch 页面的「SharedArrayBuffer support」**不用勾**；勾了也能运行。2026-10-01 用 48ce675c 实测：把 itch zip 解压后，用 `tools/serve_web.py` 在内置浏览器里打开，普通托管和 `--coi`（带 COOP / COEP，`crossOriginIsolated = true`）两种都能进到主菜单（对外版：没有 Boss 演练，没有测试版角标），控制台无错误。
- **itch 页面设置**：见下面「itch 页面设置清单」（2026-10-01 用户定：itch 版必须支持移动端，「Mobile friendly」要勾）。
- **配置**：`BUTLER_API_KEY`（itch → Settings → API keys）和 `ITCH_TARGET`（`<用户名>/<游戏名>`）只放环境变量或仓库根目录的 `.deploy.env`（不进 git，模板见 `.deploy.env.example`）。密钥只传给 butler 进程，不打印。缺 butler / 密钥 / 目标时只能 dry-run；`--apply` 必须带 `--confirm <提交>`；2026-10-10 起日常发版由 `tools/ship.py` 自动调用（见「一键发版」），不再逐次问用户。
- **本地验证网页包**：`python tools/serve_web.py --dir <网页包目录> [--port 8794] [--coi]`，只监听 127.0.0.1。

### itch 页面设置清单（上传前逐项勾）

| 设置 | 选什么 | 说明 |
|---|---|---|
| Kind of project | HTML | 网页 zip 标「This file will be played in the browser」；Windows 包另作为可下载文件（`:windows` 频道） |
| Embed options → Viewport dimensions | 1280 × 720 | 桌面页面里嵌入的大小；游戏是 `canvas_items` + `expand`，别的尺寸也能铺满，不会出滚动条 |
| Mobile friendly | **勾** | 用户要求；itch 在手机上会改成全屏启动 |
| Orientation（Mobile friendly 下面） | Landscape | 游戏只按横屏设计；竖屏时页面自己会盖「请将手机横过来」提示 |
| Fullscreen button | 勾 | 桌面嵌入时给玩家一个全屏按钮 |
| Automatically start on page load | **不勾** | 保持「点一下再开始」：这一下同时算用户手势，浏览器才放出声音；自动开始时有的浏览器会静音（itch 文档也这么提醒），而且会让只是路过页面的人白下 35 MB |
| Enable scrollbars | 不勾 | 画面按窗口缩放，不需要滚动 |
| SharedArrayBuffer support | 不勾 | 单线程导出，不需要（见上） |
| 嵌入方式 | 「Embed in page」 | 也可以选「Click to launch in fullscreen」；手机上勾了 Mobile friendly 都是全屏启动 |

itch 的上传限制：zip 内最多 1000 个文件、单文件 ≤ 200 MB、解压后总共 ≤ 500 MB。48ce675c 的网页 zip 远低于这些（`deploy_itch.py` 会检查前两项）。

### 移动端（2026-10-01 用 final_48ce675c 的 itch 网页 zip 实测）

**怎么测的**：把 itch zip 解压后用 `tools/serve_web.py` 托管，在内置浏览器里用移动端模拟（Android Chrome UA + 触摸点）。模拟只在宽度 < 768 时生效，所以横屏用 740×360（812×375 不算手机）。内置浏览器面板被挡住时没有动画帧，测试时给页面注入了一个 `requestAnimationFrame` 替身；测试页面只放在本地，不进包。

| 检查项 | 结果 |
|---|---|
| 竖屏 375×812 | 盖住全屏的「请将手机横过来」提示，没有滚动条 |
| 横屏 740×360 进主菜单 | 能进，控制台无错误；画布铺满，没有滚动条 |
| 开场可以跳过 | 点一下屏幕就跳过 |
| 触屏操作 | 左半屏浮动摇杆能走、冲刺按钮能用（能看到冷却）、暂停 / 属性按钮在；升级卡片点了能选；底部提示换成了触屏版 |
| 技能按钮 | 只有带手动技能的干员才出现（测的是水月，没有手动技能，所以没有这个按钮，符合设计） |
| 首次触摸解锁声音 | **内置浏览器不拦自动播放，测不出来，要真机验证**（Android Chrome 与 iPhone Safari 各一台）。Godot 在第一次用户输入时恢复 AudioContext；itch 那边保持「点一下再开始」就多一道保险 |

**画质默认值（任务第 4 项）**：已经满足，不用改。`settings.gd` 的 `_guess_quality()` 在触摸屏、`web_android`、`web_ios` 时返回 low；网页版默认关掉泛光、水面滤镜、法线贴图，触屏再关景深；触屏设备界面整体放大 1.15。只是默认值，玩家仍可在设置里改。

**导出预设（Web）检查**：`html/canvas_resize_policy=2`（画布跟着窗口走，手机旋转、itch 全屏都对）；`html/focus_canvas_on_start=true`（键盘玩家不用先点一下画布）；`variant/thread_support=false`（单线程，不需要 SharedArrayBuffer，iOS 也能跑）；`html/experimental_virtual_keyboard=false`（游戏里没有文字输入）；`progressive_web_app/enabled=false`；`vram_texture_compression/for_mobile=false` 不影响：项目里 82 张导入贴图都是无损（`compress/mode=0`），没有用到 VRAM 压缩格式。`head_include` 里的手机脚本：竖屏盖提示；首次触摸时尝试全屏 + 锁定横屏（Android Chrome 能成，iPhone 没有元素全屏，失败会被吞掉，只靠提示）。

**内存与加载（估算，没上真机量）**：
- 下载量约 35 MiB：pck 的 gz 分片 25.7 MiB（解开 27.5 MiB）+ wasm 的 gz 分片 9.6 MiB（解开 37.7 MiB）。
- 加载器（`tools/web/loader.js`）~~逐片下载、逐片解 gzip，再拼成一整块交给引擎。拼接时解开的分片和整块同时在内存里，所以 JS 这一侧短时间要 2–3 倍原始大小，pck + wasm 合计峰值约 170 MiB~~ → 2026-10-11 起边下边解、直接写进预先分配的整块（见下「内存两步」），JS 这一侧只剩原文件大小（pck + wasm 共约 65 MiB）加流里的临时块；交给引擎后由垃圾回收释放。
- 引擎这一侧：wasm 编译后的机器码；pck 在引擎的虚拟文件系统里再存一份（27.5 MiB）；711 张 PNG 全部解码成 RGBA 约 109 MiB（再上传到 GPU）。桌面浏览器里看到稳定后的 JS 堆约 107 MB。
- 合起来，标签页峰值大约在几百 MB 量级。新款手机的浏览器标签页一般能用到 1 GB 以上，问题不大；2–3 GB 内存的老 iPhone / 低端安卓可能在加载时被系统杀掉标签页（表现是页面自己刷新或白屏），要真机看。
- **结论：现在不开渐进加载，也不改压缩方式**。分片已经 gzip 过，itch 静态托管就能用（解压在加载器里做，不依赖服务器的 Content-Encoding）。Godot 网页版不支持一边下载 pck 一边进游戏；真要渐进，得把资源拆成多个资源包、进游戏后再按需下载并 `load_resource_pack`，改动大，35 MB 不值得。~~如果真机上加载时内存不够，先做两件小事~~ → 两件小事 2026-10-11 已做（下）。

**内存两步（2026-10-11，给 2–3 GB 内存的老 iPhone 留余量；画面与同 seed 结果不变）**：
1. **加载器流式解压**（`tools/web/loader.js`，清单每片多记原始长度 `p[2]`，`export_web.py`）：每片 `DecompressionStream('gzip')` 边下边解、直接写进按原文件大小预先分配好的一块 `Uint8Array` 的对应位置，不再「收齐 gz → 解开一片 → 全部分片再拼一块」；gz 字节与解开的小块都是流里的临时块。服务器自作主张解压时（第一块不是 `1f 8b`）原样按位置写入；没有 `DecompressionStream` 的老浏览器（Safari 16.3 以前）退回纯 JS inflate（以前这种浏览器直接进不去）。
2. **敌人贴图按需加载**（只在 `OS.has_feature("web")`，`game.gd tex_deferred` / `ensure_enemy_tex`，桌面版名单为空、行为不变）：开局只预载 `WEB_EARLY_T`（180 秒）内会刷到的种类（威胁表前三档、`elite_after ≤ 180` 的精英、拟态箱、同伴骑士），中后期小怪与全部 Boss 的本体 / 帧条 / 白色剪影推迟到 `spawner.new_enemy` 第一次刷出时读（在查 `tex_*` 变体之前，所以假死 / 冲刺帧条的判定不变）。画到了还没读的敌人会打 `TEXMISS` 日志并补读（正常不该出现）；按需读时打 `TEXLAZY <名> ms=`。顺手把 `A.white_of` 的逐像素 get_pixel / set_pixel 改成按字节改（结果相同），一张 Boss 帧条族（本体 + 冲撞 @2x + 两张剪影）在网页上 31–47 毫秒。

**实测（内置浏览器，`tools/serve_web.py --coi` 托管本地测试页，测试页只在本地、不进包）**，`performance.memory.usedJSHeapSize`（含尚未回收的垃圾，`measureUserAgentSpecificMemory` 在内置浏览器里不可用）：
| 项 | 改前（492960c1） | 改后（本提交） |
|---|---|---|
| 加载器阶段 JS 堆峰值（在加载器每次读到一块时采样，减去页面起始约 80 MB 残留） | 379.9 MB（约 +300） | 276.1 MB（约 +196） |
| 到标题页后稳定 JS 堆 | 79 MB | 79 MB |
| 手机横屏 740×360、调试模板、`--balance --bot=expert` 跑到 3:05 的整页 JS 堆峰值（干净页面起始 10.5 MB） | — | 299.4 MB，结束 125.9 MB；无 `TEXMISS` |
| 同样跑到 5:20（经过 3:30 Boss 与 4:40 新种类） | — | 7 次 `TEXLAZY`（e_path / e_fractal / e_offspring / e_reaper / e_tracer / e_founder / e_nest），各 31–47 毫秒；无 `TEXMISS` |

桌面版对照（`--loadprof`，同机轮换各两局，main 6a3c8576 对本提交）：`tex_enemies` 105 / 113 → 91 / 85 毫秒，`total` 418 / 398 → 375 / 346 毫秒（按字节改剪影带来的，桌面仍全量预载）；同 seed `--trace=5` 的 TRACE 与 BALANCE 逐字节相同。

解开后的分片仍要经 `new Response(out)` 交给引擎再复制一份（引擎的 `arrayBuffer()`），这一份省不掉；剩下的大头是引擎侧（wasm 内存 + pck 虚拟文件系统副本 + 已解码贴图），真机数字仍要上机量。

**iOS Safari 的坑**（上线前用真机过一遍）：
- **声音**：AudioContext 必须在用户手势里启动；Godot 在第一次触摸时恢复，开场前那一下点击就够。手机侧边的**静音开关打开时网页声音全没**（Web Audio 走「铃声」通道），这是系统行为，不是 bug；客服口径要准备。切到后台再回来，声音偶尔不恢复，再点一下屏幕即可。
- **全屏**：iPhone 上的 Safari 不支持对页面元素全屏（只有视频能全屏），`requestFullscreen` 不存在；也不能锁定方向。所以 iPhone 只能靠 itch 的全屏启动 + 我们的「请横屏」提示；地址栏和底部工具栏会占一点高度，横屏时 Safari 一般会自动收起。iPad 支持元素全屏。「添加到主屏幕」能去掉浏览器边框，但不是必须。
- **内存**：iOS 对单个标签页的内存限制比安卓严，超了直接重载页面，没有报错。上面的估算在新机上够用，老机型（iPhone 8 / X 这一代，2–3 GB 内存）是风险点。
- **WebGL 2**：Godot 4 网页版（兼容渲染器）需要 WebGL 2，iOS 15 及以上才有；更老的系统进不去。
- **帧率**：低电量模式下 Safari 把动画帧限制在 30 帧；部分 iPhone 的高刷屏在 Safari 里也只给 60 帧。游戏逻辑按帧时间走，30 帧能玩，只是不流畅。
- **触摸手势**：网页模板给画布设了 `touch-action: none`，视口是 `user-scalable=no`，双击缩放、双指缩放、长按选字在画布上都不会触发（iOS 会无视 `user-scalable=no`，靠的是 `touch-action`）。从屏幕左边缘右滑「返回上一页」在 Safari 里拦不住，玩家贴着左边缘拖摇杆可能退出页面（itch 全屏启动时影响小一些）。

**真机还要补的**（技术侧在内置浏览器里做不到的）：首次触摸出声；iPhone Safari 能否加载完成、加载时的内存；Android Chrome 首次触摸后全屏 + 锁横屏；长时间（10 分钟以上）帧率与发热。

**真机怎么连（2026-10-01 协调人定）**：Godot 网页版启动前要求「安全上下文」（`index.js` 的 `getMissingFeatures`），只认 HTTPS 或 localhost。手机用 `http://<电脑局域网 IP>` 打开会直接报「Secure Context」缺失，进不了游戏；而且 `serve_web.py` 只监听 127.0.0.1，手机本来也连不上。所以：
- **Android**：手机开 USB 调试并连上电脑，电脑装好 Android platform-tools，先跑 `adb reverse tcp:8794 tcp:8794`，再跑 `python tools/serve_web.py --dir <网页包目录>`，然后手机 Chrome 打开 `http://localhost:8794`。走 localhost 算安全上下文，脚本不用改。
- **iPhone**：上传到 itch 的草稿页（Draft，只有自己能看），itch 自带 HTTPS，顺便把 itch 的 iframe / 全屏 / Mobile friendly 一起测了。上传要经用户确认。
- 不走的路：给 `serve_web.py` 加局域网监听加 Chrome 的「把不安全来源当安全」开关；自签证书（iPhone 要装根证书并完全信任）；内网穿透（等于临时公网发布）。

## 包体瘦身（2026-10-14，用户批准 1 / 2 / 4 项；不改画面和声音，音乐码率不动）

规则都在 `tools/release_slim.py`，`export_build.py`（Windows）与 `export_web.py`（网页）共用；`python tools/check.py` 里有一项「发行包瘦身 release_slim」（不开 Godot，约 5 秒，`--only slim` 单跑）。

1. **审阅用拼图不进包**：art/incoming 里 Codex 交付审阅用的图（contact / compare / comparison / composite / `*_qa.*` / `art_review_*` / `elite_art_*` / `run_rework_*` / `idle_pose_*` / `facing_*`，以及原来的 preview / overview / `_frames.png` / reference / `_ref.`）按 `REVIEW_ART_GLOBS` 排除：Windows 包挑要打进 pck 的 PNG 时跳过，网页包复制美术时跳过，两个导出预设的 `exclude_filter` 也写着同一组规则（只用 `*` / `?`，Godot 不认字符组）。
   **防误伤**：快检把运行时文本（`game/scripts` 的字符串字面量、`game/data` 的 JSON 键与值（`_doc` 之类说明字段除外）、场景与 project.godot）里能找到的贴图名都算「引用到」——整名、`"growth_" + id` / `tex + "_move"` 这类前后两段各自是字面量的拼法、`"op_%s_%s"` 这类格式串；被排除的图只要有一张算引用到就失败。`python tools/release_slim.py --report` 列出排除的图、引用到的图，以及「找不到引用但不是审阅图」的图（多为还没接入的 fx_ / op_ 帧条，约 0.14 MB，照旧随包）。新加规则或新交付带审阅图时跑一次。
2. **字体子集**：导出前只在打包副本里把 `fonts/ui.ttf`、`fonts/serif.ttf` 换成 fontTools 子集，仓库原字体不动；`ui_fallback.otf` 不动，`settings.gd` 挂的回退链照旧。保留的字 = `game/scripts` 的字符串与注释（注释当余量）+ `game/data` 全部 JSON 文本 + 场景 / project.godot + ASCII + 原字体里所有非汉字字符（标点、数字、符号、全角）+「田囗」（FreeType 自动微调按「田」量笔画宽度，serif.ttf 是无微调指令的 TrueType，少了它全体字形的微调都会变）。保留全部 OpenType 特性、名称表与其余表。游戏里没有玩家输入的文字，干员名、藏品名、数字都来自 JSON / 代码，导出时现扫，新加文案自动进子集。快检核对：扫描到的字原字体有的，子集里都有；原字体的非汉字字符一个不少。逐字渲染对照（FreeType，14 / 22 / 36 px，单字与 30 字连排）原字体与子集像素完全相同。
3. **测试与工具脚本不进包**：两个预设的 `exclude_filter` 都有 `tests/*`、`tools/*`（加密预设 `encrypted_release.encrypted_preset` 也补）。运行时对 `res://tests/` 的引用只有 `--op=<测试干员>`（`Character.def_path`）与 `--padsim`（`pad.gd`），都要命令行参数，发布版 `Cfg.dev_args()` 恒为空，走不到；`game/tools/` 只有 .py，本来就不进 pck。

导出时打印 `[瘦身]` 开头的行（审阅图省下的 PNG 大小、字体前后大小、pck、zip），`release_all.py` 把这些行单独转进日志（ship 的 build/ship/<提交>/ 里能看到）。

| 项 | 改前（e5227947） | 改后 |
|---|---|---|
| 网页 itch zip | 43.43 MB | 40.46 MB（−2.98） |
| 网页 pck（解开） | 35.77 MB | 32.73 MB（−3.04：审阅图 43 张 1.32、tests 0.38、字体 1.26） |
| Windows 对外 zip | 61.21 MB | 58.61 MB（−2.60） |
| Windows pck | 35.52 MB | 32.91 MB（−2.60；打包 PNG 1165 → 1122 张） |
| 字体 ui.ttf + serif.ttf（原文件 / pck 里导入后的 fontdata） | 1.64 + 1.67 / 1.36 + 1.20 MB | 0.82 + 0.87 / 0.68 + 0.62 MB |

验证（65985387）：`release_all` 四包全过（`verify_encrypted_game` 逐张读 1122 张打包 PNG、音频、JSON、图鉴；`verify_web_build`）。快检冒烟时临时给 `A.tex` / `has_override` 记录请求名（21 局冒烟 + 142 次图鉴 / 标题截图：全部干员各形态、全部敌人含攻击演示），被排除的审阅图一张都没被请求。
Godot 里用打包副本的字体与原字体渲染全部保留字（13 / 18 / 26 px，ui 与 serif）逐像素相同。网页对内版在内置浏览器跑完一局（标题、操作说明、开局指南、图鉴干员 / 敌人 / Boss / 藏品、升级卡、结算与作战记录：无缺图、无缺字方块、控制台无报错）；Windows 对内包跑完一局（对局记录写进 runs.jsonl，godot.log 无报错）。

## 包体测算：干员 @2x 原生细节（10-16，测试与验收；main f7c500f0，只量不改）

用户要走「干员 @2x 原生细节」（18 人 + 博士，§4.3 体型模板定案后每条 @2x 像素更密、颜色更多），网页 / Toy 包硬线 ≤48 MiB（docs/101 §8）。量现在三包里各类资源占比，再用 Codex 的 HD 试验样张（`.worktrees/codex-art/art/incoming/i_pilot_1015_t2/op_logos_idle_f0_c_hd@2x.png`，逻各斯待机 f0，128 画布，28 色）估算全量铺开后的增量。

### 现在网页包的构成

`final_f7c500f0` 网页包共 39.3 MiB（最大单文件 9.53 MiB，在 §包体瘦身 的单文件 ≤25 MB 内）。`index.pck` 解包按真实 gzip -9 单文件估算（和实际导出的分片 gzip 口径一致，总量 29.73 MiB 对实际分片 30.81 MiB，差距来自分片边界与 gzip 参数，量级相符）：

| 类别 | 原始 MiB | gzip MiB | 占 pck |
|---|---:|---:|---:|
| 音频·音乐 | 18.28 | 17.42 | 58.6% |
| 音频·语音 | 2.55 | 2.39 | 8.1% |
| 脚本（.gdc） | 2.02 | 2.01 | 6.8% |
| 音频·音效 | 2.22 | 1.96 | 6.6% |
| 特效贴图 | 1.42 | 1.42 | 4.8% |
| 字体 | 1.26 | 1.26 | 4.2% |
| **干员帧条·@2x** | **0.71** | **0.71** | **2.4%** |
| 怪物·@2x | 0.68 | 0.68 | 2.3% |
| 怪物·1x | 0.62 | 0.62 | 2.1% |
| **干员帧条·1x** | **0.49** | **0.49** | **1.6%** |
| 其他（数据 / 场景 / 导入表） | 1.05 | 0.47 | 1.6% |
| 贴图·其他（界面大图、审阅遗留） | 0.14 | 0.14 | 0.5% |
| 界面·图标 | 0.10 | 0.10 | 0.3% |
| 地形·景物 | 0.04 | 0.04 | 0.1% |

分类按 `.import` 里的 `source_file` 回查原始文件名前缀（`op_` / `player_` / `doctor` / `mizuki_` / `ally_` 算干员，`e_` / `boss` 算怪物）。**音频占 pck 的 73%，干员帧条合计只占 4%**——包体的大头从来不是美术帧条，是音乐（18.28 MiB 原始，已是 Ogg Vorbis 压缩后）。

### HD 样张的压缩倍率

逻各斯 HD 稿与同一动作的 C 稿（现行风格）按 Godot 实际存储格式（无损 WebP，`.ctex` 文件头核实）编码比大小：

| 口径 | C 稿 | HD 稿 | 倍率 |
|---|---:|---:|---:|
| @2x（128 画布，待机 f0 一帧） | 1094 B | 2224 B | ×2.03 |
| 1x（64 画布，由 @2x 最近邻降采样） | 826 B | 812 B | ×0.98 |

@2x 细节更密、色数从 23 涨到 28，压缩后约翻倍；1x 层按 10-15 定案走「@2x 自动缩图 + px_lint 清孤点」，不要求逐像素人工重排，压缩后和现在持平（细节在降采样时被滤掉了）。

### 18 人 + 博士全量铺开后的增量

把现在全部干员本体帧条（四组主动作 + 技能动作组，不含召唤物 / 怪物形态）先等比放进 64/128 新画布（只扩画布、线稿不变，作为「换画布但还没重画」的基线），再乘上面量出的倍率：

| 口径 | 现在（WebP 无损合计） | 换画布后 | HD 细节后 | 增量 |
|---|---:|---:|---:|---:|
| @2x | 0.434 MiB | 0.438 MiB | 0.891 MiB | **+0.457 MiB** |
| 1x | 0.149 MiB | 0.150 MiB | 0.148 MiB | −0.001 MiB |
| 合计 | 0.583 MiB | 0.588 MiB | 1.039 MiB | **+0.456 MiB** |

（与上表「干员帧条·@2x / 1x」的 pck 占比对得上：0.71 + 0.49 ≈ 1.20 MiB 原始字节，WebP 无损合计 0.58 MiB 是导入后的 `.ctex` 口径，两者统计对象一致、数值量级相符，差异来自原始 PNG 行有部分非帧条引用计入「其他」。）

只测了一个样张（逻各斯待机），没有把 18 人 × 4 动作全部出 HD 稿来实测，倍率按「这一帧的细节密度有代表性」估算，推荐在首批几人出稿后用 `tools/release_slim.py` 的实际导入产物复核一次。

### 结论

- **够**：现在网页包 39.3 MiB，离 48 MiB 硬线还有 8.7 MiB 余量；全量 HD 铺开只加约 0.46 MiB（约占余量的 5%），远不是瓶颈。
- **如果以后真的要压**，按占比排序该先压：① 音频（音乐 58.6%，码率或曲目取舍收益最大；用户 10-14 定「音乐码率不动」，这条目前不动）；② 语音 / 音效；③ 怪物 @2x 放大层（docs/101 曾提过的候选）。干员帧条无论 1x 还是 HD，占比都在个位百分比，不值得为了省包体牺牲画风。
- 分支 `test/pkg-hd`，提交见下。

## 发布待办（非阻塞，2026-09-30 预演记录）

## 发布待办（非阻塞，2026-09-30 预演记录）

1. ~~网页版 `export_web.py` 不写 `build.json` 的 commit / audience~~：2026-10-01 已补，并有 `--ea` 对内网页版与 `verify_web_build.py`（见「一条命令」）。
2. ~~Web 预设 `exclude_filter` 没排除 `tests/*`~~：2026-10-14 两个预设都排除 `tests/*`、`tools/*`（见「包体瘦身」）。
3. 打包游戏退出时有引擎自带的「2 resources still in use / ObjectDB leaked」提示，验证脚本已按已知项放行；不影响运行。
4. 加密导出只能在存有密钥与自编译模板的机器上做（`~/.codex/private/ArknightsSurvivors`）：换机器按「一次性准备」重来。

## 一键发版（2026-10-10 起）

用户定方案 A：改动合入 main、快检与发布检查通过后，协调人直接 `python tools/ship.py`——推 origin/main → release_all 出 public / web / internal 三包 → deploy_itch --apply 推 itch，不再逐次申请。任一步失败即停。`--skip-check` 跳过快检、`--no-itch` 只推代码与出包、`--dry-run` 只打印。对内包永不上 itch（deploy_itch 把关）。日志在 build/ship/<提交>/。

### 发版提速（2026-11-17）

一次完整发版（Windows 包 + itch 网页包 + Toy 包）从约 48 分钟压到 **6 分钟（缓存热）/ 15 分钟（缓存冷）**。

```
python tools/ship.py --toy          # 同一次网页导入顺带出 Toy 包（build/toy/web + 方舟幸存者_toy_<提交>.zip，只出包不上传，上传仍用 toy update）
python tools/ship.py --serial       # 退回 Windows / 网页串行出包（排查用）
ARK_NO_IMPORT_CACHE=1 python tools/ship.py ...   # 关掉导入缓存（对照用）
```

同一提交 1f8772b20、同一台机器实测（秒；新流程里 Windows 与网页并行，总耗时取较长的那条）：

| 流程 | Windows | itch 网页 | Toy | 合计 |
|---|---|---|---|---|
| 旧（串行三次导出） | 984 | 988 | 913 | **2885** |
| 新，缓存冷（素材大改 / 首次） | 472 | 893（含 Toy） | — | **893** |
| 新，缓存热（日常发版） | 282 | 362（含 Toy） | — | **362** |

做了什么（按省时大小）：

1. **导入缓存**（tools/import_cache.py）：上次导出成功后，把 `.godot/imported` 产物连同导入后的 `.import` 按「内容键」存进 `build/_import_cache/<win|web>/`（约 100–160 MB，每个变体只留一份快照）。键 = 素材字节 + 导入前 `.import` 字节 + 相对路径 + Godot 可执行文件 + project.godot 的导入相关段（`[rendering]` 等）。下次导入前键对得上的放回干净副本，Godot 只重导变了的。正确性两道核对：存的时候逐条核对 `.md5` 里的 source_md5 / dest_md5，对不上不存；放回后 Godot 自己再核对一遍，对不上就重导。用硬链接放回（同盘、几乎零耗时）。
2. **新文件首读预读**（import_cache.prewarm_tree）：git archive 新解出来的 1.4 万个文件，第一次被打开时要过实时防护扫描；Godot / 发布检查 / 字体子集都是串行读，单首读就要 124 秒。解完和导入前各用 32 个线程并行读一遍（约 6–14 秒），之后再读就快了。只读不写，不改系统设置。
3. **itch 网页包与 Toy 包共用一次导入**（export_web --toy-out，release_all --toy）：先按 itch 版导入导出，再在同一份副本上做 Toy 差异（build.json 写 lang_lock、删 l10n/、外语语音、斯卡蒂终结技原图），不重导入直接再导出一次。Toy 的源码断言、pck 路径断言、50 MB 上限照旧，toy_doctor 通过。
4. **Windows 包与网页包并行**（ship.py 缺省）：两条线各用不同的干净副本（build/_export、build/_web），各占 1 个 Godot。并行时两个编辑器进程会抢 godot_mcp 插件的 6505 端口，后起的 push_error 让导出判失败——出包副本里给 plugin.gd 加 `GODOT_MCP_DISABLE` 开关（godot_runner.disable_mcp_in_copy；addons/ 不进包，pck 不变）。用户开着编辑器时出包也不会再撞。
5. **可复现**：字体子集 / WOFF2 保存时保留原字体 head.modified（之前每次都写当前时间，字节不同，缓存命不中）；网页音频重编码按「采样 + 参数」复用上次结果（libsndfile 写 Ogg 流序号随机，build/_import_cache/audio_enc，约 20 MB）。
6. 小项：Windows 副本只解 game/ + tools/（art/、docs/ 约 560 MiB 不进包）；网页半分辨率贴图放子进程和音频步骤同时做；分片 gzip / LZMA 多进程并行（itch 与 Toy 的 index.wasm 相同，只压一次）；release_all 每步完整输出写 build/release/step_<步骤>.log。

产物等价性（tools/compare_builds.py 对比新旧两次出包）：文件清单、各文件大小、index.wasm、zip 成员清单全部一致；pck 目录逐项 md5 只差 7 项，与「旧流程自己跑两次」的差异是同一类——3 个导出场景 .scn、uid_cache.bin、3 个子集字体（新旧字体只差 head 表修改时间，字形 / 度量 / 其余表逐字节相同）。Windows 加密包大小一致（加密内容每次不同，比不了字节）。Toy zip 49.78 MB（与旧流程相差 < 1 KB）。新网页包在本地浏览器能进标题、做新手寻访、进局，控制台无报错。改一张贴图 + 改一个 .import 参数的临时提交实测：只有这两个未命中、pck 里正好这两张 ctex 变了。

## Toy 包 50 MB 线腾空间（11-19）

上一版 Toy zip（c1e0c6c65）49.78 MB，新干员放不进。实测构成（zip 内压缩后，MB）：

| 部分 | 大小 | 说明 |
|---|---|---|
| 配乐 music_*.m4a（出包，22 个文件） | 20.14 | 立体声 AAC-LC 约 37 kbps / 22 kHz，加层单声道 |
| index.NN.pck（gzip 分片） | 23.46 | 下面各行是 pck 内各目录 |
| └ art/fx（其中 pxp 7.2、_optical 0.7、@2x 1.5、@h 0.9） | 10.4 | |
| └ audio/voice（20 人 × 约 12 条，全中文） | 3.0 | |
| └ audio/sfx（QOA） | 2.7 | |
| └ 脚本（源码去整行注释） | 2.2 | |
| └ art/operators（只带 @1x） | 1.9 | |
| └ 字体（子集 + WOFF2） | 1.5 | |
| └ art/event_cg（有损 WebP） | 1.2 | |
| └ data / 怪物 / 界面 / 其他 | 2.6 | |
| index.NN.wasm（LZMA） | 6.74 | 引擎，固定 |
| index.html / js / 图标 / 载入页 | 0.6 | |

做了：
- **Toy 配乐单独档**（`export_web.py --toy-music A|B|off`，tools/web_music.py TOY_TIERS）：全部单声道（手机本来就在 web_music.js 里混成单声道播），A = 码率 ×0.75（约 −5.4 MB），B = ×0.55 且 16 kHz（约 −9.2 MB）。全单声道后不另存偏执泡影 p1 的 _mono 副本（加载器写 `window.__SY_MUS_MONO = 1`，web_music.js 直接解 p1）。`--toy-out`（共用导入）时另编一份 Toy 档到 out_toy_music/，Toy 那次导出前换进 web_music.json；itch 包配乐不变。缺省 A，等用户试听定档。
- 实测（main e257f0de6 + 本改动，A 档）：Toy zip **45.56 MB**（配乐 14.70、pck 24.28），toy_doctor 2 条已知警告。

查过、没做：
- 语音「只留战斗里播的」：代码里所有语音（entry / command / battle / skill / ult / lowhp / 羁绊）都在局内播，没有选人 / 图鉴语音，省不出来。若删部署 / 指挥台词变体（每池留 2 条）约 −0.8 MB，属内容取舍，待用户定。
- `--toy-fx-half`（tools/web_half.py，缺省关，只支持单独 --toy）：特效 @2x 不进包、电脑 Toy 也读半分辨率，约 −1.5 MB，电脑端特效变糙，待用户点头。
- 音效 Toy 降到 24 kHz：约 −0.65 MB，要试听。
- pck 改 LZMA 分片：只省 0.9 MB，手机上 JS 解 33 MB LZMA 慢且占内存，不做。
- _optical 目录是运行时光学特效（optical.gd 读），不是重复。

每名新干员在 Toy 里实际约 0.8–1 MB（@1x 帧条 0.07–0.26、特效约 0.5、语音约 0.15、音效约 0.1；网页不带 @2x），比按仓库估的 1.5–2 MB 小。6 名新干员的 @1x 帧条已在 e257f0de6 的包里（+0.73 MB）。

### 特效（pck 第二大头 10.4 MB）能安全省多少（11-19 只评估，未改）

从 Toy 包 pck 里逐个取出 ctex 的 WebP 载荷实测：

| 做法 | 估省 | 画面 | 结论 |
|---|---|---|---|
| **转平面帧条 pxp 透明像素底色清零**（2717 张）：现在每张 ctex 的 alpha=0 像素底下都带着 RGB，WebP 无损压不动；清零后重编 6.65 → 4.09 MB | **−2.6 MB** | 可见像素逐一相同；画布缺省最近邻采样（project.godot default_texture_filter=0），透明像素颜色看不到 | 推荐。做法：web_pxp_pack 写图时把 alpha=0 的 RGB 置 0，必要时 pxp 的 .import 设 process/fix_alpha_border=false（线性采样的只有前景海草、标题 logo 和几个界面 shader，不碰 fx）；改完要重导入一次 |
| 其余特效 / 干员 / 界面同样清零 | −0.4 MB | 同上 | 可顺带做 |
| `--toy-fx-half`：特效 @2x 不进包（电脑也读 @h） | −1.5 MB | 电脑端 Toy 特效变糙（与手机一样） | 要用户点头 |
| 帧条改有损 WebP | 反而 +50%～+300% | — | 像素画平色 + 透明，有损 WebP 比无损大（q90 约 4 倍、q75 约 2.8 倍），不做 |
| 低档帧条代替高档 | 0 | — | pxp 的 _gd / _up 是地面层与上层，两层都画；高低档重复只有斯卡蒂终结技（Toy 已只留半分辨率） |
| _optical 目录 0.63 MB | 0 | — | 运行时光学特效在读，不是重复 |

**已做（11-19 协调人批）**：pxp 透明底色不填（export_web.py pxp_no_alpha_border：art/fx/pxp 下 .import 设 fix_alpha_border=false，源 PNG 透明处本来就是 0）。itch 与 Toy 两个网页包都生效，可见像素不变。Toy zip 45.56 → **42.77 MB**（pck 里 art/fx 9.9 → 7.2 MiB），toy_doctor 2 条已知警告，core 通过。按每名新干员 0.8–1 MB 估，Toy 还能放约 7 名；按 1.5–2 MB 保守估约 3–4 名。

## 给用户之前，先在包里亲手走一遍（12-28）

12-28 给出去的 `6bddee142` 包，用户一玩全是问题：返回主界面游戏直接关掉、看不到萨米。补修时又查出包里点「切换主题」必定闪退（主题名的字体被瘦身剔掉了）。这几条在开发环境和快检里都看不出来，只有包里才有。

每个包都要从 zip 解压出来走完下面这些，再给链接：

1. 新存档启动 → 标题页菜单刚滑进来就点「图鉴」，第一下要进得去。
2. 图鉴各页、博士、寻访（新手十连）。
3. 出发 → 选卡点一下就生效 → 打一分钟 → 暂停 → 放弃探索 → 结算 → **返回主界面**。
4. Boss 演练进一场 → 暂停 → 回到标题。
5. **切换主题**到萨米（游戏会自己关掉再开）→ 再走一遍第 3、4 条。

做法：

- 静音、放屏幕外：带 `--audio-driver Dummy`；切换主题后重开的窗口不带这个参数，所以测试存档里音量先设成 0。
- 不动用户的鼠标和焦点。有几处弹窗读真实光标，模拟点击点不中，用按键过。
- 给用户的一律是 zip 的直接链接，不只写文件名。

剔除规则改了以后跑 `tools/check.py --only=slim`：脚本读了不进包的字体、切换主题页缺字，都会报。
