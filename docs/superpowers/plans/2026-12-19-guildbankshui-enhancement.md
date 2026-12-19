# GuildBankshui 功能增强 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在游戏内实现全中文界面、内嵌公会银行物品/金币日志、pfUI 自动皮肤，并把本地工程推送到 `novaeye/GuildBankshui`。

**Architecture:** 新增 `Locale.lua`（中文文案 + zhCN 分类归一化）和 `Skin.lua`（pfUI 检测与重绘）；`Categories.lua` 只改组名来源，`GuildBankshui.lua` 增加日志视图与刷新钩子；`Layout.lua` 不变。日志数据来自 Turtle 的 `GuildBank.log` / `GuildBank.moneyLog`，不额外发包、不持久化。

**Tech Stack:** Lua 5.0 / WoW 1.12 API / Turtle WoW GuildBank / pfUI API / Git 2.46。

---

**Read before coding:**

- `docs/superpowers/specs/2026-12-19-guildbankshui-enhancement-design.md`（本计划的需求来源）
- `README.md` 的 Features / Using it / Slash commands 三节
- `GuildBankshui.lua:16-66`（模块引用、DEFAULTS、Print）、`100-136`（BuildEntry）、`623-653`（UpdateFooter）、`655-723`（Refresh）、`806-928`（CreateWindow）、`944-1018`（Hooks / Slash / loader）
- `Categories.lua:138-175`（Build）
- `tools/setup.lua`、`tools/mockwow.lua:242-256`、`tools/fakebank.lua:114-176`、`tools/test.lua`

Git 可执行文件：`D:\Git\bin\git.exe`。运行离线测试时先执行一次 `Get-Command lua,lua50,lua51,lua5.1 -ErrorAction SilentlyContinue` 找到本机 Lua 路径，下文用 `$LUA` 表示该路径。

---

### Task 1: 新增 Locale 模块并验证中文分类

**Files:**
- Create: `Locale.lua`
- Modify: `Categories.lua:141-175`
- Modify: `tools/setup.lua:4-8`
- Modify: `tools/test.lua:26-56`

- [ ] **Step 1: 先写失败测试**：在 `tools/test.lua` 中把组名期望改为中文，并加入 zhCN 归一化断言。

把 `tools/test.lua:26-28` 替换为：

```lua
check(M.GroupOf(M.ButtonFor("Arcanite Bar")) == "商品", "Arcanite Bar is in 商品")
check(M.GroupOf(M.ButtonFor("Gold Dust")) == "垃圾", "gray item is in 垃圾")
check(M.GroupOf(empty) == "空槽", "empty stack is in 空槽")
```

把 `tools/test.lua:32` 也改为中文组名（否则排序断言取不到物品）：

```lua
for _, b in ipairs(buttons) do if M.GroupOf(b) == "商品" then table.insert(tradeGoods, b.entry.name) end end
```

把 `tools/test.lua:42-56` 的 `groups` 表替换为：

```lua
local groups = {
	["Major Healing Potion"] = "生命值", ["Heavy Runecloth Bandage"] = "生命值", ["Major Mana Potion"] = "法力值",
	["Smoked Desert Dumplings"] = "增益", ["Nightfin Soup"] = "增益", ["Morning Glory Dew"] = "饮料",
	["Juju Power"] = "增益", ["Brilliant Wizard Oil"] = "增益", ["Dense Sharpening Stone"] = "增益",
	["Flask of the Titans"] = "增益", ["Scroll of Stamina IV"] = "增益",
	["Demonic Rune"] = "药水/符文", ["Free Action Potion"] = "药水/符文",
	["Dense Dynamite"] = "爆炸物", ["Ogre Tannin Basket"] = "可打开", ["Mooncloth Bag"] = "背包",
	["Robe of the Archmage"] = "装备后绑定", ["Hand of Justice"] = "装备",
	["Lunar Wristguards of the Owl"] = "装备后绑定",
	["Pattern: Mooncloth Robe"] = "配方", ["The Eye of Shadow"] = "任务物品",
}
```

在 `tools/test.lua` 末尾 `print(...)` 之前插入：

```lua
local zh = GuildBankshuiLocale.Normalize({
	name = "强效治疗药水", type = "消耗品", subType = "消耗品",
	tooltip = "使用: 恢复1050到1750点生命值。",
})
check(GuildBankshuiCategories.Classify(zh) == "PotionsHealth", "zhCN health potion normalizes to PotionsHealth")
check(GuildBankshuiLocale.Group("Trade Goods") == "商品", "group name is translated")
```

- [ ] **Step 2: 运行测试确认失败**：在插件目录执行 `& $LUA tools/test.lua`。预期失败：`attempt to index global 'GuildBankshuiLocale' (a nil value)`，以及旧的英文组名断言失败。

- [ ] **Step 3: 创建 `Locale.lua`**，内容如下：

```lua
-- GuildBankshui: Chinese UI strings and zhCN -> enUS normalization for category rules.
-- Loaded before Categories.lua so group names can be translated.

GuildBankshuiLocale = {}
local Locale = GuildBankshuiLocale

Locale.L = {
	Addon = "GuildBankshui",
	NotFound = "未找到乌龟服公会银行，插件未加载。",
	Title = "公会银行",
	Search = "搜索",
	AllTabs = "全部标签",
	AllTabsTip = "同时显示所有标签。",
	ItemLog = "物品日志",
	MoneyLog = "金币日志",
	Items = "物品",
	BankWindow = "原始银行窗口",
	BankWindowTip = "日志、金币日志、标签设置和购买标签。打开后本窗口关闭，直到下次打开银行。",
	HelpTitle = "GuildBankshui 操作说明",
	Help = "右键：取出\n点击后点背包格：取出到该格\nShift+点击：聊天链接或拆分\nCtrl+点击：试衣间预览\n拖入背包物品或右键背包物品：存入所选标签\n/gbshui 查看命令",
	EmptySlots = "空格：%d",
	EmptySlotsTip = "拖入物品即可存入%s。",
	LoadingItem = "正在加载物品 %s...",
	InBank = "银行中共有 %d 个",
	CannotWithdraw = "无法从%s取出物品。",
	CannotWithdrawTip = "无法从此标签取出。",
	Loading = "银行数据加载中...",
	Deposit = "存入金币",
	Withdraw = "取出金币",
	Tab = "标签 %d",
	NoLog = "暂无日志",
	LogLoading = "银行日志加载中...",
	Unknown = "未知物品",
	Gold = "金",
	Silver = "银",
	Copper = "铜",
	Action = {
		[0] = "取出", [1] = "存入", [7] = "销毁",
		[2] = "解锁公会银行", [6] = "解锁标签（银行金币）",
		[3] = "解锁标签（个人金币）", [4] = "取出金币", [5] = "存入金币",
	},
	Chat = {
		On = "已启用本窗口。",
		Off = "已关闭本窗口（使用原始银行窗口）。",
		Columns = "每行格子数：%d",
		Size = "格子大小：%d",
		Reset = "窗口位置已重置。",
		Pane = "当前视图：%s",
		Skin = "外观模式：%s",
	},
	HelpLines = {
		"/gbshui on | off  使用本窗口或原始窗口",
		"/gbshui columns <8-30>  每行格子数（当前 %d）",
		"/gbshui size <24-48>  格子大小（当前 %d）",
		"/gbshui tab | all  显示所选标签或全部标签",
		"/gbshui log items|item|money  切换物品/金币日志",
		"/gbshui skin auto|bagshui  外观模式",
		"/gbshui reset  窗口回到屏幕中央",
	},
}

Locale.GroupNames = {
	["Explosives"] = "爆炸物", ["Bags"] = "背包", ["Mounts/Companions"] = "坐骑/伙伴",
	["Openable"] = "可打开", ["Junk"] = "垃圾", ["Uncategorized"] = "未分类",
	["Empty"] = "空槽", ["Food"] = "食物", ["Drink"] = "饮料", ["Consumables"] = "消耗品",
	["Health"] = "生命值", ["Mana"] = "法力值", ["Potions/Runes"] = "药水/符文",
	["Buffs"] = "增益", ["Recipes"] = "配方", ["Trade Goods"] = "商品",
	["Bind on Equip"] = "装备后绑定", ["Gear"] = "装备", ["Ammo"] = "弹药",
	["Quest Items"] = "任务物品", ["Keys"] = "钥匙",
}

function Locale.Group(name)
	return Locale.GroupNames[name] or name
end

local TYPES = {
	["消耗品"] = "Consumable", ["任务"] = "Quest", ["钥匙"] = "Key",
	["容器"] = "Container", ["箭袋"] = "Quiver", ["配方"] = "Recipe",
	["商品"] = "Trade Goods", ["材料"] = "Reagent", ["护甲"] = "Armor",
	["武器"] = "Weapon", ["杂项"] = "Miscellaneous", ["投射物"] = "Projectile",
	["爆炸物"] = "Explosives",
}
local SUBTYPES = {
	["爆炸物"] = "Explosives", ["任务"] = "Quest", ["钥匙"] = "Key",
	["材料"] = "Reagent", ["商品"] = "Trade Goods",
}
-- Each pair is { Chinese fragment, canonical lower-case token appended for the enUS rules }.
local NAME_IDS = {
	{ "抗毒药剂", "anti-venom" }, { "绷带", "bandage" }, { "巫毒", "juju" },
	{ "药剂", "elixir" }, { "药水", "potion" }, { "符文", "rune" },
	{ "磨刀石", "sharpening stone" }, { "重石", "weightstone" },
	{ "巫师之油", "wizard oil" }, { "法力之油", "mana oil" },
	{ "暗影之油", "shadow oil" }, { "冰霜之油", "frost oil" }, { "毒药", "poison" },
}
local TIP_IDS = {
	{ "任务物品", "quest item" },
	{ "必须在坐下时进食", "must remain seated while eating" },
	{ "必须在坐下时饮用", "must remain seated while drinking" },
	{ "进食充分", "well fed" },
	{ "<右键单击打开>", "<right click to open>" },
	{ "装备后绑定", "binds when equipped" },
	{ "使用: 教你学会制", "use: teaches you how to" },
	{ "召唤或解散一只可供骑乘的", "use: summons and dismisses a rideable" },
	{ "坐骑收藏中增加一个新坐骑", "adds a mount to the player's mount collection" },
	{ "伙伴收藏中增加一个新伙伴", "adds a companion to the player's companion collection" },
	{ "右键点击以召唤或解散你的", "use: right click to summon and dismiss your" },
}

--- Return a classification-only copy of an entry; display fields stay untouched.
function Locale.Normalize(entry)
	local out = {
		name = entry.name or "",
		type = TYPES[entry.type] or entry.type or "",
		subType = SUBTYPES[entry.subType] or entry.subType or "",
		tooltip = string.lower(entry.tooltip or ""),
		quality = entry.quality,
	}
	out.name = string.gsub(out.name, "^卷轴：", "Scroll of ")
	for _, pair in ipairs(NAME_IDS) do
		if string.find(out.name, pair[1], 1, true) then
			out.name = out.name .. " " .. pair[2]
		end
	end
	for _, pair in ipairs(TIP_IDS) do
		if string.find(out.tooltip, pair[1], 1, true) then
			out.tooltip = out.tooltip .. "\n" .. pair[2]
		end
	end
	out.tooltip = string.gsub(out.tooltip, "恢复(%d+)到(%d+)点生命值%。", "restores %1 to %2 health.")
	out.tooltip = string.gsub(out.tooltip, "恢复(%d+)到(%d+)点法力值%。", "restores %1 to %2 mana.")
	return out
end
```

- [ ] **Step 4: 让分类模块使用中文组名**：把 `Categories.lua:153-155` 替换为：

```lua
		for _, def in ipairs(layoutRow) do
			local group = { name = GuildBankshuiLocale.Group(def.name), entries = {} }
```

- [ ] **Step 5: 让游戏和离线加载器都加载新模块**：把 `GuildBankshui.toc` 的加载段在 `Layout.lua` 之后插入 `Locale.lua`（Position 保持在 `Categories.lua` 之前）；把 `tools/setup.lua:4-8` 替换为：

```lua
dofile("tools/mockwow.lua")
dofile("tools/fakebank.lua")
dofile("Layout.lua")
dofile("Locale.lua")
dofile("Categories.lua")
dofile("GuildBankshui.lua")
```
（Task 2 会把 `dofile("Skin.lua")` 插入到 `Categories.lua` 与 `GuildBankshui.lua` 之间。）

- [ ] **Step 6: 运行测试确认通过**：`& $LUA tools/test.lua`，预期 `... passed, 0 failed`，且新增的两条断言通过。

- [ ] **Step 7: 提交**：`& 'D:\Git\bin\git.exe' -C . add Locale.lua Categories.lua GuildBankshui.toc tools/test.lua tools/setup.lua; & 'D:\Git\bin\git.exe' -C . commit -m "feat: add Chinese locale and zhCN category normalization"`。

---

### Task 2: 新增 pfUI 皮肤模块与关闭态测试

**Files:**
- Create: `Skin.lua`
- Modify: `tools/mockwow.lua` (add `IsAddOnLoaded`)
- Modify: `tools/setup.lua:4-10`
- Modify: `tools/test.lua` (tail checks)

- [ ] **Step 1: 写失败测试**：在 `tools/test.lua` 末尾插入：

```lua
check(not GuildBankshuiSkin.Enabled("auto"), "no pfUI means no skin in offline tests")
check(not GuildBankshuiSkin.Enabled("bagshui"), "bagshui mode disables pfUI skin")
```

- [ ] **Step 2: 运行测试确认失败**：`& $LUA tools/test.lua`，预期 `attempt to index global 'GuildBankshuiSkin'`。

- [ ] **Step 3: 在 `tools/mockwow.lua` 的 `function StaticPopup_Show(...)` 之后加入**：

```lua
function IsAddOnLoaded() return false end
```

- [ ] **Step 4: 创建 `Skin.lua`**，内容如下：

```lua
-- GuildBankshui pfUI skin adapter. No-op unless pfUI is loaded and mode is "auto".

GuildBankshuiSkin = {}
local Skin = GuildBankshuiSkin
local mode = "auto"

function Skin.SetMode(value) mode = value == "bagshui" and "bagshui" or "auto" end

local function api()
	if mode == "bagshui" then return nil end
	if type(IsAddOnLoaded) ~= "function" or not IsAddOnLoaded("pfUI") then return nil end
	if not pfUI or not pfUI.api or not pfUI.api.CreateBackdrop then return nil end
	return pfUI.api
end

local function config()
	if pfUI and pfUI.env and pfUI.env.C then return pfUI.env.C end
	return pfUI_config
end

function Skin.Enabled(requestedMode)
	if requestedMode == "bagshui" then return false end
	return api() ~= nil
end

function Skin.Font(size)
	local a = api()
	local c = config()
	if not a or not c or not c.global then return nil end
	return pfUI.font_default, size or tonumber(c.global.font_size), "OUTLINE"
end

function Skin.Frame(frame, transparency)
	if not frame or frame.pfui_skinned then return end
	local a = api()
	if not a then return end
	a.CreateBackdrop(frame, nil, true, transparency)
	a.CreateBackdropShadow(frame)
	frame.pfui_skinned = true
end

function Skin.Button(button, icon)
	if not button or button.pfui_skinned then return end
	local a = api()
	if not a then return end
	a.SkinButton(button, nil, nil, nil, icon, true)
	button.pfui_skinned = true
end

function Skin.EditBox(box)
	if not box or box.pfui_font_skinned then return end
	local font, size, flags = Skin.Font()
	if not font then return end
	box:SetFont(font, size, flags)
	box.pfui_font_skinned = true
	Skin.Frame(box)
end

function Skin.MessageFrame(frame)
	if not frame or frame.pfui_font_skinned then return end
	local font, size, flags = Skin.Font()
	if not font then return end
	frame:SetFont(font, size, flags)
	frame.pfui_font_skinned = true
	Skin.Frame(frame)
end
```

- [ ] **Step 5: 把 `tools/setup.lua` 的加载段替换为**（把 `Skin.lua` 放在 `Categories.lua` 之后）：

```lua
dofile("tools/mockwow.lua")
dofile("tools/fakebank.lua")
dofile("Layout.lua")
dofile("Locale.lua")
dofile("Categories.lua")
dofile("Skin.lua")
dofile("GuildBankshui.lua")
```

- [ ] **Step 6: 运行测试确认通过**：`& $LUA tools/test.lua`，预期 0 failed。

- [ ] **Step 7: 提交**：`& 'D:\Git\bin\git.exe' -C . add Skin.lua tools/mockwow.lua tools/setup.lua tools/test.lua; & 'D:\Git\bin\git.exe' -C . commit -m "feat: add pfUI skin adapter"`

---

### Task 3: 在主窗口中加入日志视图、中文文案与皮肤调用

**Files:**
- Modify: `GuildBankshui.lua`（多处，见下）
- Modify: `GuildBankshui.toc`

- [ ] **Step 1: 写失败测试**：在 `tools/test.lua` 末尾插入日志检查（此时会失败，因为 API 不存在）：

```lua
GuildBank.log[1] = {
	{ stamp = 1766127600, player = "Nova", action = 1, item = 12360, name = "Arcanite Bar", quality = 2, count = 3, randomProperty = 0, enchant = 0 },
	{ stamp = 1766127601, player = "Alice", action = 0, item = 13446, name = "Major Healing Potion", quality = 1, count = 5, randomProperty = 0, enchant = 0 },
}
GuildBank.moneyLog = {
	{ stamp = 1766127602, player = "Nova", action = 5, money = 1234567 },
	{ stamp = 1766127603, player = "Bob", action = 4, money = 100 },
}
GuildBankshui.SetPane("itemLog")
M.Tick()
local itemLogLines = table.concat(GuildBankshuiLogFrame._messages or {}, "\n")
check(GuildBankshuiFrame.logTitle._text == "物品日志", "item log shows its Chinese title")
check(string.find(itemLogLines, "存入", 1, true) ~= nil and string.find(itemLogLines, "取出", 1, true) ~= nil, "item log shows Chinese actions")
check(string.find(itemLogLines, "x3", 1, true) ~= nil, "item log shows stack count")
GuildBankshui.SetPane("moneyLog")
M.Tick()
local moneyLogLines = table.concat(GuildBankshuiLogFrame._messages or {}, "\n")
check(string.find(moneyLogLines, "123金", 1, true) ~= nil, "money log shows gold")
check(string.find(moneyLogLines, "45银", 1, true) ~= nil and string.find(moneyLogLines, "67铜", 1, true) ~= nil, "money log shows silver and copper")
check(string.find(moneyLogLines, "存入金币", 1, true) ~= nil, "money log shows Chinese action")
GuildBankshui.SetPane("items")
M.Tick()
GuildBank:AppendMoneyLog("1766127604;Nova;5;99")
M.Tick()
check(string.find(GuildBankshui.LogLines("money"), "99", 1, true) ~= nil, "appended money log is refreshed")
```

- [ ] **Step 2: 运行测试确认失败**：`& $LUA tools/test.lua`，预期 `attempt to call global 'SetPane' (a nil value)`。

- [ ] **Step 3: 给离线 mock 增加日志帧方法与银行日志数据**：在 `tools/mockwow.lua:240` 的 `Region:AddLine` 之后插入：

```lua
function Region:AddMessage(text)
	self._messages = self._messages or {}
	table.insert(self._messages, text)
end
function Region:Clear()
	self._messages = {}
end
function ReloadUI() end
```

在 `tools/fakebank.lua` 的 `for tab = 1, 5 do GuildBank.items[tab] = {} end` 之后插入：

```lua
GuildBank.log = {}
for tab = 1, 5 do GuildBank.log[tab] = {} end
GuildBank.moneyLog = {}
function GuildBank:AppendLog(tab, line)
	local _, _, stamp, player, action, item = string.find(line, "^(%d+);([^;]+);(%d+);(%d+)")
	table.insert(self.log[tab], {
		stamp = tonumber(stamp), player = player, action = tonumber(action),
		item = tonumber(item), name = "Item " .. item, quality = 1, count = 1,
		randomProperty = 0, enchant = 0,
	})
end
function GuildBank:AppendMoneyLog(line)
	local _, _, stamp, player, action, money = string.find(line, "^(%d+);([^;]+);(%d+);(%d+)")
	table.insert(self.moneyLog, {
		stamp = tonumber(stamp), player = player,
		action = tonumber(action), money = tonumber(money),
	})
end
```

- [ ] **Step 4: 修改 `GuildBankshui.lua` 头部**：把 `16-17` 行替换为：

```lua
local Layout = GuildBankshuiLayout
local Categories = GuildBankshuiCategories
local Locale = GuildBankshuiLocale
local Skin = GuildBankshuiSkin
local L = Locale.L
```

把 `24-29` 行的 `DEFAULTS` 替换为：

```lua
local DEFAULTS = {
	enabled = true,   -- replace Turtle's window
	columns = 14,     -- item slots per line (the bank tab is 14 wide)
	itemSize = 35,    -- Bagshui's default slot size
	view = "tab",     -- "tab" (current tab) or "all" (every tab at once)
	pane = "items",   -- "items", "itemLog" or "moneyLog"
	skin = "auto",    -- "auto" (follow pfUI) or "bagshui"
}
```

把 `50-59` 行的局部变量块替换为：

```lua
local db
local frame
local dirty = true
local elapsed = 0
local pending = false  -- some items weren't in the item cache yet
local query = ""
local classicThisVisit = false
local handoffToClassic = false
local turtlePoints
local lastPickup
local lastLayoutKey
local logDirty = true
```

把 `60-62` 行的 `Print` 替换为：

```lua
local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffdb4e97GuildBankshui|r：" .. msg)
end
```

- [ ] **Step 5: 分类使用归一化结果**：把 `132` 行替换为：

```lua
		info.category = Categories.Classify(Locale.Normalize(entry))
```

- [ ] **Step 6: 中文提示与错误**：把 `145` 行 `TabName` 的 fallback 替换为：

```lua
	return info and info.name or string.format(L.Tab, tab)
```

把 `201-203` 行的 `Error` 保持签名不变；把 `235-237`、`244-246` 行两处消息替换为：

```lua
		Error(string.format(L.CannotWithdraw, TabName(entry.tab)))
```

- [ ] **Step 7: 加入日志格式化函数**：把下面整段插入到 `TotalCount` 函数之后（`192` 行前）：

```lua
---------------------------------------------------------------------------------------------------
-- guild bank logs (GuildBank.log / GuildBank.moneyLog, loaded by Turtle on bank open)
---------------------------------------------------------------------------------------------------

local function MoneyString(copper)
	copper = tonumber(copper) or 0
	local gold = math.floor(copper / 10000)
	local silver = math.floor(math.mod(copper, 10000) / 100)
	local bronze = math.mod(copper, 100)
	local text = ""
	if gold > 0 then text = text .. gold .. "|cffd7b845" .. L.Gold .. "|r" end
	if silver > 0 then text = text .. " " .. silver .. "|cff979697" .. L.Silver .. "|r" end
	if bronze > 0 then text = text .. " " .. bronze .. "|cffa05a39" .. L.Copper .. "|r" end
	if text == "" then text = "0" .. L.Copper end
	return text
end

local function ItemLogLine(line)
	local quality = line.quality or 1
	local color = ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
	local name = line.name or L.Unknown
	local count = (line.count or 1) > 1 and (" x" .. line.count) or ""
	local link = "|Hitem:" .. tostring(line.item) .. ":" .. (line.enchant or 0) .. ":" ..
		(line.randomProperty or 0) .. ":0:0:0:0:0:0|h" .. color.hex .. "[" .. name .. "]|h|r" .. count
	return date("%Y-%m-%d %H:%M", line.stamp) .. "  " .. (line.player or "?") .. "  " ..
		(L.Action[line.action] or "?") .. "  " .. link
end

local function MoneyLogLine(line)
	return date("%Y-%m-%d %H:%M", line.stamp) .. "  " .. (line.player or "?") .. "  " ..
		(L.Action[line.action] or "?") .. "  " .. MoneyString(line.money)
end

local function SortedLog(tbl)
	local out = {}
	for _, line in ipairs(tbl or {}) do table.insert(out, line) end
	table.sort(out, function(a, b) return (a.stamp or 0) > (b.stamp or 0) end)
	return out
end

local function LogLines(kind)
	local lines = {}
	if kind == "money" then
		for _, line in ipairs(SortedLog(GuildBank.moneyLog)) do table.insert(lines, MoneyLogLine(line)) end
	elseif db.view == "all" then
		local all = {}
		for tab = 1, NumTabs() do
			for _, line in ipairs(SortedLog(GuildBank.log and GuildBank.log[tab])) do table.insert(all, line) end
		end
		for _, line in ipairs(SortedLog(all)) do table.insert(lines, ItemLogLine(line)) end
	else
		local tab = GuildBank.currentTab or 1
		for _, line in ipairs(SortedLog(GuildBank.log and GuildBank.log[tab])) do table.insert(lines, ItemLogLine(line)) end
	end
	return lines
end
```

- [ ] **Step 8: 刷新日志面板**：把下面整段插入到 `Refresh()` 函数之前：

```lua
local function RefreshLog()
	logDirty = false
	if not frame or not frame:IsShown() or db.pane == "items" then return end
	frame.log:Clear()
	if not GuildBank.ready then
		frame.log:AddMessage(L.LogLoading)
		return
	end
	local isMoney = db.pane == "moneyLog"
	frame.logTitle:Show()
	frame.logTitle:SetText(isMoney and L.MoneyLog or
		(db.view == "all" and L.ItemLog .. " - " .. L.AllTabs or L.ItemLog .. " - " .. TabName(GuildBank.currentTab or 1)))
	local lines = LogLines(isMoney and "money" or "item")
	if table.getn(lines) == 0 then
		frame.log:AddMessage(L.NoLog)
	else
		for _, line in ipairs(lines) do frame.log:AddMessage(line) end
	end
	Skin.MessageFrame(frame.log)
end

local function ResizeForPane()
	if db.pane == "items" then return end
	frame:SetWidth(math.max(620, STYLE.minWidth))
	frame:SetHeight(430)
	frame:SetScale(1)
end
```

- [ ] **Step 9: 在 `Refresh()` 开头分流**：把 `655-657` 行替换为：

```lua
local function Refresh()
	dirty = false
	elapsed = 0
	if not frame:IsShown() then return end
	if db.pane ~= "items" then
		frame.content:Hide()
		frame.log:Show()
		RefreshLog()
		ResizeForPane()
		UpdateFooter()
		return
	end
	frame.content:Show()
	frame.log:Hide()
	frame.logTitle:Hide()
```

- [ ] **Step 10: 中文标题与空提示**：把 `660-661` 行替换为：

```lua
	local guildName = GetGuildInfo("player")
	frame.title:SetText(L.Title .. (guildName and ("  |cff999999" .. guildName .. "|r") or ""))
```

把 `720` 行替换为：

```lua
	frame.empty:SetText(table.getn(entries) == 0 and empty == 0 and L.Loading or "")
```

- [ ] **Step 11: 中文搜索框**：把 `744` 行 `placeholder:SetText(SEARCH or "Search")` 替换为：

```lua
	placeholder:SetText(L.Search)
```
并把 `733` 行之后加入 `Skin.EditBox(box)`（在 `SetBackdrop(box, ...)` 之后调用）。

- [ ] **Step 12: 创建日志控件和两个工具栏按钮**：在 `CreateWindow()` 中，把 `866-872` 行替换为：

```lua
	local moneyLogButton = ToolbarButton(frame, IMG .. "Info", L.MoneyLog, L.MoneyLog, function()
		db.pane = db.pane == "moneyLog" and "items" or "moneyLog"
		MarkDirty()
		logDirty = true
	end)
	moneyLogButton:SetPoint("RIGHT", close, "LEFT", -11, 0)
	Skin.Frame(moneyLogButton)

	local itemLogButton = ToolbarButton(frame, IMG .. "Bank", L.ItemLog, L.ItemLog, function()
		db.pane = db.pane == "itemLog" and "items" or "itemLog"
		MarkDirty()
		logDirty = true
	end)
	itemLogButton:SetPoint("RIGHT", moneyLogButton, "LEFT", -8, 0)
	Skin.Frame(itemLogButton)

	local classic = ToolbarButton(frame, IMG .. "Bank", L.BankWindow, L.BankWindowTip, ShowClassic)
	classic:SetPoint("RIGHT", itemLogButton, "LEFT", -8, 0)
	Skin.Frame(classic)

	local info = ToolbarButton(frame, IMG .. "Info", L.HelpTitle, L.Help, function() end)
	info:SetPoint("RIGHT", classic, "LEFT", -8, 0)
	Skin.Frame(info)
```

在 `frame.empty` 的定义之后插入：

```lua
	frame.logTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.logTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + 2, -(pad + STYLE.headerHeight + 6))
	frame.logTitle:SetText(L.ItemLog)
	frame.logTitle:Hide()

	frame.log = CreateFrame("ScrollingMessageFrame", "GuildBankshuiLogFrame", frame, "GuildBankFrameLogTemplate")
	frame.log:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -(pad + STYLE.headerHeight + 26))
	frame.log:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad + STYLE.footerHeight + 8)
	frame.log:SetFont("Fonts\\FRIZQT__.TTF", 12)
	frame.log:SetMaxLines(512)
	frame.log:Hide()
	frame.log:SetScript("OnMouseWheel", function() ChatFrame_OnMouseWheel(arg1) end)
	frame.log:SetScript("OnHyperlinkClick", function() ChatFrame_OnHyperlinkShow(arg1, arg2, arg3) end)
```

在 `close` 按钮创建后加入 `Skin.Frame(close)`；在 `deposit`/`withdraw` 按钮创建后加入 `Skin.Button(deposit)` / `Skin.Button(withdraw)`；在 `CreateTabButton` 返回前加入 `Skin.Frame(b)`（标签按钮用 normal texture 当图标，不能走 `Skin.Button`）；在 `GetGroupFrame` 创建后加入 `Skin.Frame(g)`。

把 `909`/`916` 行的按钮文本替换为 `L.Deposit` / `L.Withdraw`。

- [ ] **Step 13: 皮肤主窗口与 OnUpdate**：在 `CreateWindow()` 的 `SetBackdrop(frame, ...)` 之后加入：

```lua
	Skin.Frame(frame, 0.9)
```

把 `838-844` 行的 `OnUpdate` 替换为：

```lua
	frame:SetScript("OnUpdate", function()
		elapsed = elapsed + (arg1 or 0)
		if dirty or (pending and elapsed >= 1) then Refresh() end
		if logDirty and db.pane ~= "items" then RefreshLog() end
	end)
```

- [ ] **Step 14: 标签按钮在金币日志下不可用**：在 `TabButton_OnClick()` 开头加入：

```lua
	if db.pane == "moneyLog" then return end
```

在 `UpdateFooter()` 的 `b:Show()` 前加入：

```lua
		b:SetAlpha(db.pane == "moneyLog" and 0.4 or 1)
```

- [ ] **Step 15: 包装日志追加函数**：在 `InstallHooks()` 的 `for` 循环之后加入：

```lua
	for _, name in ipairs({ "AppendLog", "AppendMoneyLog" }) do
		local original = GuildBank[name]
		if type(original) == "function" then
			GuildBank[name] = function(self, a, b)
				local r = original(self, a, b)
				logDirty = true
				MarkDirty()
				return r
			end
		end
	end
```

- [ ] **Step 16: 中文斜杠命令**：把 `Slash()` 整体替换为：

```lua
local function Slash(msg)
	local _, _, cmd, value = string.find(string.lower(msg or ""), "^%s*(%S*)%s*(.-)%s*$")
	local number = tonumber(value)
	if cmd == "on" or cmd == "off" then
		db.enabled = cmd == "on"
		Print(L.Chat.On)
		if not db.enabled then Print(L.Chat.Off) end
	elseif cmd == "columns" and number then
		db.columns = math.max(8, math.min(30, math.floor(number)))
		Print(string.format(L.Chat.Columns, db.columns))
		MarkDirty()
	elseif cmd == "size" and number then
		db.itemSize = math.max(24, math.min(48, math.floor(number)))
		Print(string.format(L.Chat.Size, db.itemSize))
		MarkDirty()
	elseif cmd == "all" or cmd == "tab" then
		SetView(cmd)
	elseif cmd == "log" then
		if value == "item" then db.pane = "itemLog"
		elseif value == "money" then db.pane = "moneyLog"
		else db.pane = "items" end
		Print(string.format(L.Chat.Pane, db.pane))
		MarkDirty()
		logDirty = true
	elseif cmd == "skin" then
		db.skin = value == "bagshui" and "bagshui" or "auto"
		Print(string.format(L.Chat.Skin, db.skin))
		MarkDirty()
	elseif cmd == "reset" then
		db.left, db.top = nil, nil
		PlaceWindow()
		Print(L.Chat.Reset)
	else
		for _, line in ipairs(L.HelpLines) do Print(string.format(line, db.columns, db.columns, db.itemSize, db.itemSize)) end
	end
end
```
（`string.format` 多出的参数会被 Lua 忽略，因此每行帮助都可以安全使用同一组参数。）

- [ ] **Step 17: 让皮肤模式生效**：在 `loader` 的 `for key, value in pairs(DEFAULTS)` 循环之后加入 `Skin.SetMode(db.skin)`；并把 `Slash()` 的 `skin` 分支中的 `MarkDirty()` 之后加入 `ReloadUI()`，让 `/gbshui skin` 立即生效。

- [ ] **Step 18: 导出测试 API**：把 `1021-1028` 行的导出表替换为：

```lua
GuildBankshui = {
	Refresh = function() if frame then Refresh() end end,
	SetQuery = function(text) if frame then frame.search:SetText(text or "") end end,
	SetView = SetView,
	SetPane = function(pane) db.pane = pane; MarkDirty(); logDirty = true end,
	LogLines = LogLines,
	Collect = function() return Collect() end,
	ShowClassic = function() ShowClassic() end,
	ShowOwn = function() ShowOwn() end,
}
```

- [ ] **Step 19: 更新 `.toc`**：把 `GuildBankshui.toc` 整体替换为：

```toc
## Interface: 11200
## Title: GuildBankshui
## Notes: |cffdb4e97公会银行整理大师|r|n乌龟服公会银行窗口：分类、搜索、全部标签、物品与金币日志，并自动适配 pfUI。
## Author: medarrow
## Version: 1.1.0
## X-Website: https://github.com/novaeye/GuildBankshui
## X-License: MIT
## OptionalDeps: Bagshui, pfUI, GW2_UI
## SavedVariables: GuildBankshuiDB

Layout.lua
Locale.lua
Categories.lua
Skin.lua
GuildBankshui.lua
```

- [ ] **Step 20: 运行测试并修复**：`& $LUA tools/test.lua`，预期 0 failed。若出现 `GuildBankFrameLogTemplate` 相关错误，确认 mock 的 `CreateFrame` 会忽略未知模板（现有实现已忽略）。

- [ ] **Step 21: 提交**：`& 'D:\Git\bin\git.exe' -C . add GuildBankshui.lua GuildBankshui.toc tools/mockwow.lua tools/fakebank.lua tools/test.lua; & 'D:\Git\bin\git.exe' -C . commit -m "feat: Chinese UI, guild bank logs and pfUI skin"`

---

### Task 4: 文档回填与完整验证

**Files:**
- Modify: `CHANGELOG.md`
- Modify: `README.md`（Features / Using it / Slash commands）
- Modify: `tools/test.lua`（补齐日志/皮肤检查已在 Task 1-3 加入）

- [ ] **Step 1: 更新 `CHANGELOG.md`**：在文件顶部 `# Changelog` 之后插入：

```markdown
## [1.1.0] - 2026-12-19

### Added
- Chinese UI text throughout the addon, including category names and slash command feedback.
- Item and money log views inside the GuildBankshui window, with pfUI styling when pfUI is loaded.
- `/gbshui log items|item|money` and `/gbshui skin auto|bagshui`.

[1.1.0]: https://github.com/novaeye/GuildBankshui/releases/tag/v1.1.0
```

- [ ] **Step 2: 更新 `README.md`**：把 Features 列表最后一项之后追加：

```markdown
- Chinese interface (all in-game text) with zhCN category normalization.
- Built-in item and money log views; pfUI skin is detected and applied automatically.
```

把 Using it 表格中银行图标一行替换为两行：

```markdown
| Log buttons (top right) | Item log (per tab or all tabs) and money log |
| Bank icon (top right) | Turtle's own window, for tab settings and buying tabs |
```

把 Slash commands 代码块替换为：

```text
/gbshui on | off        use this window or Turtle's
/gbshui columns <8-30>  item slots per line (default 14)
/gbshui size <24-48>    slot size (default 35)
/gbshui tab | all       show the selected tab or every tab
/gbshui log items|item|money  switch item view, item log or money log
/gbshui skin auto|bagshui     choose automatic pfUI skin or the original style
/gbshui reset           move the window back to the middle
```

- [ ] **Step 3: 运行完整离线测试**：`& $LUA tools/test.lua`，预期输出 `X passed, 0 failed (<Lua version>)`。

- [ ] **Step 4: 语法检查所有 Lua 文件**：对每个 `*.lua` 执行 `& $LUA -e "assert(loadfile([[<file>]]))"`，预期无输出且退出码 0。

- [ ] **Step 5: 提交**：`& 'D:\Git\bin\git.exe' -C . add CHANGELOG.md README.md; & 'D:\Git\bin\git.exe' -C . commit -m "docs: document 1.1.0 Chinese UI, logs and pfUI skin"`

---

### Task 5: 推送到 GitHub

**Files:** none (git operations only)

- [ ] **Step 1: 检查状态**：`& 'D:\Git\bin\git.exe' -C . status --short --branch`，预期 `## main` 且工作区干净。

- [ ] **Step 2: 检查与远程的差异**：`& 'D:\Git\bin\git.exe' -C . fetch origin main`；`& 'D:\Git\bin\git.exe' -C . log --oneline --left-right origin/main...main`。如果左侧有提交，说明远程有新提交，先停止并向用户报告差异和冲突文件，等待再次确认后才强推；不要直接执行 Step 4。

- [ ] **Step 3: 常规推送**：`& 'D:\Git\bin\git.exe' -C . push origin main`，预期 `main -> main` 成功。

- [ ] **Step 4: 仅在用户再次确认远程分叉可覆盖时执行**：`& 'D:\Git\bin\git.exe' -C . push --force-with-lease origin main`。

- [ ] **Step 5: 验证远程**：`& 'D:\Git\bin\git.exe' -C . status --short --branch`，预期 `## main...origin/main` 且无领先/落后提交。

---

## Self-review notes

- Spec coverage: 中文化（Task 1/3/4）、日志（Task 3/4）、pfUI（Task 2/3/4）、Git（Task 5）均有对应任务。
- `Layout.lua` 按 spec 不改动；日志不写入 SavedVariables。
- 所有新增函数签名（`Locale.Normalize`、`Locale.Group`、`Skin.*`、`LogLines`、`SetPane`）在测试和使用处一致。

## Post-implementation update (1.1.1)

- 用户反馈日志按钮图标重复、逻辑不清，且物品名仍是英文（Turtle 的 `ShowLog` 才调用 `GetItemInfo` 本地化）。因此日志按钮与 `/gbshui log` 入口已暂时禁用，内部日志代码保留待重新设计。
- `Skin.CloseButton` 使用 `pfUI.api.SkinCloseButton` 处理关闭按钮；`ShowClassic` 改用持续的 `handoffToClassic` 标记并显式 `GuildBankFrame:Show()`。
- 1.1.2：用户反馈原始窗口仍不显示，根因是 `turtlePoints` 丢失时 `RestoreTurtleWindow()` 静默 no-op，窗口仍在屏幕外；现增加默认 `CENTER` 锚点兜底，并只在交接时显示窗口。pfUI 皮肤不再覆盖物品格和分组框，避免亮色边框与 Bagshui 风格不符。
- 1.1.3：用户 dump 显示实际离屏锚点为 `TOPLEFT/-2770/-2768`，不是插件自己的 `-2000/-2000` 哨兵；离屏判断改为检查真实屏幕边界，覆盖任意越界位置。
- 1.1.4：按用户截图对照 Bagshui 源码，物品格改用其 pfUI 皮肤参数：图标/背景 texcoord 内缩、WHITE8X8 1px 边框、普通/空格默认灰边、Flat-InnerGlow、描边计数文字、更紧凑间距和不透明窗口背景。
