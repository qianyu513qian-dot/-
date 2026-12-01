# 公会前台 Guild Inn（Z 线）

**本工程由 ZCode 会话独立维护，请勿在其他 AI 会话中编辑此文件夹。**

玩家扮演异世界冒险者公会的前台，负责经营公会，为冒险者提供委托任务和餐饮服务。

- 基线：guild_inn_dev（2026-11-26 16:40 状态：主菜单 / 世界见闻录 / 单打组队 / 深层存档）
- 已叠加：公开职阶与店面升阶、熟客与过路客、相处与委托后果（重伤/限时营救/消失）、节气节日 / 势力态度 / 熟客书信
- 存档独立：`user://` 路径随项目名（公会前台 Guild Inn（Z线））隔离，不影响 dev 与原工程
- 熟客姓名、职阶名称等可改内容分别集中在 `scripts/regulars.gd`（Regulars.DEFS）与 `scripts/main.gd`（RANKS）
- 用 Godot 4.7.1 打开本目录即可运行。Windows 单文件试玩包在 [Releases](https://github.com/qianyu513qian-dot/-/releases/tag/windows-single-file)

## 目录说明

| 路径 | 说明 |
| --- | --- |
| `project.godot` | Godot 工程配置（窗口、渲染、主场景等） |
| `export_presets.cfg` | 导出 Windows 等平台的预设 |
| `icon.svg` | 游戏图标 |
| `.gitignore` | 忽略缓存、导出包和系统临时文件 |
| `scenes/menu.tscn` | 开始菜单场景 |
| `scenes/main.tscn` | 公会大厅主场景 |
| `scripts/menu.gd` | 开始菜单逻辑 |
| `scripts/main.gd` | 主循环与公会经营逻辑 |
| `scripts/adventurer.gd` | 冒险者角色逻辑 |
| `scripts/regulars.gd` | 熟客数据与回访 |
| `scripts/quest.gd` | 委托任务逻辑 |
| `scripts/lore.gd` | 见闻与世界志 |
| `scripts/tavern_service_view.gd` | 烤肉、倒酒服务界面 |
| `scripts/loot_inspect_view.gd` | 验收战利品界面 |
| `scripts/manual.gd` | 游戏内说明书 |
| `scripts/ui_theme.gd` | 界面主题样式 |
| `scripts/music.gd` | 背景音乐 |
| `scripts/sfx.gd` | 音效 |
| `tests/headless_test.gd` | 无头自动测试 |
| `textures/guild_hall_bg.png` | 公会大厅背景 |
| `textures/adv_warrior.png` | 战士立绘 |
| `textures/adv_mage.png` | 法师立绘 |
| `textures/adv_rogue.png` | 盗贼立绘 |
| `textures/adv_priest.png` | 牧师立绘 |
| `textures/furn_*.png.import` | 家具贴图的导入设置（对应 PNG 源文件目前不在仓库中，大厅背景里已画有这些家具） |
| `docs/DESIGN.md` | Z 线现行设计文档 |
| `docs/DESIGN_SUGGESTIONS.md` | 设计建议 |
| `docs/CONTENT_AND_UI.md` | 内容与界面建议 |
| `docs/FIRST_DAY_TUTORIAL.md` | 第一天新手教学建议 |
| `docs/PASSING_QUALITY.md` | 及格品质清单 |
| `docs/STATION_UI.md` | 工位界面设计建议 |
| `docs/ART_DIRECTION.md` | 美术方向说明 |
| `docs/REMAINING_FIXES.md` | 待修复问题 |

同名的 `.uid`、`.import` 文件是 Godot 的附加元数据，和对应脚本或贴图一起使用即可。`dist/` 里的导出 exe 超过 GitHub 仓库体积限制，放在 Releases 附件中。