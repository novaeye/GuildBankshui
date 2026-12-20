# 公会银行物品/金币日志功能设计

日期：2026-12-21

## 背景与目标

GuildBankshui 目前没有日志功能；用户需切回 Turtle 原生银行窗口查看物品/金币日志。本功能在插件内提供一个独立日志窗口，直接复用 Turtle 已解析好的服务器日志数据，不侵入 Turtle 代码，不自行解析协议，不持久化。

按用户明确要求：**不编写测试代码，不运行测试**，本设计与后续实现均不包含测试方案。

## 数据来源

依据用户提供的 MPQ 提取源码 `Turtle_GuildBankUI.lua`：

- 物品日志：`GuildBank.log[tab]`，初始化时为 5 个页签各建一张表（`:745`）。
- 金币日志：`GuildBank.moneyLog`（`:163`）。
- 服务器在打开银行时依次下发 `TabLog:<tab>:...`（`:791`）与 `MoneyLog:...`（`:812`），由 `AppendLog`/`AppendMoneyLog`（`:1944`/`:1976`）解析为结构化条目：
  - 物品：`stamp, player, action, item, name, quality, count, randomProperty, enchant`
  - 金币：`stamp, player, action, money`
- 动作码（`:4-11`）：0 取出、1 存入、2 解锁银行、3 个人金币解锁页签、4 取出金币、5 存入金币、6 公会金币解锁页签、7 销毁。
- 实时更新由 `GTabLog:<tab>:<line>`（`:637`）和 `GMoneyLog:<n>:<line>`（`:655`）驱动，Turtle 已负责追加到上述表。
- 因此本插件只需读取这两张表，不需要自己监听 `CHAT_MSG_ADDON`、不需要发送 `GetTabLog:` / `GetMoneyLog:`、不需要持久化到 `GuildBankshuiDB`。

## 方案选择

采用方案 A：独立模块 + `ScrollingMessageFrame` + 复制 Turtle 渲染逻辑。

理由：显示与 Turtle 原生完全一致、实现量小、改动集中在独立模块、与 Turtle 源码松耦合。

## 详细设计

### 1. 模块划分与文件改动

- 新增 `LogWindow.lua`：导出全局 `GuildBankshuiLog = { Show, Hide, Toggle, Refresh }`。
- `GuildBankshui.lua`：仅两处改动——header 工具栏加一个"日志"按钮；`frame:SetScript("OnHide", ...)` 中调用 `GuildBankshuiLog.Hide()`。
- `pfui-skin.lua`：增加日志窗口及其中按钮的 pfUI 皮肤应用。
- `GuildBankshui.toc`、`build.ps1`：登记 `LogWindow.lua`。
- 不修改 `tools/` 下任何文件。

### 2. UI 与交互

- 日志窗口：`GuildBankshuiLogFrame`，`EnableMouse`，`SetToplevel`，有独立关闭按钮；不可独立拖动，锚定主窗口后随其移动。
- 位置：锚定到主窗口右侧——`TOPLEFT` 对主窗口 `TOPRIGHT`、`BOTTOMLEFT` 对主窗口 `BOTTOMRIGHT`，水平间隔 8px；高度与主窗口等高，主窗口移动或尺寸变化时自动跟随。不持久化日志窗口位置。
- 顶部两个页签按钮：`物品日志` / `金币日志`（沿用主窗口 `ToolbarButton` 风格，全局命名 `GuildBankshuiLogTabItems` / `GuildBankshuiLogTabMoney`）。
- 物品日志页：一排银行标签选择按钮（1–5，显示 `GuildBank.tabs.info[tab].icon`，悬停显示标签名），全局命名 `GuildBankshuiLogBankTabN`；只显示 `tab <= GuildBank.tabs.numTabs` 的已解锁页签。
- 金币日志页：无标签选择行。
- 内容区：`ScrollingMessageFrame`（全局名 `GuildBankshuiLogEntries`），`maxLines = 512`，启用鼠标与原生滚动。
- 入口：主窗口工具栏"日志"按钮；打开/关闭日志窗口不影响银行与主窗口；主窗口 `OnHide` 时日志窗口一起关闭。
- 窗口尺寸：宽度固定约 640，高度由锚点决定与主窗口等高；内容区随窗口锚定。

### 3. 渲染与实时刷新

- 渲染逻辑复制 Turtle `ShowLog`/`ShowMoneyLog`（`Turtle_GuildBankUI.lua:1856-1942`），输出到 `GuildBankshuiLogEntries`。
- 物品行：`format(GUILD_BANK_WITHDREW / GUILD_BANK_DEPOSITED / GUILD_BANK_DESTROYED, date("%A %d %b %Y %H:%M", stamp), player, itemLink)`；`itemLink` 按 Turtle 的格式拼 `|Hitem:...|h[品质色物品名]|h|r` 加 ` xN`，保留 tooltip。
- 金币行：金额按金/银/铜三色（Turtle 的 `COLOR_GOLD/SILVER/COPPER`）格式化，动作文案复用本地化全局字符串。
- 动作配色：存入绿、取出橙红、销毁红、解锁黄；通过动作码对应的颜色包裹整行。
- 空数据：显示 `GUILD_BANK_NO_LOG`。
- 刷新时机：`OnShow`、切换页签、切换银行标签时全量 `Clear()` + 重绘；hook `GuildBank:AppendLog` / `GuildBank:AppendMoneyLog`，日志窗口可见时直接调用 `Refresh()` 全量重绘当前视图（不实现单行追加，避免物品名未缓存时的渲染差异）。
- 注意：Turtle 的 `ShowLog` 会调用 `GetItemInfo` 缓存物品，若名称未就绪会回退 `UNKNOWN`；本模块沿用同样行为，不强求异步刷新。

### 4. pfUI 接入

- 在 `pfui-skin.lua` 的 `Skin.Apply()` 中，对 `GuildBankshuiLogFrame` 调用 `CreateBackdrop(frame, nil, true)` 与 `CreateBackdropShadow(frame)`。
- 对日志窗口的两个页签按钮、银行标签选择按钮、关闭按钮、主窗口工具栏日志按钮调用 `pfUI.api.SkinButton(...)`，颜色取当前角色职业色，启用悬浮高亮（与存取金币按钮一致）。
- 沿用 `pfUISkinned` 幂等标记与 `disabled.skin_GuildBankshui` 禁用检查。

### 5. 不做的事

- 不解析 addon 协议、不发送日志请求命令。
- 不把日志写入 SavedVariables（数据由服务器下发，随银行会话刷新）。
- 不编写测试代码、不运行测试、不修改 `tools/`。
- 不改变 Turtle 原始窗口的任何行为。

## 验收标准（人工检查）

1. 打开公会银行，点击主窗口工具栏"日志"按钮，日志窗口出现。
2. 物品日志页可切换银行标签，显示与 Turtle 原生窗口一致的日志文本、物品链接、品质色、数量。
3. 金币日志页显示金币流水，金额带金/银/铜配色，动作文案正确。
4. 新操作产生日志时，已打开的日志窗口能看到新条目。
5. 日志窗口贴在主窗口右侧、与主窗口等高；拖动主窗口时日志窗口跟随；关闭主窗口时一并关闭；单独关闭日志窗口不影响主窗口和银行。
6. 启用 pfUI 时，日志窗口及所有按钮样式与插件其余部分一致，悬浮边框为职业色。
