# 公会银行物品/金币日志窗口 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在 GuildBankshui 中新增锚定主窗口右侧、等高的独立日志窗口，直接读取 Turtle 已解析的 `GuildBank.log` / `GuildBank.moneyLog`，以 Turtle 原生格式展示物品与金币日志。

**Architecture:** 新增 `GuildBankshuiLog.lua` 模块负责窗口、页签、渲染与刷新；`GuildBankshui.lua` 只在工具栏加一个入口按钮并在 OnHide 联动关闭；`pfui-skin.lua` 扩展皮肤；TOC 与 build.ps1 登记新文件。按用户要求不编写测试代码、不运行测试。

**Tech Stack:** WoW 1.12 / Turtle WoW Lua 5.0、ScrollingMessageFrame、pfUI skin API。

**Read before coding:** `docs/superpowers/specs/2026-12-21-guild-bank-log-design.md`、`GuildBankshui.lua` 的 `ToolbarButton`/`CreateWindow`、`pfui-skin.lua`、`Locale.lua`。

---

### Task 1: 新增本地化文案、TOC 与打包登记

**Files:**
- Modify: `Locale.lua:7-42`
- Modify: `GuildBankshui.toc:11-16`
- Modify: `build.ps1:7`

- [ ] **Step 1: Locale.lua 增加日志相关文案**

在 `Locale.L` 表中 `Withdraw` 之后加入：

```lua
	LogWindow = "公会银行日志",
	LogWindowTip = "查看物品日志与金币日志。",
	LogItems = "物品日志",
	LogMoney = "金币日志",
```

- [ ] **Step 2: TOC 登记新文件**

在 `BagshuiSkin.lua` 后、`Categories.lua` 前加入一行：

```
LogWindow.lua
```

- [ ] **Step 3: build.ps1 登记新文件**

在 `$files` 数组中 `'BagshuiSkin.lua'` 之后加入 `'LogWindow.lua'`。

- [ ] **Step 4: Commit**

```bash
git add Locale.lua GuildBankshui.toc build.ps1
git commit -m "feat: register log window module and locale strings"
```

---

### Task 2: 实现 GuildBankshuiLog.lua 模块

**Files:**
- Create: `LogWindow.lua`

- [ ] **Step 1: 创建模块骨架与常量**

```lua
-- GuildBankshui log window: displays Turtle's parsed guild bank logs.
-- Reads GuildBank.log[tab] and GuildBank.moneyLog; never parses addon messages itself.

GuildBankshuiLog = {}
local Log = GuildBankshuiLog

local MAX_TABS = 5
local LOG_WIDTH = 640
local LOG_GAP = 8
local STAMP_FORMAT = "%A %d %b %Y %H:%M"

local COLOR_GOLD = "|cffd7b845"
local COLOR_SILVER = "|cff979697"
local COLOR_COPPER = "|cffa05a39"

local ACTION_WITHDRAW = 0
local ACTION_DEPOSIT = 1
local ACTION_UNLOCK_GUILD_BANK = 2
local ACTION_UNLOCK_GUILD_TAB_PERSONAL_MONEY = 3
local ACTION_WITHDRAW_MONEY = 4
local ACTION_DEPOSIT_MONEY = 5
local ACTION_UNLOCK_GUILD_TAB_GUILD_MONEY = 6
local ACTION_DESTROY = 7

local ACTION_COLORS = {
	[ACTION_WITHDRAW] = "|cffff8040",
	[ACTION_DEPOSIT] = "|cff40ff40",
	[ACTION_DESTROY] = "|cffff3030",
	[ACTION_UNLOCK_GUILD_BANK] = "|cffffd700",
	[ACTION_UNLOCK_GUILD_TAB_PERSONAL_MONEY] = "|cffffd700",
	[ACTION_UNLOCK_GUILD_TAB_GUILD_MONEY] = "|cffffd700",
	[ACTION_WITHDRAW_MONEY] = "|cffff8040",
	[ACTION_DEPOSIT_MONEY] = "|cff40ff40",
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local L = GuildBankshuiLocale.L

local frame, entries
local currentView = "items"
local currentTab = 1
local hooked
```

- [ ] **Step 2: 实现格式化辅助函数**

```lua
local function FormatMoney(money)
	local gold = floor(money / (COPPER_PER_SILVER * SILVER_PER_GOLD))
	local silver = floor((money - gold * COPPER_PER_SILVER * SILVER_PER_GOLD) / COPPER_PER_SILVER)
	local copper = mod(money, COPPER_PER_SILVER)
	local out = ""
	if gold > 0 then out = gold .. COLOR_GOLD .. " " .. strlower(GOLD) .. "|r" end
	if silver > 0 then out = out .. " " .. silver .. COLOR_SILVER .. " " .. strlower(SILVER) .. "|r" end
	if copper > 0 then out = out .. " " .. copper .. COLOR_COPPER .. " " .. strlower(COPPER) .. "|r" end
	return out
end

local function ItemLink(line)
	local name = line.name or UNKNOWN
	local quality = line.quality or 1
	local hex = ITEM_QUALITY_COLORS[quality] and ITEM_QUALITY_COLORS[quality].hex or "|cffffffff"
	local count = line.count and line.count > 1 and (" x" .. line.count) or ""
	return "|Hitem:" .. line.item .. ":" .. (line.enchant or 0) .. ":" ..
		(line.randomProperty or 0) .. ":0:0:0:0:0:0|h" .. hex .. "[" .. name .. "]|h|r" .. count
end

local function ActionColor(action)
	return ACTION_COLORS[action] or "|cffffffff"
end
```

- [ ] **Step 3: 实现全量渲染 Refresh**

```lua
function Log.Refresh()
	if not frame or not frame:IsShown() then return end
	entries:Clear()
	if currentView == "items" then
		local log = GuildBank.log[currentTab]
		if not log or table.getn(log) == 0 then
			entries:AddMessage(GUILD_BANK_NO_LOG)
			return
		end
		for _, line in ipairs(log) do
			if line.item then
				local fmt
				if line.action == ACTION_WITHDRAW then fmt = GUILD_BANK_WITHDREW
				elseif line.action == ACTION_DEPOSIT then fmt = GUILD_BANK_DEPOSITED
				elseif line.action == ACTION_DESTROY then fmt = GUILD_BANK_DESTROYED end
				if fmt then
					local text = format(fmt, date(STAMP_FORMAT, line.stamp), line.player, ItemLink(line))
					entries:AddMessage(ActionColor(line.action) .. text .. "|r")
				end
			end
		end
	else
		local log = GuildBank.moneyLog
		if not log or table.getn(log) == 0 then
			entries:AddMessage(GUILD_BANK_NO_LOG)
			return
		end
		for _, line in ipairs(log) do
			local fmt
			if line.action == ACTION_UNLOCK_GUILD_BANK then fmt = GUILD_BANK_LOG_UNLOCK_BANK
			elseif line.action == ACTION_UNLOCK_GUILD_TAB_GUILD_MONEY then fmt = GUILD_BANK_LOG_UNLOCK_TAB1
			elseif line.action == ACTION_UNLOCK_GUILD_TAB_PERSONAL_MONEY then fmt = GUILD_BANK_LOG_UNLOCK_TAB2
			elseif line.action == ACTION_WITHDRAW_MONEY then fmt = GUILD_BANK_WITHDREW
			elseif line.action == ACTION_DEPOSIT_MONEY then fmt = GUILD_BANK_DEPOSITED end
			if fmt then
				local text = format(fmt, date(STAMP_FORMAT, line.stamp), line.player, FormatMoney(line.money))
				entries:AddMessage(ActionColor(line.action) .. text .. "|r")
			end
		end
	end
end
```

- [ ] **Step 4: 实现窗口创建**

```lua
local function SetLogView(view)
	currentView = view
	local items = getglobal("GuildBankshuiLogTabItems")
	local money = getglobal("GuildBankshuiLogTabMoney")
	if items then items:SetChecked(view == "items") end
	if money then money:SetChecked(view == "money") end
	for i = 1, MAX_TABS do
		local b = getglobal("GuildBankshuiLogBankTab" .. i)
		if b then b:SetChecked(i == currentTab) end
	end
	local bankTabs = getglobal("GuildBankshuiLogBankTabs")
	if bankTabs then
		if view == "items" then bankTabs:Show() else bankTabs:Hide() end
	end
	Log.Refresh()
end

local function CreateFrameLog()
	frame = CreateFrame("Frame", "GuildBankshuiLogFrame", UIParent)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:SetWidth(LOG_WIDTH)
	frame:SetHeight(200)
	frame:SetBackdrop({
		bgFile = WHITE,
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 8, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	frame:SetBackdropColor(0.09, 0.085, 0.09, 0.95)
	frame:SetBackdropBorderColor(0.9, 0.85, 0.9, 0.98)
	frame:SetScript("OnShow", function() Log.Refresh() end)

	local items = CreateFrame("CheckButton", "GuildBankshuiLogTabItems", frame, "UIPanelButtonTemplate")
	items:SetWidth(90); items:SetHeight(24)
	items:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -10)
	items:SetText(L.LogItems)
	items:SetScript("OnClick", function() SetLogView("items") end)

	local money = CreateFrame("CheckButton", "GuildBankshuiLogTabMoney", frame, "UIPanelButtonTemplate")
	money:SetWidth(90); money:SetHeight(24)
	money:SetPoint("LEFT", items, "RIGHT", 4, 0)
	money:SetText(L.LogMoney)
	money:SetScript("OnClick", function() SetLogView("money") end)

	local close = CreateFrame("Button", "GuildBankshuiLogCloseButton", frame)
	close:SetWidth(18); close:SetHeight(18)
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -8)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:GetNormalTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:GetPushedTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetScript("OnClick", function() frame:Hide() end)

	local bankTabs = CreateFrame("Frame", "GuildBankshuiLogBankTabs", frame)
	bankTabs:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -42)
	bankTabs:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -42)
	bankTabs:SetHeight(28)
	for i = 1, MAX_TABS do
		local b = CreateFrame("CheckButton", "GuildBankshuiLogBankTab" .. i, bankTabs, "UIPanelButtonTemplate")
		b:SetWidth(32); b:SetHeight(24)
		b:SetPoint("LEFT", bankTabs, "LEFT", (i - 1) * 36, 0)
		b:SetText(tostring(i))
		b:SetScript("OnClick", function() currentTab = i; SetLogView("items") end)
		b:SetScript("OnEnter", function()
			local info = GuildBank.tabs and GuildBank.tabs.info and GuildBank.tabs.info[i]
			if not info or not info.name then return end
			GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
			GameTooltip:SetText(info.name, 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	entries = CreateFrame("ScrollingMessageFrame", "GuildBankshuiLogEntries", frame)
	entries:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -76)
	entries:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
	entries:SetMaxLines(512)
	entries:SetFontObject("GameFontNormalSmall")
	entries:SetJustifyH("LEFT")
	entries:EnableMouse(true)

	SetLogView("items")
end
```

- [ ] **Step 5: 实现 Show/Hide/Toggle 与实时刷新 hook**

```lua
function Log.Show()
	if not frame then CreateFrameLog() end
	local main = getglobal("GuildBankshuiFrame")
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", main, "TOPRIGHT", LOG_GAP, 0)
	frame:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", LOG_GAP, 0)
	frame:Show()
	Log.Refresh()
end

function Log.Hide()
	if frame then frame:Hide() end
end

function Log.Toggle()
	if frame and frame:IsShown() then Log.Hide() else Log.Show() end
end

local function InstallHooks()
	if hooked then return end
	hooked = true
	local appendLog = GuildBank.AppendLog
	if type(appendLog) == "function" then
		GuildBank.AppendLog = function(...)
			local result = appendLog(...)
			if frame and frame:IsShown() then Log.Refresh() end
			return result
		end
	end
	local appendMoneyLog = GuildBank.AppendMoneyLog
	if type(appendMoneyLog) == "function" then
		GuildBank.AppendMoneyLog = function(...)
			local result = appendMoneyLog(...)
			if frame and frame:IsShown() then Log.Refresh() end
			return result
		end
	end
end

InstallHooks()
```

- [ ] **Step 6: Commit**

```bash
git add LogWindow.lua
git commit -m "feat: add guild bank log window module"
```

---

### Task 3: 主窗口接入日志入口与关闭联动

**Files:**
- Modify: `GuildBankshui.lua:870-878`（OnHide）
- Modify: `GuildBankshui.lua:909-916`（工具栏）

- [ ] **Step 1: 工具栏加入日志按钮**

把 `frame.search` 的锚点从 `info` 改为新按钮：

```lua
	local logButton = ToolbarButton(frame, "Interface\\Icons\\INV_Misc_Book_09", L.LogWindow, L.LogWindowTip,
		function() GuildBankshuiLog.Toggle() end)
	logButton:SetPoint("RIGHT", info, "LEFT", -8, 0)

	frame.search = SearchBox(frame)
	frame.search:SetPoint("RIGHT", logButton, "LEFT", -14, 0)
```

- [ ] **Step 2: OnHide 联动关闭日志窗口**

在 `frame:SetScript("OnHide", function()` 内 `GameTooltip:Hide()` 之后加入：

```lua
		if GuildBankshuiLog then GuildBankshuiLog.Hide() end
```

- [ ] **Step 3: Commit**

```bash
git add GuildBankshui.lua
git commit -m "feat: open log window from main window toolbar"
```

---

### Task 4: pfUI 皮肤接入

**Files:**
- Modify: `pfui-skin.lua`

- [ ] **Step 1: 增加日志窗口皮肤函数**

在 `skinMainWindow()` 后加入：

```lua
local function skinLogWindow()
	local frame = getglobal("GuildBankshuiLogFrame")
	if not frame or frame.pfUISkinned then return end
	pfUI.api.CreateBackdrop(frame, nil, true)
	pfUI.api.CreateBackdropShadow(frame)
	frame.pfUISkinned = true
end

local function skinLogButtons()
	for _, name in ipairs({
		"GuildBankshuiLogTabItems", "GuildBankshuiLogTabMoney",
		"GuildBankshuiLogBankTab1", "GuildBankshuiLogBankTab2", "GuildBankshuiLogBankTab3",
		"GuildBankshuiLogBankTab4", "GuildBankshuiLogBankTab5",
	}) do
		skinMoneyButton(name)
	end
end
```

- [ ] **Step 2: 在 Skin.Apply 中调用**

```lua
	skinMainWindow()
	skinLogWindow()
	skinMoneyButton("GuildBankshuiDepositMoney")
	skinMoneyButton("GuildBankshuiWithdrawMoney")
	skinLogButtons()
	skinCloseButton()
```

- [ ] **Step 3: 关闭按钮皮肤**

在 `skinCloseButton()` 末尾扩展：

```lua
	local logClose = getglobal("GuildBankshuiLogCloseButton")
	if logClose and not logClose.pfUISkinned then
		logClose:SetNormalTexture(nil)
		logClose:SetPushedTexture(nil)
		logClose:SetHighlightTexture(nil)
		pfUI.api.SkinCloseButton(logClose, getglobal("GuildBankshuiLogFrame"), -6, -8)
		logClose.pfUISkinned = true
	end
```

- [ ] **Step 4: Commit**

```bash
git add pfui-skin.lua
git commit -m "feat: apply pfUI skin to log window"
```

---

### Task 5: 版本号与文档回填

**Files:**
- Modify: `GuildBankshui.toc:5`
- Modify: `CHANGELOG.md`
- Modify: `README.md`

- [ ] **Step 1: 版本号改为 1.0.12**

- [ ] **Step 2: CHANGELOG 增加条目**

```
## 1.0.12
- 新增公会银行日志窗口（物品日志 / 金币日志），锚定主窗口右侧并等高。
```

- [ ] **Step 3: README 增加日志窗口说明**

在功能表中加入：

```
Log icon (top right) | Open the log window: item log per bank tab and the money log, docked to the main window
```

- [ ] **Step 4: Commit**

```bash
git add GuildBankshui.toc CHANGELOG.md README.md
git commit -m "docs: bump version and document log window"
```
