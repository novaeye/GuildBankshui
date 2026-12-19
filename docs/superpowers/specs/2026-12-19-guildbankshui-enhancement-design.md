# GuildBankshui 功能增强设计（2026-12-19）

## 背景与目标

当前工程是一个面向 Turtle WoW 1.12.1 客户端的公会银行插件，以 Bagshui 风格显示物品。当前版本仅有英文界面；日志查看只能跳回 Turtle 原生窗口；没有 pfUI 风格适配；本地目录尚未关联 Git 仓库。

本次增强包含四项：

1. 游戏内全部可见文本中文化（README/CHANGELOG 等开发文档保持英文）。
2. 在插件窗口内查看公会银行物品日志和金币日志。
3. 安装 pfUI 时自动应用 pfUI 风格，未安装时保持原 Bagshui 风格。
4. 本地目录初始化为 Git 仓库，关联 `https://github.com/novaeye/GuildBankshui`，验证后主动提交推送。

不在范围内：持久化日志历史、改版物品分类规则本身、重写出售/购买标签功能、中文化开发文档。

## 已确认决策

- 方案选择：主窗口内嵌日志视图（物品网格与日志区互斥），而不是独立日志窗口。
- 中文化范围：游戏内全部可见文本；分类与提示语归并到独立模块；开发文档保持英文。
- pfUI：自动检测，提供 `/gbshui skin auto|bagshui` 开关，默认 `auto`。
- Git：本地 `git init`，`origin` 指向 novaeye 仓库，保留本地文件并恢复远程独有文件；验证后主动推送。若远程 `main` 分叉，先报告差异，用户再次确认后才用 `--force-with-lease` 覆盖，不做无条件强推。

## 关键事实依据

来自用户提供的 MPQ 提取文件 `Turtle_GuildBankUI.lua`：

- `GuildBank.log = {}`，`GuildBank.moneyLog = {}`（162-163 行）。
- 打开银行时 `TabItems` 收齐后自动调用 `GuildBank:GetTabLog(1)`（768 行），`TabLog` 收齐后调用 `GuildBank:GetMoneyLog()`（800 行）；`MoneyLog:end` 标记 `GuildBank.ready = true`（816 行）。插件不需要额外发包请求日志。
- `GuildBank:AppendLog(tab, line)`（1944-1974 行）解析 `时间;玩家;动作码;物品ID;名称;品质;数量;随机属性;附魔` 并追加到 `GuildBank.log[tab]`。
- `GuildBank:AppendMoneyLog(line)`（1976-1992 行）解析 `时间;玩家;动作码;金额` 并追加到 `GuildBank.moneyLog`。
- 动作码（4-11 行）：物品 `0=取出, 1=存入, 7=销毁`；金币 `2=解锁银行, 6=解锁标签(银行金币), 3=解锁标签(个人金币), 4=提取金币, 5=存入金币`。
- 新增实时记录通过 `GTabLog:` / `GMoneyLog:` 消息（637-662 行）调用同样的 `Append*` 函数。
- `GuildBank:Reset()`（1016-1040 行）在每次打开银行时清空日志，因此日志是本次会话数据，不跨会话保存。
- 原生日志控件 `GuildBankFrameLog` / `GuildBankFrameMoneyLog` 是 `ScrollingMessageFrame`，模板 `GuildBankFrameLogTemplate` 支持鼠标滚轮和物品链接（模板 XML 105-121 行）。

pfUI 集成依据（本地 `Interface/AddOns/pfUI`）：

- `pfUI.api.CreateBackdrop(f, inset, legacy, transp)`、`CreateBackdropShadow(f)`、`SkinButton(b)`、`SkinScrollbar(f)`、`GetBorderSize()`、`GetPerfectPixel()`、`GetStringColor(str)`、`CreateFontString(f, key, layer, size, flags, font)`。
- 检测方式：`IsAddOnLoaded("pfUI") and pfUI and pfUI.api and pfUI.api.CreateBackdrop`；配置来自 `pfUI.env.C or pfUI_config`。
- 第三方插件普遍用 `pfui_skinned` 标记避免重复皮肤。

中文化依据：本地 `Bagshui/Locale/zhCN.lua` 提供中文物品类型/子类（22-29 行）、名称/提示标识符（517-563 行）和类别/组名（570-615 行），可复用其译名。

## 架构与文件变更

| 文件 | 变更 |
| --- | --- |
| `Locale.lua`（新增） | `GuildBankshuiLocale.L` 中文文案表；`Normalize(entry)` 把 zhCN 物品类型、名称、提示文字映射成现有 `Categories.lua` 规则使用的英文键；`Classify`/`GroupNames` 返回中文名。 |
| `Skin.lua`（新增） | `GuildBankshuiSkin` 提供 `Enabled()`、`ApplyFrame(f)`、`ApplyButton(b)`、`ApplyEditBox(e)`、`ApplyScrollFrame(s)`、`Font()`、`Colors()`；检测 pfUI，否则空实现。 |
| `Categories.lua` | 调用 `Locale.Normalize()` 后再分类；组名通过 `Locale` 取中文；英文客户端走无变化路径。 |
| `GuildBankshui.lua` | 新增 `view`（`items`/`itemLog`/`moneyLog`）、日志面板、日志刷新钩子、中文文案与皮肤调用；新增 `/gbshui log`、`/gbshui skin`。 |
| `GuildBankshui.toc` | 加载 `Locale.lua`、`Skin.lua`；版本升 `1.1.0`；游戏内 Notes 改中文；X-Website 改为 novaeye 仓库。 |
| `CHANGELOG.md` | 追加英文 1.1.0 条目。 |
| `tools/test.lua` 等 | 从远程恢复；新增中文化归一化、日志格式化、皮肤检测的离线检查。 |

`Layout.lua` 保持不变；日志区不参与物品布局计算。

## 详细需求

### 中文化

- 窗口标题：`公会银行` + 灰色公会名。
- 搜索占位符：`搜索`（`SEARCH` 常量若已存在可优先使用）。
- 按钮/提示：全部标签、物品日志、金币日志、回到原始窗口、存款、取款、探索/说明等；提示含操作说明（右键取出、Shift 链接/拆分、Ctrl 预览等）。
- 错误/状态：标签已锁定、物品加载中、银行数据加载中、暂无日志、未知物品、命令帮助与聊天反馈。
- 分类组名用 Bagshui zhCN 译名：`爆炸物`、`背包`、`坐骑/伙伴`、`垃圾`、`未分类`、`空槽`、`食物`、`饮料`、`生命值`、`法力值`、`药水/符文`、`增益`、`配方`、`商品`、`装备后绑定`、`装备`、`弹药`、`任务物品`、`钥匙` 等。
- `Normalize()` 只生成用于分类的副本：不改动 `entry.name`/`entry.tooltip` 的显示值，也不影响英文客户端。

### 日志视图

- 顶部工具栏新增两个按钮：`物品日志`、`金币日志`；再点一次或点物品格区域回到 `items`。
- 斜杠命令 `/gbshui log items|item|money` 切换同一视图；不带参数打印当前视图。
- 物品日志：底部标签按钮选择单个标签；`全部标签` 按钮合并所有标签的日志并按时间倒序显示。
- 金币日志：底部标签按钮仍显示但置灰不可选（与 Turtle 原生行为一致）。
- 每行格式：
  - 物品：`时间  玩家  动作  [物品链接] x数量`，物品链接带品质颜色和可点击超链接；名称为 nil 时用 `UNKNOWN` 的中文「未知物品」，品质默认 1。
  - 金币：`时间  玩家  动作  N金 N银 N铜`，金/银/铜分别用 `|cffd7b845`、`|cff979697`、`|cffa05a39`，零值不显示；纯数字金额按 100 铜=1 银、100 银=1 金换算。
  - 时间用 `date("%Y-%m-%d %H:%M", line.stamp)`。
- 空日志显示 `暂无日志`；数据尚未到达显示 `银行日志加载中...`。
- 用 `ScrollingMessageFrame` 承载日志（优先继承 `GuildBankFrameLogTemplate`，失败则 Lua 自建），保留滚轮和超链接点击。
- 数据刷新：包装 `GuildBank.AppendLog` / `GuildBank.AppendMoneyLog` 标记脏；`GuildBank.Reset` 时也标记刷新；`OnUpdate` 中按脏标记重绘，沿用现有 1 秒 pending 逻辑。不调用 `GuildBank:Send("GetTabLog...")`。
- 日志不写入 SavedVariables；窗口位置、视图、列数、格子大小、皮肤模式仍存在 `GuildBankshuiDB`。

### pfUI 风格

- `Skin.Enabled()` 在 `VARIABLES_LOADED` 创建窗口时判断；若 pfUI 稍后加载，用 `ADDON_LOADED` 监听 `pfUI` 后重绘。
- `db.skin` 默认 `auto`；`auto` 且检测到 pfUI 时启用；`bagshui` 强制关闭。
- 应用范围：主窗口背景/边框和阴影、分组框、物品按钮、搜索框、工具栏按钮、日志框；字体用 `pfUI.font_default` 与 `C.global.font_size + "OUTLINE"`；边框色/背景色用 `C.appearance.border.*`。
- 每个被皮肤对象设置 `pfui_skinned = true`；动态创建的物品按钮在 `Refresh()` 后补应用。
- 未加载 pfUI 或 `bagshui` 模式时完全保持现有 `STYLE` 表现。

### Git

- 已完成：`git init -b main`、`git remote add origin https://github.com/novaeye/GuildBankshui.git`、`git fetch origin main`、`git reset --mixed origin/main`，并恢复远程独有文件（`.gitignore`、`build.ps1`、`screenshots/`、`tools/`）。本地重叠文件与远程一致。
- 将 `.vscode/` 加入 `.gitignore`，避免提交编辑器本地配置。
- 实现完成后按逻辑提交（模块新增、界面/日志、文档与测试），然后 `git push origin main`。
- 若推送前发现远程 `main` 有新提交：先给出 `git log` 差异和冲突文件清单；只有用户再次确认后才用 `git push --force-with-lease origin main` 覆盖，绝不无条件强推。

## 验证方式

- 离线：使用 `C:\Tools\Lua\lua50.exe`（若不可用则用机器上其它 Lua 5.0/5.1）运行 `tools/test.lua`；新增检查：
  1. zhCN 类型/提示文本归一化后分类结果与 enUS 一致。
  2. 中文组名和界面文案存在且无遗漏关键按钮。
  3. 物品/金币日志行解析、动作码映射、金额换算与时间格式。
  4. `Skin.Enabled()` 在无 pfUI 环境返回 false，不修改现有帧。
- 静态：检查所有新增/修改 Lua 文件的语法；确认 `.toc` 加载顺序。
- 游戏内（用户侧确认清单）：打开银行 → 中文标题/分类/按钮；点物品日志切标签、全部标签；点金币日志；Shift 点击日志物品链接；安装 pfUI 后边框和字体变化；`/gbshui skin bagshui` 可切回。

## 风险与处理

- 客户端中文字符串与 Bagshui zhCN 不完全一致：归一化表集中放在 `Locale.lua`，可按实际工具提示扩展，不影响其它模块。
- `ScrollingMessageFrame` 模板若在当前客户端不可用：Lua 自建回退，仍保留滚轮脚本。
- pfUI 加载时序：用 `ADDON_LOADED` 兜底，已在 `.toc` 声明 `OptionalDeps: pfUI`。
- 强推覆盖远程：按上文设置二次确认闸门，避免误删远程提交。

## 验收标准

- 游戏内可见英文文本全部替换为中文，分类正确，英文客户端不回归。
- 物品日志与金币日志均可在插件窗口内查看，动作/数量/金额显示正确。
- 有 pfUI 时外观随 pfUI 配置，无 pfUI 或显式 `bagshui` 时外观不变。
- 本地提交已推送到 `novaeye/GuildBankshui`，或已按约定在冲突处停下等待确认。
- 离线测试与语法检查通过；报告未执行的检查。
