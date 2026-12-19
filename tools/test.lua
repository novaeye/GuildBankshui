-- Offline checks for GuildBankshui. From the addon folder:
--   C:\Tools\Lua\lua50.exe tools\test.lua   (and lua51.exe)

MOCK_BAGSHUI = true
dofile("tools/setup.lua")
local M = MockWoW

local passed, failed = 0, 0
local function check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. what) end
end
local function lastSent() return M.sent[table.getn(M.sent)] end

M.Open()

check(GuildBankshuiFrame:IsShown(), "window opens with the bank")
local _, rel, _, x = GuildBankFrame:GetPoint(1)
check(x == -2000, "Turtle's window is moved off screen")

-- tab view: tab 1 items plus one stacked empty slot
local buttons = M.Buttons()
check(table.getn(buttons) == table.getn(M.contents[1]) + 1, "tab 1 shows its items and one empty stack (got " .. table.getn(buttons) .. ")")
local empty = buttons[table.getn(buttons)]
for _, b in ipairs(buttons) do if b.entry.empty then empty = b end end
check(empty.entry.empty and empty.entry.count == 98 - table.getn(M.contents[1]), "empty stack counts the free slots")

check(M.GroupOf(M.ButtonFor("Arcanite Bar")) == "商品", "Arcanite Bar is in 商品")
check(M.GroupOf(M.ButtonFor("Gold Dust")) == "垃圾", "gray item is in 垃圾")
check(M.GroupOf(empty) == "空槽", "empty stack is in 空槽")

-- sort: quality first (Nexus Crystal is epic), then name
local tradeGoods = {}
for _, b in ipairs(buttons) do if M.GroupOf(b) == "商品" then table.insert(tradeGoods, b.entry.name) end end
check(tradeGoods[1] == "Nexus Crystal", "best quality sorts first (got " .. tostring(tradeGoods[1]) .. ")")

-- all tabs
GuildBankshui.SetView("all")
M.Tick()
local expected = 0
for _, list in ipairs(M.contents) do expected = expected + table.getn(list) end
check(table.getn(M.Buttons()) == expected + 1, "all-tabs view shows every item")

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
for name, group in pairs(groups) do
	local b = M.ButtonFor(name)
	check(b and M.GroupOf(b) == group, name .. " is in " .. group .. " (got " .. tostring(b and M.GroupOf(b)) .. ")")
end

check(M.ButtonFor("Lionheart Helm").icon._vertex[2] < 0.5, "unusable item is tinted red")
check(M.ButtonFor("Robe of the Archmage").border:IsShown(), "epic item has a quality border")
check(M.ButtonFor("Runecloth").border:IsShown(), "common item keeps a subtle border")

-- search
GuildBankshui.SetQuery("essence")
M.Tick()
check(M.ButtonFor("Greater Eternal Essence"):GetAlpha() == 1, "match stays bright")
check(M.ButtonFor("Living Essence"):GetAlpha() == 1, "every match stays bright")
check(M.ButtonFor("Runecloth"):GetAlpha() < 1, "non-match is dimmed")
GuildBankshui.SetQuery("")
M.Tick()
check(M.ButtonFor("Runecloth"):GetAlpha() == 1, "clearing the search undims")

-- withdraw
local potion = M.ButtonFor("Major Healing Potion")
potion:Fire("OnClick", "RightButton")
check(lastSent() == "WithdrawItem:2:1:0:0:5", "right-click withdraws (sent " .. tostring(lastSent()) .. ")")

M.lockedTab = 2
GuildBank:UpdateWithdrawalsLeft() -- Turtle calls this when rights change
M.Tick()
local before = table.getn(M.sent)
potion:Fire("OnClick", "RightButton")
check(table.getn(M.sent) == before and table.getn(M.errors) > 0, "locked tab refuses withdrawal")
check(potion.icon._desaturated, "locked tab items are grayed")
M.lockedTab = nil

-- pick up, then click a bag slot (bag addons call PickupContainerItem)
local lotus = M.ButtonFor("Black Lotus")
lotus:Fire("OnClick", "LeftButton")
check(GuildBank.cursorItem.from == "bank" and GuildBank.cursorFrame:IsShown(), "click picks up the item")
PickupContainerItem(0, 3)
check(lastSent() == "WithdrawItem:1:13:0:3:3", "bag slot click withdraws there (sent " .. tostring(lastSent()) .. ")")
check(not M.cursor, "the bag item under it is not picked up")

-- deposit a bag item by clicking the window
PickupContainerItem(2, 5)
check(M.cursor ~= nil, "bag item on cursor")
GuildBank.currentTab = 3
M.ButtonFor("Runecloth"):Fire("OnClick", "LeftButton")
check(lastSent() == "DepositItem:2:5:3:0:5", "clicking the bank deposits into the selected tab (sent " .. tostring(lastSent()) .. ")")
check(not M.cursor, "cursor is cleared after depositing")
GuildBank.currentTab = 1

-- split
M.shift = true
M.ButtonFor("Thorium Bar"):Fire("OnClick", "LeftButton")
M.shift = false
check(M.splitOwner and M.splitOwner.SplitStack, "shift-click opens the split frame")
M.splitOwner.SplitStack(M.splitOwner, 7)
check(GuildBank.cursorItem.from == "split" and GuildBank.cursorItem.count == 7, "split puts part of the stack on the cursor")
GuildBank:ResetAction()

-- tab buttons
GuildBankshui.SetView("all")
M.Tick()
local tabButton
for _, r in ipairs(M.regions) do
	if r._kind == "CheckButton" and r._parent == GuildBankshuiFrame.footer and r:GetID() == 2 then tabButton = r end
end
tabButton:Click()
M.Tick()
check(GuildBank.currentTab == 2 and GuildBankshuiDB.view == "tab", "tab button selects the tab")
check(table.getn(M.Buttons()) == table.getn(M.contents[2]) + 1, "tab 2 shows its own items")

-- Turtle's window and back
GuildBankshui.ShowClassic()
check(not GuildBankshuiFrame:IsShown() and GuildBankFrame:IsShown(), "classic view keeps the bank open")
local _, _, _, cx = GuildBankFrame:GetPoint(1)
check(cx == 0, "Turtle's window is back in place")
GuildBankshui.ShowOwn()
check(GuildBankshuiFrame:IsShown(), "back to GuildBankshui")

-- closing
GuildBankshuiFrame:Hide()
check(not GuildBankFrame:IsShown(), "closing the window closes the bank")
local _, _, _, rx = GuildBankFrame:GetPoint(1)
check(rx == 0, "Turtle's window position is restored on close")

-- reopening
M.Open()
check(GuildBankshuiFrame:IsShown(), "reopens on the next visit")

local zh = GuildBankshuiLocale.Normalize({
	name = "强效治疗药水", type = "消耗品", subType = "消耗品",
	tooltip = "使用: 恢复1050到1750点生命值。",
})
check(GuildBankshuiCategories.Classify(zh) == "PotionsHealth", "zhCN health potion normalizes to PotionsHealth")
local mount = GuildBankshuiLocale.Normalize({
	name = "坐骑", type = "杂项", tooltip = "使用：在玩家的坐骑收藏中增加一个新坐骑。",
})
check(GuildBankshuiCategories.Classify(mount) == "Mounts", "zhCN mount tooltip normalizes to Mounts")
local scroll = GuildBankshuiLocale.Normalize({ name = "卷轴：力量 IV", type = "消耗品" })
check(string.find(scroll.name, "^Scroll of", 1) ~= nil, "zhCN scroll prefix normalizes")
check(GuildBankshuiLocale.Group("Trade Goods") == "商品", "group name is translated")
check(not GuildBankshuiSkin.Enabled("auto"), "no pfUI means no skin in offline tests")
check(not GuildBankshuiSkin.Enabled("bagshui"), "bagshui mode disables pfUI skin")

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
GuildBank.log[2] = {
	{ stamp = 1766127605, player = "Zoe", action = 1, item = 12360, name = "Arcanite Bar", quality = 3, count = 1, randomProperty = 0, enchant = 0 },
}
GuildBankshui.SetView("all")
local merged = GuildBankshui.LogLines("item")
check(string.find(merged[1], "Zoe", 1, true) ~= nil, "all-tabs log merges and sorts newest first")
check(string.find(merged[1], "|Hitem:12360:0:0:", 1, true) ~= nil, "log item uses a clickable 1.12 link")
GuildBankshui.SetPane("items")
M.Tick()
GuildBankshui.SetPane("moneyLog")
M.Tick()
GuildBank:AppendMoneyLog("1766127604;Nova;5;99")
M.Tick()
check(string.find(table.concat(GuildBankshuiLogFrame._messages or {}, "\n"), "99", 1, true) ~= nil, "appended money log repaints the log frame")

local images = "Interface\\AddOns\\GuildBankshui\\Images\\"
local infoIcons, bankIcons = 0, 0
for _, child in ipairs(GuildBankshuiFrame._children) do
	if child._normal and child._normal._texture then
		if child._normal._texture == images .. "Info" then infoIcons = infoIcons + 1 end
		if child._normal._texture == images .. "Bank" then bankIcons = bankIcons + 1 end
	end
end
check(infoIcons == 1, "only one Info toolbar icon remains")
check(bankIcons == 1, "only one Bank toolbar icon remains")

GuildBankshui.SetPane("items")
M.Tick()
local errorsBefore = table.getn(MockWoW.errors)
SlashCmdList["GUILDBANKSHUI"]("log money")
check(table.getn(MockWoW.errors) == errorsBefore + 1, "disabled log command prints one message")
check(string.find(MockWoW.errors[table.getn(MockWoW.errors)], "暂时关闭", 1, true) ~= nil, "log command reports it is disabled")
check(GuildBankshuiFrame.logTitle._shown == false, "log command does not open a log pane")

GuildBankFrame.shownCount = 0
GuildBankFrame.hiddenCount = 0
GuildBankshui.ShowClassic()
check((GuildBankFrame.shownCount or 0) >= 1, "handoff explicitly shows Turtle's bank window")
check((GuildBankFrame.hiddenCount or 0) == 0, "handoff does not close the bank")

MOCK_PFUI = true
pfUI = { api = {
	CreateBackdrop = function() end,
	SkinCloseButton = function(button) button._pfuiClose = true end,
} }
GuildBankshuiSkin.SetMode("auto")
local testClose = CreateFrame("Button")
GuildBankshuiSkin.CloseButton(testClose, nil, 0, 0)
check(testClose._pfuiClose == true, "close button uses pfUI close skin")
pfUI = nil
MOCK_PFUI = false

GuildBankFrame:ClearAllPoints()
GuildBankFrame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -2000, -2000)
GuildBankshui.ShowClassic()
local point = GuildBankFrame:GetPoint(1)
check(point == "CENTER", "handoff restores the default center anchor without saved points")

MOCK_PFUI = true
pfUI = { api = {
	CreateBackdrop = function(f) f._pfuiFrame = true end,
	CreateBackdropShadow = function() end,
	SkinButton = function() end,
	SkinCloseButton = function(button) button._pfuiClose = true end,
	GetStringColor = function() return 1, 1, 1, 1 end,
} }
GuildBankshuiSkin.SetMode("auto")
GuildBankshui.SetPane("items")
M.Tick()
local pfuiItemButtons = 0
for _, b in ipairs(M.Buttons()) do if b.pfui_skinned then pfuiItemButtons = pfuiItemButtons + 1 end end
check(pfuiItemButtons == 0, "item slots keep Bagshui-style borders under pfUI")
pfUI = nil
MOCK_PFUI = false

GuildBankFrame:ClearAllPoints()
GuildBankFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -2770, -2768)
GuildBankshui.ShowClassic()
check(GuildBankFrame:GetPoint(1) == "CENTER", "handoff restores center when the saved position is off screen")

local styleSample = M.ButtonFor("Arcanite Bar")
check(styleSample.icon._texCoord and styleSample.icon._texCoord[1] == 0.08, "item icon uses Bagshui's inset texcoord")
check(styleSample.background._texCoord and styleSample.background._texCoord[1] == 0.13, "slot background uses Bagshui's inset texcoord")
check(styleSample.border._backdrop.edgeFile == "Interface\\BUTTONS\\WHITE8X8", "quality border uses pfUI's solid edge")
check(styleSample.border._backdrop.edgeSize <= 2, "quality border is a thin 1px line")
check(styleSample.border._border[4] > 0, "common items keep a subtle border")
check(styleSample.count._font and styleSample.count._font[3] == "OUTLINE", "count text has Bagshui's outline")
local epicSample = M.ButtonFor("Nexus Crystal")
check(epicSample.glow._texture == "Interface\\AddOns\\Bagshui\\Images\\ItemSlot\\Flat-InnerGlow", "glow uses Bagshui's flat texture")
check(epicSample.glow._vertex and epicSample.glow._vertex[4] > 0, "epic items show a subtle glow")
check(GuildBankshuiFrame._bg[4] == 0.99, "window background is opaque like Bagshui")

print(string.format("%d passed, %d failed (%s)", passed, failed, _VERSION))
if failed > 0 then os.exit(1) end
