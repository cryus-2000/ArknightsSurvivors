# 潮汐行动 · 水月赛季徽记交接

【协调】用户确认采用新版潮汐钟水母徽记，请 Claude 协调人安排界面与美术接入。此批只涉及水月主题，保留萨米、现有标题与结算布局。不要合入整条历史美术分支，请从本批提交按路径取文件。

## 素材与位置

- 本批目录内的三张同名 PNG 可直接作为 game/art/ui/contract/ 下的水月贴图源。280、88、52 为界面标称档位，纹理尺寸分别是 140×140、44×44、26×26。不要另外放大。图形区以外沿用仓库 cf55f030d 的原字标和编号。
- proof.png 上旧下新。tidewater.svg 为无编号白色矢量母版。左侧潮痕、右下断环、两端菱形指针共用一枚表盘。三档均保留主题青与合约红。小图按像素网格简化细丝和刻度。母版和预览留在交付包，游戏只接三张 PNG。
- 主页 280 档原有「潮汐」行动、TIDEWATER 和编号。不要把带编号的封面版再叠一层。88 和 52 档只显示徽记。

## 接入与复核

1. 从本提交的 art/incoming/cc_tidewater_v34_1215/ 单独取本批文件。将三张定稿放到稳定的素材源路径，调整 tools/imagegen/contract_emblem_white.py 的 deep 分支读取新源，保留 sami 原逻辑。避免重跑脚本时回写旧标。生成脚本应从独立来源读取，不能拿目标图与自身比较。
2. game/scripts/screens/contract_ui.gd 的 emblem_tex 和 emblem 按纹理像素数乘格距绘制。保持原文件名与尺寸，保留原 .import。核对 tools/imagegen/contract_emblem_white.py --check 两主题共六档 diff cells 全为 0。验证原有标识、萨米三图无差异。
3. 对照 game/scripts/screens/contract_screen.gd 验收电脑与手机合约主页，另查 --ccres=a 与 --ccres=b 的备用结算。默认 E1 结算原本没有徽记，保持原布局。按项目规则测试后向协调人报提交与截图，不发布。

交付状态为素材完成，待 Claude 接入与实机验收。
