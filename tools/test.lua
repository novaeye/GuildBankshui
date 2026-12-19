-- Offline checks for GuildBankshui. From the addon folder:
--   C:\Tools\Lua\lua50.exe tools\test.lua   (and lua51.exe)

MOCK_BAGSHUI = true
Bagshui = {
	components = {
		Bags = {},
		Util = {
			GetFullTexturePath = function(path)
				local _, count = string.gsub(path, "\\", "")
				if count > 1 then return path end
				return "Interface\\AddOns\\Bagshui\\Images\\" .. path
			end,
		},
	},
	environment = {
		BsSkin = {
			itemSlotIconTexCoord = { 0.08, 0.92, 0.08, 0.92 },
			itemSlotIconAnchor = 1,
			itemSlotBackgroundTexCoord = { 0.13, 0.87, 0.13, 0.87 },
			itemSlotBorderTexture = "Interface\\BUTTONS\\WHITE8X8",
			itemSlotEdgeSize = 1,
			itemSlotInset = 0,
			itemSlotBorderAnchor = 2.2632612966601,
			itemSlotBorderAlwaysShow = true,
			itemSlotBorderDefaultColor = { r = 0.4, g = 0.4, b = 0.4, a = 0.5 },
			itemSlotDecorationAnchor = 2,
			itemSlotFont = "Fonts\\Test.TTF",
			itemSlotFontSize = 11,
			itemSlotFontStyle = "OUTLINE",
			itemSlotTextureDimmedOpacity = 0.25,
		},
	},
}
MOCK_PFUI = true
PFUI_CLASS_COLORS = { WARRIOR = { GetRGB = function() return 0.78, 0.61, 0.43 end } }
function UnitClassBase() return "WARRIOR" end
pfUI = {
	api = {
		SkinButton = function(button, cr, cg, cb, icon, disableHighlight)
			button._pfuiButton = true
			button._pfuiColor = { cr, cg, cb }
			button._pfuiHighlightDisabled = disableHighlight
		end,
		SkinCloseButton = function(button, parent, x, y) button._pfuiClose = { parent, x, y } end,
		CreateBackdrop = function(frame) frame._pfuiBackdrop = true end,
		CreateBackdropShadow = function(frame) frame._pfuiShadow = true end,
	},
	env = { C = { disabled = {} } },
	RegisterSkin = function(name, version, callback) pfUI._registered = name callback() end,
}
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
check(M.ButtonFor("Runecloth").border:IsShown(), "common item keeps Bagshui's subtle border")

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
check(GuildBankshuiLocale.Group("Trade Goods") == "商品", "group name is translated")

GuildBankshui.SetView("all")
M.Tick()
local bsSkin = GuildBankshuiBagshuiSkin.Values()
check(bsSkin.borderTexture == "Interface\\BUTTONS\\WHITE8X8", "reads Bagshui runtime border texture")
check(math.abs(GuildBankshuiBagshuiSkin.VisualGap(3) - 7.5265225926602) < 0.001, "visual gap compensates border anchor")
local skinnedButton = M.ButtonFor("Arcanite Bar")
check(skinnedButton.icon._texCoord[1] == 0.08, "item icon uses Bagshui runtime texcoord")
check(skinnedButton.border._backdrop.edgeSize == 1, "item border uses Bagshui runtime edge size")
check(M.ButtonFor("Runecloth").border:IsShown(), "borderAlwaysShow applies to common items")
check(skinnedButton.glow == nil, "no glow texture is created")
check(skinnedButton.count._font[1] == "Fonts\\Test.TTF", "count uses Bagshui runtime font")

local gapParams = { slot = 10, gap = 3, rowGap = 3, groupGap = 6, groupPadding = 0, labelHeight = 2 }
local gapLayout = GuildBankshuiLayout.Compute({
	{ { count = 2 }, { count = 2 } },
	{ { count = 2 } },
}, 4, gapParams)
check(gapLayout.groups[3].y == 17, "row gap separates vertical lines")
local gapOffsetX = GuildBankshuiLayout.SlotOffset({ columns = 2 }, 2, gapParams)
check(gapOffsetX == 13, "slot gap separates adjacent items")
Bagshui = nil
local fallbackSkin = GuildBankshuiBagshuiSkin.Values()
check(fallbackSkin.borderTexture == "Interface\\Tooltips\\UI-Tooltip-Border", "falls back to Classic skin without Bagshui")

GuildBankFrame.shownCount = 0
GuildBankFrame.hiddenCount = 0
GuildBankshui.ShowClassic()
check((GuildBankFrame.shownCount or 0) >= 1, "handoff explicitly shows Turtle's bank window")
check((GuildBankFrame.hiddenCount or 0) == 0, "handoff does not close the bank")
GuildBankFrame:ClearAllPoints()
GuildBankFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -2770, -2768)
GuildBankshui.ShowClassic()
check(GuildBankFrame:GetPoint(1) == "CENTER", "handoff restores center when Turtle's window is off screen")

local deposit = getglobal("GuildBankshuiDepositMoney")
local withdraw = getglobal("GuildBankshuiWithdrawMoney")
check(deposit:GetWidth() == 88 and deposit:GetHeight() == 24, "deposit button is enlarged")
check(withdraw:GetWidth() == 88 and withdraw:GetHeight() == 24, "withdraw button is enlarged")
local _, _, _, depositX, depositY = deposit:GetPoint(1)
check(depositX == 0 and depositY == 6, "money buttons are spaced below the tabs")
check(GuildBankshuiFrame.footer:GetHeight() == 66, "footer is tall enough for the buttons")
check(GuildBankshuiFrame.footer:GetHeight() - 27 - (depositY + 24) >= 8, "money buttons are separated from the tabs")
check(deposit._pfuiButton == true and withdraw._pfuiButton == true, "money buttons use pfUI skin")
check(deposit._pfuiColor[1] == 0.78 and deposit._pfuiColor[2] == 0.61, "money buttons use class-colored borders")
check(deposit._pfuiHighlightDisabled ~= true and withdraw._pfuiHighlightDisabled ~= true, "money buttons highlight borders on hover")
check(GuildBankshuiFrame._pfuiBackdrop == true and GuildBankshuiFrame._pfuiShadow == true, "main window uses pfUI backdrop")
local _, _, _, _, closeY = getglobal("GuildBankshuiCloseButton"):GetPoint(1)
check(closeY <= -14, "top controls have padding from the window edge")
local pfuiCloseCount = 0
for _, child in ipairs(GuildBankshuiFrame._children) do
	if child._pfuiClose then pfuiCloseCount = pfuiCloseCount + 1 end
end
check(pfuiCloseCount == 1, "close button uses pfUI skin")
check(pfUI._registered == "GuildBankshui", "skin registers through pfUI.RegisterSkin")
pfUI = nil
MOCK_PFUI = false
GuildBankshuiPfuiSkin.Apply()
check(deposit._pfuiButton == true, "applying without pfUI leaves existing buttons untouched")

print(string.format("%d passed, %d failed (%s)", passed, failed, _VERSION))
if failed > 0 then os.exit(1) end
