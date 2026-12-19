-- GuildBankshui: a Bagshui-style window for Turtle WoW's guild bank.
--
-- Turtle's guild bank (Interface\FrameXML\Turtle_GuildBankUI) keeps every tab's items in GuildBank.items and
-- talks to the server through GuildBank:Send(). This addon draws its own window from that data: items sorted
-- into Bagshui's category groups, a search box, a tab bar and the bank's money. Turtle's window stays open
-- but is moved off screen, because its code (bag click hooks, cursor item, popups) checks that it is visible.
-- Withdrawing, depositing and splitting send the same messages Turtle's own slots send.
--
-- Plain Lua 5.0 and the stock 1.12 API.

if not (GuildBank and GuildBankFrame and GuildBank.Send) then
	DEFAULT_CHAT_FRAME:AddMessage("|cffdb4e97GuildBankshui|r: " .. GuildBankshuiLocale.L.NotFound)
	return
end

local Layout = GuildBankshuiLayout
local Categories = GuildBankshuiCategories
local Locale = GuildBankshuiLocale
local Skin = GuildBankshuiSkin
local L = Locale.L

local MAX_TABS = 5
local MAX_SLOTS = 98
local IMG = "Interface\\AddOns\\GuildBankshui\\Images\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SOLID_BORDER = "Interface\\BUTTONS\\WHITE8X8"
local DEFAULT_BORDER = { 0.4, 0.4, 0.4, 0.5 }
local INNER_GLOW = "Interface\\Buttons\\UI-ActionButton-Border"
if type(IsAddOnLoaded) == "function" and IsAddOnLoaded("Bagshui") then
	INNER_GLOW = "Interface\\AddOns\\Bagshui\\Images\\ItemSlot\\Flat-InnerGlow"
end

local DEFAULTS = {
	enabled = true,   -- replace Turtle's window
	columns = 14,     -- item slots per line (the bank tab is 14 wide)
	itemSize = 35,    -- Bagshui's default slot size
	view = "tab",     -- "tab" (current tab) or "all" (every tab at once)
	pane = "items",   -- "items", "itemLog" or "moneyLog"
	skin = "auto",    -- "auto" (follow pfUI) or "bagshui"
}

-- Bagshui's default skin and settings.
local STYLE = {
	windowBg = { 0.090, 0.085, 0.090, 0.99 },
	windowBorder = { 0.900, 0.850, 0.900, 0.98 },
	groupBg = { 0.090, 0.085, 0.090, 0.95 },
	groupBorder = { 0.900, 0.850, 0.900, 0.5 },
	label = { 1, 1, 1, 0.8 },
	editBg = { 0, 0, 0, 0.25 },
	editBorder = { 0.5, 0.5, 0.5, 0.5 },
	padding = 8,
	headerHeight = 22,
	footerHeight = 46,
	minWidth = 400,
	dimmed = 0.25,
	layout = { gap = 2, groupGap = 8, groupPadding = 0, labelHeight = 14 },
}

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
local logDirty = true

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffdb4e97GuildBankshui|r：" .. msg)
end

local function MarkDirty()
	dirty = true
end

---------------------------------------------------------------------------------------------------
-- item data
---------------------------------------------------------------------------------------------------

local scanTip = CreateFrame("GameTooltip", "GuildBankshuiScanTip", nil, "GameTooltipTemplate")
local infoCache = {}

-- Tooltip text (lower case) and whether any line is red, which is how the client marks what this character
-- can't use. Bagshui tints those items red; so does this window.
local function ScanTooltip(link)
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	scanTip:SetHyperlink(link)
	local lines, unusable = {}, false
	for i = 1, scanTip:NumLines() do
		for _, side in ipairs({ "Left", "Right" }) do
			local text = getglobal("GuildBankshuiScanTipText" .. side .. i)
			if text and text:IsShown() and text:GetText() then
				table.insert(lines, string.lower(text:GetText()))
				local r, g, b = text:GetTextColor()
				if r > 0.9 and g < 0.2 and b < 0.2 then unusable = true end
			end
		end
	end
	scanTip:Hide()
	return table.concat(lines, "\n"), unusable
end

local function ItemLink(item)
	return "item:" .. item.itemID .. ":" .. (item.enchant or 0) .. ":" .. (item.randomProperty or 0) .. ":0"
end

local function BuildEntry(tab, slot, item)
	local link = ItemLink(item)
	local entry = { tab = tab, slot = slot, item = item, count = item.count or 1, link = link }
	local name, _, quality, _, itemType, subType, _, equipLoc, texture = GetItemInfo(item.itemID)
	if not name then
		-- not in the item cache yet; Turtle requests it when the bank loads, the periodic refresh picks it up
		entry.uncached = true
		entry.name = ""
		entry.quality = -1
		entry.texture = "Interface\\Icons\\INV_Misc_QuestionMark"
		entry.category = "Uncategorized"
		return entry
	end
	if item.nameIfSuffix and item.nameIfSuffix ~= "0" and item.nameIfSuffix ~= "" then
		name = item.nameIfSuffix
	end
	entry.name = name
	entry.quality = quality
	entry.type = itemType
	entry.subType = subType
	entry.equipLoc = equipLoc
	entry.texture = texture

	local info = infoCache[link]
	if not info then
		local tooltip, unusable = ScanTooltip(link)
		info = { tooltip = tooltip, unusable = unusable }
		infoCache[link] = info
	end
	entry.tooltip = info.tooltip
	entry.unusable = info.unusable
	if not info.category then
		info.category = Categories.Classify(Locale.Normalize(entry))
	end
	entry.category = info.category
	return entry
end

local function NumTabs()
	return GuildBank.tabs and GuildBank.tabs.numTabs or 0
end

local function TabName(tab)
	local info = GuildBank.tabs and GuildBank.tabs.info and GuildBank.tabs.info[tab]
	return info and info.name or string.format(L.Tab, tab)
end

local function TabsInView()
	local tabs = {}
	local numTabs = NumTabs()
	if db.view == "all" then
		for tab = 1, numTabs do table.insert(tabs, tab) end
	elseif GuildBank.currentTab and GuildBank.currentTab <= numTabs then
		table.insert(tabs, GuildBank.currentTab)
	end
	return tabs
end

local function Collect()
	local entries, empty, pending = {}, 0, false
	for _, tab in ipairs(TabsInView()) do
		local used = 0
		for slot, item in pairs(GuildBank.items[tab] or {}) do
			if type(item) == "table" and item.guid and item.guid ~= 0 and item.itemID and item.itemID ~= 0 then
				local entry = BuildEntry(tab, slot, item)
				if entry.uncached then pending = true end
				table.insert(entries, entry)
				used = used + 1
			end
		end
		empty = empty + math.max(0, MAX_SLOTS - used)
	end
	return entries, empty, pending
end

local function Matches(entry)
	if query == "" then return true end
	if entry.empty then return false end
	return string.find(string.lower(entry.name or ""), query, 1, true) ~= nil
end

local function TotalCount(entry)
	local total = 0
	for tab = 1, NumTabs() do
		for _, item in pairs(GuildBank.items[tab] or {}) do
			if type(item) == "table" and item.itemID == entry.item.itemID and item.nameIfSuffix == entry.item.nameIfSuffix then
				total = total + (item.count or 1)
			end
		end
	end
	return total
end

---------------------------------------------------------------------------------------------------
-- guild bank logs (GuildBank.log / GuildBank.moneyLog, loaded by Turtle on bank open)
---------------------------------------------------------------------------------------------------

local function MoneyString(copper)
	copper = tonumber(copper) or 0
	local gold = math.floor(copper / 10000)
	local silver = math.floor(math.mod(copper, 10000) / 100)
	local bronze = math.mod(copper, 100)
	local text = ""
	if gold > 0 then text = text .. "|cffd7b845" .. gold .. L.Gold .. "|r" end
	if silver > 0 then text = text .. " |cff979697" .. silver .. L.Silver .. "|r" end
	if bronze > 0 then text = text .. " |cffa05a39" .. bronze .. L.Copper .. "|r" end
	if text == "" then text = "0" .. L.Copper end
	return text
end

local function ItemLogLine(line)
	-- Disabled pending redesign: Turtle's ShowLog calls GetItemInfo(line.item) to replace
	-- the server-side English name; this direct table read currently keeps that English name.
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
	table.sort(out, function(a, b)
		if (a.stamp or 0) ~= (b.stamp or 0) then return (a.stamp or 0) > (b.stamp or 0) end
		return (a.player or "") > (b.player or "")
	end)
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

local function RefreshLog()
	logDirty = false
	if not frame or not frame:IsShown() or db.pane == "items" then return end
	frame.log:Clear()
	local isMoney = db.pane == "moneyLog"
	frame.logTitle:Show()
	frame.logTitle:SetText(isMoney and L.MoneyLog or
		(db.view == "all" and L.ItemLog .. " - " .. L.AllTabs or L.ItemLog .. " - " .. TabName(GuildBank.currentTab or 1)))
	if not GuildBank.ready then
		frame.log:AddMessage(L.LogLoading)
		return
	end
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

---------------------------------------------------------------------------------------------------
-- actions: the same server messages Turtle's slots send
---------------------------------------------------------------------------------------------------

local function Locked(tab)
	return GuildBank:TabIsLocked(tab)
end

local function Error(msg)
	UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1, 1, UIERRORS_HOLD_TIME)
end

-- The bag item on the cursor: Turtle's record (set by its container click hook, and holding the split count),
-- else the last PickupContainerItem() (bag addons such as Bagshui pick up items without Blizzard's click code).
local function CursorBagItem()
	if not CursorHasItem() then return nil end
	local c = GuildBank.cursorItem
	if c.from == "bag" and c.tab and c.slot and c.count and c.count > 0 then
		return c.tab, c.slot, c.count
	end
	if lastPickup then
		local _, count = GetContainerItemInfo(lastPickup.bag, lastPickup.slot)
		if count and count < 0 then count = 1 end
		return lastPickup.bag, lastPickup.slot, count or 1
	end
	return nil
end

-- Deposit the bag item on the cursor into the tab in view (the current tab in the all-tabs view);
-- the server picks the free slot. Returns true when there was something to deposit.
local function DepositCursorItem()
	local bag, slot, count = CursorBagItem()
	if not bag then return false end
	local tab = GuildBank.currentTab or 1
	GuildBank:Send("DepositItem:" .. bag .. ":" .. slot .. ":" .. tab .. ":0:" .. count)
	ClearCursor()
	GuildBank:ResetAction()
	lastPickup = nil
	return true
end

local function Withdraw(entry, count)
	if Locked(entry.tab) then
		Error(string.format(L.CannotWithdraw, TabName(entry.tab)))
		return
	end
	GuildBank:Send("WithdrawItem:" .. entry.tab .. ":" .. entry.slot .. ":0:0:" .. (count or entry.count))
end

-- Put a bank item on Turtle's cursor; a click on a bag slot then withdraws it there.
local function PickUp(entry, count, from)
	if Locked(entry.tab) then
		Error(string.format(L.CannotWithdraw, TabName(entry.tab)))
		return
	end
	GuildBankFrameCursorItemFrameTexture:SetTexture(entry.texture)
	GuildBank.cursorItem.tab = entry.tab
	GuildBank.cursorItem.slot = entry.slot
	GuildBank.cursorItem.from = from or "bank"
	GuildBank.cursorItem.count = count or entry.count
	GuildBank.cursorFrame:Show()
end

local function TurtleCursorHasBankItem()
	return GuildBank:CursorHasBankItem() or GuildBank:CursorHasSplitItem()
end

-- With a bank item on Turtle's cursor, picking a bag slot withdraws into it. Blizzard's bag buttons get that
-- from Turtle's own hook; bag addons that call PickupContainerItem() directly get it here.
local pickupContainerItem = PickupContainerItem
PickupContainerItem = function(bag, slot)
	if frame and frame:IsShown() and TurtleCursorHasBankItem() and not CursorHasItem() then
		local c = GuildBank.cursorItem
		GuildBank:Send("WithdrawItem:" .. c.tab .. ":" .. c.slot .. ":" .. bag .. ":" .. slot .. ":" .. c.count)
		GuildBank:ResetAction()
		return
	end
	pickupContainerItem(bag, slot)
	if CursorHasItem() then
		lastPickup = { bag = bag, slot = slot }
	else
		lastPickup = nil
	end
end

---------------------------------------------------------------------------------------------------
-- window pieces
---------------------------------------------------------------------------------------------------

local function SetBackdrop(f, bg, border, edgeFile, edgeSize, inset)
	f:SetBackdrop({
		bgFile = WHITE,
		edgeFile = edgeFile or "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 8,
		edgeSize = edgeSize or 16,
		insets = { left = inset or 4, right = inset or 4, top = inset or 4, bottom = inset or 4 },
	})
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
	f:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
end

local function ShowTooltip(owner, title, lines)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title, 1, 1, 1)
	for _, line in ipairs(lines or {}) do
		GameTooltip:AddLine(line, 0.8, 0.8, 0.8, 1)
	end
	GameTooltip:Show()
end

local function ToolbarButton(parent, texture, title, tip, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(16)
	b:SetHeight(16)
	b:SetNormalTexture(texture)
	b:GetNormalTexture():SetVertexColor(0.8, 0.8, 0.8)
	b:SetHighlightTexture(texture)
	b:GetHighlightTexture():SetBlendMode("ADD")
	b:GetHighlightTexture():SetAlpha(0.5)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function() ShowTooltip(this, title, { tip }) end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

---------------------------------------------------------------------------------------------------
-- item slot buttons
---------------------------------------------------------------------------------------------------

local buttons = {}
local groupFrames = {}
local skinnedFrames = {}
local closeButton

local function ItemButton_OnEnter()
	local entry = this.entry
	if not entry then return end
	if entry.empty then
		ShowTooltip(this, string.format(L.EmptySlots, entry.count), {
			string.format(L.EmptySlotsTip, TabName(GuildBank.currentTab or 1)),
		})
		return
	end
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
	if entry.uncached then
		GameTooltip:SetText(string.format(L.LoadingItem, entry.item.itemID), 1, 1, 1)
	else
		GameTooltip:SetHyperlink(entry.link)
	end
	local total = TotalCount(entry)
	if total > 1 then
		GameTooltip:AddLine(string.format(L.InBank, total), 1, 1, 1, 1)
	end
	GameTooltip:AddLine(TabName(entry.tab), 0.6, 0.6, 0.6)
	if Locked(entry.tab) then
		GameTooltip:AddLine(L.CannotWithdrawTip, 1, 0.2, 0.2)
	end
	GameTooltip:Show()
end

local function SplitStack(button, split)
	if button.entry and split and split > 0 then
		PickUp(button.entry, split, "split")
	end
end

local function ItemButton_OnClick()
	local entry = this.entry
	if not entry then return end
	local button = arg1

	-- a bag item on the cursor goes into the bank, whatever was clicked
	if DepositCursorItem() then return end

	if entry.empty then
		if TurtleCursorHasBankItem() then GuildBank:ResetAction() end
		return
	end

	if button == "RightButton" then
		if TurtleCursorHasBankItem() then
			GuildBank:ResetAction()
		else
			Withdraw(entry)
		end
		return
	end

	if IsShiftKeyDown() then
		if ChatFrameEditBox:IsVisible() and not entry.uncached then
			local color = ITEM_QUALITY_COLORS[entry.quality]
			local hex = color and color.hex or "|cffffffff"
			ChatFrameEditBox:Insert(hex .. "|H" .. entry.link .. "|h[" .. entry.name .. "]|h|r")
		elseif entry.count > 1 then
			this.SplitStack = SplitStack
			OpenStackSplitFrame(entry.count, this, "BOTTOMRIGHT", "TOPRIGHT")
		end
		return
	end

	if IsControlKeyDown() then
		if not entry.uncached then DressUpItemLink(entry.link) end
		return
	end

	if TurtleCursorHasBankItem() then
		-- clicking a slot again puts the item back
		GuildBank:ResetAction()
		return
	end
	PickUp(entry)
end

local function ItemButton_OnDragStart()
	local entry = this.entry
	if entry and not entry.empty and not TurtleCursorHasBankItem() then
		PickUp(entry)
	end
end

local function ItemButton_OnReceiveDrag()
	DepositCursorItem()
end

local function CreateItemButton(index, parent)
	local b = CreateFrame("Button", "GuildBankshuiItem" .. index, parent)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")

	local borderWidth, bagBorder = Skin.BorderMetrics()

	b.background = b:CreateTexture(nil, "BACKGROUND")
	b.background:SetTexture(IMG .. "EmptySlot")
	b.background:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
	b.background:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
	b.background:SetTexCoord(0.13, 0.87, 0.13, 0.87)

	b.icon = b:CreateTexture(nil, "BORDER")
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)

	b.glow = b:CreateTexture(nil, "ARTWORK")
	b.glow:SetTexture(INNER_GLOW)
	b.glow:SetBlendMode("ADD")
	b.glow:SetVertexColor(1, 1, 1, 0)

	b.border = CreateFrame("Frame", nil, b)
	b.border:SetFrameLevel(b:GetFrameLevel() + 3)
	b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -bagBorder, bagBorder)
	b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", bagBorder, -bagBorder)
	b.border:SetBackdrop({
		edgeFile = SOLID_BORDER, edgeSize = borderWidth,
		insets = { left = 0, right = 0, top = 0, bottom = 0 },
	})

	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
	b.count:SetJustifyH("RIGHT")
	local font, size, flags = Skin.Font(12)
	b.count:SetFont(font or "Fonts\\FRIZQT__.TTF", size or 12, flags or "OUTLINE")
	b.count:SetShadowColor(0, 0, 0, 0.75)
	b.count:SetShadowOffset(1, -1)

	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	b:GetHighlightTexture():SetBlendMode("ADD")

	b:SetScript("OnClick", ItemButton_OnClick)
	b:SetScript("OnEnter", ItemButton_OnEnter)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", ItemButton_OnDragStart)
	b:SetScript("OnReceiveDrag", ItemButton_OnReceiveDrag)
	return b
end

local function UpdateItemButton(b, entry, size)
	b.entry = entry
	b:SetWidth(size)
	b:SetHeight(size)
	local _, bagBorder = Skin.BorderMetrics()
	local glowAnchor = 14 + bagBorder + 4
	b.glow:ClearAllPoints()
	b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -glowAnchor, glowAnchor)
	b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", glowAnchor, -glowAnchor)

	b.border:Show()
	if entry.empty then
		b.icon:Hide()
		b.glow:SetVertexColor(1, 1, 1, 0)
		b.border:SetBackdropBorderColor(DEFAULT_BORDER[1], DEFAULT_BORDER[2], DEFAULT_BORDER[3], DEFAULT_BORDER[4])
		b.count:SetText(entry.count)
	else
		b.icon:SetTexture(entry.texture)
		b.icon:Show()
		b.count:SetText(entry.count > 1 and entry.count or "")
		local color = ITEM_QUALITY_COLORS[entry.quality or 1]
		if entry.quality and entry.quality >= 2 and color then
			b.border:SetBackdropBorderColor(color.r, color.g, color.b, 1)
			b.glow:SetVertexColor(color.r, color.g, color.b, 0.4)
		else
			b.border:SetBackdropBorderColor(DEFAULT_BORDER[1], DEFAULT_BORDER[2], DEFAULT_BORDER[3], DEFAULT_BORDER[4])
			b.glow:SetVertexColor(1, 1, 1, 0)
		end
		local locked = Locked(entry.tab)
		SetDesaturation(b.icon, locked and 1 or 0)
		if locked then
			b.icon:SetVertexColor(0.5, 0.5, 0.5)
		elseif entry.unusable then
			b.icon:SetVertexColor(1, 0, 0)
		else
			b.icon:SetVertexColor(1, 1, 1)
		end
	end
	b:SetAlpha(Matches(entry) and 1 or STYLE.dimmed)
	b:Show()
end

local function GetGroupFrame(index, parent)
	local g = groupFrames[index]
	if not g then
		g = CreateFrame("Frame", nil, parent)
		SetBackdrop(g, STYLE.groupBg, STYLE.groupBorder, nil, 12, 3)
		g.label = g:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		g.label:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 2, 1)
		g.label:SetJustifyH("LEFT")
		g.label:SetHeight(12)
		g.label:SetTextColor(STYLE.label[1], STYLE.label[2], STYLE.label[3], STYLE.label[4])
		groupFrames[index] = g
	end
	return g
end

---------------------------------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------------------------------

local tabButtons = {}

local OFFSCREEN_POINT = "TOPRIGHT"
local OFFSCREEN_X, OFFSCREEN_Y = -2000, -2000

local function DefaultTurtleWindow()
	GuildBankFrame:ClearAllPoints()
	GuildBankFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

local function TurtleWindowOnScreen()
	local left = GuildBankFrame:GetLeft()
	local right = GuildBankFrame:GetRight()
	local bottom = GuildBankFrame:GetBottom()
	local top = GuildBankFrame:GetTop()
	local screenW = GetScreenWidth and GetScreenWidth() or 0
	local screenH = GetScreenHeight and GetScreenHeight() or 0
	if not left or not right or not bottom or not top or screenW == 0 or screenH == 0 then
		return true
	end
	return not (right <= 0 or left >= screenW or top <= 0 or bottom >= screenH)
end

local function HideTurtleWindow()
	if turtlePoints then return end
	local keepOriginal = TurtleWindowOnScreen()
	local saved = {}
	for i = 1, GuildBankFrame:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = GuildBankFrame:GetPoint(i)
		table.insert(saved, { point, relativeTo, relativePoint, x, y })
	end
	turtlePoints = keepOriginal and table.getn(saved) > 0 and saved or nil
	GuildBankFrame:ClearAllPoints()
	GuildBankFrame:SetPoint(OFFSCREEN_POINT, UIParent, "BOTTOMLEFT", OFFSCREEN_X, OFFSCREEN_Y)
end

local function RestoreTurtleWindow(show)
	GuildBankFrame:ClearAllPoints()
	if turtlePoints then
		for _, p in ipairs(turtlePoints) do
			GuildBankFrame:SetPoint(p[1], p[2], p[3], p[4], p[5])
		end
	end
	turtlePoints = nil
	local point = GuildBankFrame:GetPoint(1)
	if not point or not TurtleWindowOnScreen() then DefaultTurtleWindow() end
	if show then
		GuildBankFrame:SetAlpha(1)
		GuildBankFrame:Show()
	end
end

local function ShowClassic()
	classicThisVisit = true
	handoffToClassic = true
	frame:Hide()
	RestoreTurtleWindow(true)
end

local function ShowOwn()
	classicThisVisit = false
	handoffToClassic = false
	-- Turtle's bag click hooks only deposit and withdraw while its bank tab (not a log) is selected
	if GuildBank.BottomTab ~= 1 then
		PanelTemplates_SetTab(GuildBankFrame, 1)
		GuildBankFrameBottomTab_OnClick(1)
	end
	HideTurtleWindow()
	frame:Show()
	MarkDirty()
end

local function SetView(view)
	db.view = view
	MarkDirty()
end

local function TabButton_OnClick()
	if db.pane == "moneyLog" then return end
	local id = this:GetID()
	if id == 0 then
		SetView("all")
	else
		local turtleTab = getglobal("GuildBankFrameGuildTab" .. id)
		-- GuildBankFrameTab_OnClick() reads arg1; a right click there opens the GM tab settings in Turtle's window
		arg1 = "LeftButton"
		GuildBankFrameTab_OnClick(id)
		if turtleTab and turtleTab.unlocked then
			SetView("tab")
		end
	end
	GameTooltip:Hide()
	MarkDirty()
end

local function TabButton_OnEnter()
	local id = this:GetID()
	if id == 0 then
		ShowTooltip(this, L.AllTabs, { L.AllTabsTip })
		return
	end
	local turtleTab = getglobal("GuildBankFrameGuildTab" .. id)
	if turtleTab and turtleTab.unlocked then
		local used = 0
		for _, item in pairs(GuildBank.items[id] or {}) do
			if type(item) == "table" and item.guid and item.guid ~= 0 then used = used + 1 end
		end
		local lines = { used .. "/" .. MAX_SLOTS .. " " .. L.Items }
		if Locked(id) then table.insert(lines, "|cffff3333" .. L.CannotWithdrawTip .. "|r") end
		ShowTooltip(this, TabName(id), lines)
	else
		ShowTooltip(this, turtleTab and turtleTab.tooltip or string.format(L.Tab, id), nil)
	end
end

local function CreateTabButton(id, parent)
	local b = CreateFrame("CheckButton", nil, parent)
	b:SetID(id)
	b:SetWidth(24)
	b:SetHeight(24)
	b.icon = b:CreateTexture(nil, "BORDER")
	b.icon:SetAllPoints(b)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	b:GetHighlightTexture():SetBlendMode("ADD")
	b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
	b:GetCheckedTexture():SetBlendMode("ADD")
	b.border = CreateFrame("Frame", nil, b)
	b.border:SetPoint("TOPLEFT", b, "TOPLEFT", -3, 3)
	b.border:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
	b.border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
	b.border:SetBackdropBorderColor(STYLE.groupBorder[1], STYLE.groupBorder[2], STYLE.groupBorder[3], STYLE.groupBorder[4])
	-- the deposit target in the all-tabs view
	b.target = b:CreateTexture(nil, "OVERLAY")
	b.target:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	b.target:SetBlendMode("ADD")
	b.target:SetAllPoints(b)
	b.target:SetVertexColor(0.4, 1, 0.4, 0.6)
	b:SetScript("OnClick", TabButton_OnClick)
	b:SetScript("OnEnter", TabButton_OnEnter)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Skin.Frame(b)
	return b
end

local function UpdateFooter()
	local x = 0
	for id = 0, MAX_TABS do
		local b = tabButtons[id]
		local show, texture = true, IMG .. "Bank"
		if id > 0 then
			local turtleTab = getglobal("GuildBankFrameGuildTab" .. id)
			show = turtleTab and turtleTab:IsShown()
			texture = show and turtleTab:GetNormalTexture() and turtleTab:GetNormalTexture():GetTexture()
		end
		if show then
			b.icon:SetTexture(texture)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", frame.footer, "TOPLEFT", x + 3, -3)
			x = x + 24 + 8
			if id == 0 then
				b:SetChecked(db.view == "all")
				b.target:Hide()
			else
				b:SetChecked(db.view == "tab" and GuildBank.currentTab == id)
				if db.view == "all" and GuildBank.currentTab == id then b.target:Show() else b.target:Hide() end
			end
			b:SetAlpha(db.pane == "moneyLog" and 0.4 or 1)
			b:Show()
		else
			b:Hide()
		end
	end

	frame.withdrawals:SetText(GuildBankFrameWithdrawalsTitle and GuildBankFrameWithdrawalsTitle:GetText() or "")
	MoneyFrame_Update("GuildBankshuiMoneyFrame", GuildBank.money or 0)
end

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

	local guildName = GetGuildInfo("player")
	frame.title:SetText(L.Title .. (guildName and ("  |cff999999" .. guildName .. "|r") or ""))

	local entries, empty, waiting = Collect()
	pending = waiting
	local rows = Categories.Build(entries, empty)

	local SL = STYLE.layout
	local p = {
		slot = db.itemSize, gap = SL.gap, groupGap = SL.groupGap,
		groupPadding = SL.groupPadding, labelHeight = SL.labelHeight,
	}
	local chromeHeight = 2 * STYLE.padding + STYLE.headerHeight + STYLE.footerHeight + 8
	local maxHeight = UIParent:GetHeight() * 0.9 - chromeHeight
	local maxColumns = math.floor((UIParent:GetWidth() * 0.95 - 2 * STYLE.padding) / (p.slot + p.gap))
	local layout = Layout.Fit(rows, db.columns, maxColumns, maxHeight, p)

	-- groups and slots
	for _, g in pairs(groupFrames) do g:Hide() end
	local used = 0
	for gi, placed in ipairs(layout.groups) do
		local g = GetGroupFrame(gi, frame.content)
		g:ClearAllPoints()
		g:SetPoint("TOPLEFT", frame.content, "TOPLEFT", placed.x, -placed.y)
		g:SetWidth(placed.width)
		g:SetHeight(placed.height)
		g.label:SetWidth(placed.labelWidth)
		g.label:SetText(placed.group.name)
		g:Show()
		for index, entry in ipairs(placed.group.entries) do
			used = used + 1
			local b = buttons[used]
			if not b then
				b = CreateItemButton(used, frame.content)
				buttons[used] = b
			end
			local ox, oy = Layout.SlotOffset(placed, index, p)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", g, "TOPLEFT", ox, -oy)
			b:SetFrameLevel(g:GetFrameLevel() + 2)
			b.border:SetFrameLevel(b:GetFrameLevel() + 1)
			UpdateItemButton(b, entry, p.slot)
		end
	end
	for i = used + 1, table.getn(buttons) do
		buttons[i].entry = nil
		buttons[i]:Hide()
	end

	local contentWidth = math.max(layout.width, 1)
	local contentHeight = math.max(layout.height, 1)
	frame.content:SetWidth(contentWidth)
	frame.content:SetHeight(contentHeight)
	frame:SetWidth(math.max(contentWidth + 2 * STYLE.padding, STYLE.minWidth))
	frame:SetHeight(contentHeight + chromeHeight)
	-- a bank that still doesn't fit gets smaller instead of running off screen
	local scale = 1
	if contentHeight > maxHeight then scale = math.max(0.5, maxHeight / contentHeight) end
	if frame:GetScale() ~= scale then frame:SetScale(scale) end

	frame.empty:SetText(table.getn(entries) == 0 and empty == 0 and L.Loading or "")

	UpdateFooter()
end

local function SearchBox(parent)
	local box = CreateFrame("EditBox", "GuildBankshuiSearchBox", parent)
	box:SetWidth(150)
	box:SetHeight(18)
	box:SetAutoFocus(false)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetTextInsets(18, 18, 0, 0)
	box:SetMaxLetters(60)
	SetBackdrop(box, STYLE.editBg, STYLE.editBorder, WHITE, 1, 1)
	Skin.EditBox(box)

	local icon = box:CreateTexture(nil, "OVERLAY")
	icon:SetTexture(IMG .. "Search")
	icon:SetWidth(12)
	icon:SetHeight(12)
	icon:SetPoint("LEFT", box, "LEFT", 4, 0)
	icon:SetVertexColor(0.7, 0.7, 0.7)

	local placeholder = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	placeholder:SetPoint("LEFT", box, "LEFT", 18, 0)
	placeholder:SetText(L.Search)

	local clear = CreateFrame("Button", nil, box)
	clear:SetWidth(12)
	clear:SetHeight(12)
	clear:SetPoint("RIGHT", box, "RIGHT", -4, 0)
	clear:SetNormalTexture(IMG .. "Clear")
	clear:GetNormalTexture():SetVertexColor(0.7, 0.7, 0.7)
	clear:SetHighlightTexture(IMG .. "Clear")
	clear:GetHighlightTexture():SetBlendMode("ADD")
	clear:SetScript("OnClick", function()
		box:SetText("")
		box:ClearFocus()
	end)
	Skin.Frame(clear)
	table.insert(skinnedFrames, clear)
	clear:Hide()

	box:SetScript("OnTextChanged", function()
		local text = box:GetText() or ""
		if text == "" then
			clear:Hide()
			if not box.hasFocus then placeholder:Show() end
		else
			clear:Show()
			placeholder:Hide()
		end
		text = string.lower(text)
		text = string.gsub(text, "^%s+", "")
		text = string.gsub(text, "%s+$", "")
		if text ~= query then
			query = text
			MarkDirty()
		end
	end)
	box:SetScript("OnEditFocusGained", function()
		box.hasFocus = true
		placeholder:Hide()
		box:HighlightText()
	end)
	box:SetScript("OnEditFocusLost", function()
		box.hasFocus = false
		box:HighlightText(0, 0)
		if box:GetText() == "" then placeholder:Show() end
	end)
	box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
	box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
	return box
end

local function SavePosition()
	db.left = frame:GetLeft()
	db.top = frame:GetTop()
end

local function PlaceWindow()
	frame:ClearAllPoints()
	if db.left and db.top then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.left, db.top)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

local function CreateWindow()
	frame = CreateFrame("Frame", "GuildBankshuiFrame", UIParent)
	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetWidth(STYLE.minWidth)
	frame:SetHeight(200)
	SetBackdrop(frame, STYLE.windowBg, STYLE.windowBorder)
	Skin.Frame(frame)
	PlaceWindow()
	table.insert(UISpecialFrames, "GuildBankshuiFrame")

	frame:SetScript("OnDragStart", function() this:StartMoving() end)
	frame:SetScript("OnDragStop", function()
		this:StopMovingOrSizing()
		SavePosition()
	end)
	-- a bag item dropped anywhere on the window is deposited
	frame:SetScript("OnMouseUp", function() DepositCursorItem() end)
	frame:SetScript("OnReceiveDrag", function() DepositCursorItem() end)
	frame:SetScript("OnHide", function()
		GameTooltip:Hide()
		GuildBankshuiSearchBox:ClearFocus()
		if GuildBank.cursorFrame:IsShown() then GuildBank:ResetAction() end
		-- closing this window closes the bank, unless it is handing over to Turtle's
		if not handoffToClassic and GuildBankFrame:IsShown() then
			GuildBankFrameCloseButton_OnClick()
		end
	end)
	frame:SetScript("OnUpdate", function()
		elapsed = elapsed + (arg1 or 0)
		if dirty then Refresh() end
		if db.pane == "items" and pending and elapsed >= 1 then Refresh() end
		if logDirty and db.pane ~= "items" then RefreshLog() end
	end)

	local pad = STYLE.padding

	-- header: title, search, toolbar, close
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + 2, -pad - 4)
	frame.title:SetTextColor(1, 1, 1)

	local close = CreateFrame("Button", nil, frame)
	close:SetWidth(18)
	close:SetHeight(18)
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad + 2, -pad + 1)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:GetNormalTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:GetPushedTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
	close:GetHighlightTexture():SetBlendMode("ADD")
	close:GetHighlightTexture():SetTexCoord(0.2, 0.75, 0.25, 0.75)
	close:SetScript("OnClick", function() frame:Hide() end)
	closeButton = close
	Skin.CloseButton(close, frame, -STYLE.padding + 2, -STYLE.padding + 1)

	local classic = ToolbarButton(frame, IMG .. "Bank", L.BankWindow, L.BankWindowTip, ShowClassic)
	classic:SetPoint("RIGHT", close, "LEFT", -11, 0)
	Skin.Frame(classic)
	table.insert(skinnedFrames, classic)

	local info = ToolbarButton(frame, IMG .. "Info", L.HelpTitle, L.Help, function() end)
	info:SetPoint("RIGHT", classic, "LEFT", -8, 0)
	Skin.Frame(info)
	table.insert(skinnedFrames, info)

	frame.search = SearchBox(frame)
	frame.search:SetPoint("RIGHT", info, "LEFT", -14, 0)

	-- content
	frame.content = CreateFrame("Frame", nil, frame)
	frame.content:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -(pad + STYLE.headerHeight + 4))
	frame.content:SetWidth(1)
	frame.content:SetHeight(1)

	frame.empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	frame.empty:SetPoint("TOP", frame, "TOP", 0, -(pad + STYLE.headerHeight + 30))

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

	-- footer: tabs and withdrawals, then money
	frame.footer = CreateFrame("Frame", nil, frame)
	frame.footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", pad, pad)
	frame.footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
	frame.footer:SetHeight(STYLE.footerHeight)

	for id = 0, MAX_TABS do
		tabButtons[id] = CreateTabButton(id, frame.footer)
	end

	frame.withdrawals = frame.footer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.withdrawals:SetPoint("TOPRIGHT", frame.footer, "TOPRIGHT", -2, -9)
	frame.withdrawals:SetJustifyH("RIGHT")

	local money = CreateFrame("Frame", "GuildBankshuiMoneyFrame", frame.footer, "SmallMoneyFrameTemplate")
	money:UnregisterAllEvents()
	money:SetScript("OnEvent", nil)
	money:SetPoint("BOTTOMRIGHT", frame.footer, "BOTTOMRIGHT", 10, 2)

	local deposit = CreateFrame("Button", "GuildBankshuiDepositMoney", frame.footer, "UIPanelButtonTemplate")
	deposit:SetWidth(70)
	deposit:SetHeight(18)
	deposit:SetPoint("BOTTOMLEFT", frame.footer, "BOTTOMLEFT", 0, 0)
	deposit:SetText(L.Deposit)
	deposit:SetScript("OnClick", function() StaticPopup_Show("GUILDBANK_DEPOSIT_MONEY") end)
	Skin.Button(deposit)

	local withdraw = CreateFrame("Button", "GuildBankshuiWithdrawMoney", frame.footer, "UIPanelButtonTemplate")
	withdraw:SetWidth(70)
	withdraw:SetHeight(18)
	withdraw:SetPoint("LEFT", deposit, "RIGHT", 4, 0)
	withdraw:SetText(L.Withdraw)
	withdraw:SetScript("OnClick", function() StaticPopup_Show("GUILDBANK_WITHDRAW_MONEY") end)
	Skin.Button(withdraw)

	-- way back from Turtle's window
	local back = CreateFrame("Button", "GuildBankshuiBackButton", GuildBankFrame, "UIPanelButtonTemplate")
	back:SetWidth(110)
	back:SetHeight(20)
	back:SetPoint("TOPLEFT", GuildBankFrame, "TOPLEFT", 40, -40)
	back:SetText("GuildBankshui")
	back:SetFrameLevel(GuildBankFrame:GetFrameLevel() + 10)
	back:SetScript("OnClick", ShowOwn)
	back:SetScript("OnShow", function() if db and not db.enabled then this:Hide() end end)
end

---------------------------------------------------------------------------------------------------
-- hooks into Turtle's guild bank
---------------------------------------------------------------------------------------------------

local function Wrap(name)
	local original = GuildBank[name]
	if type(original) ~= "function" then return end
	GuildBank[name] = function(self, a, b, c, d)
		local r = original(self, a, b, c, d)
		MarkDirty()
		return r
	end
end

local function InstallHooks()
	for _, name in ipairs({ "UpdateSlot", "UpdateTabs", "UpdateMoney", "UpdateWithdrawalsLeft", "Update" }) do
		Wrap(name)
	end

	for _, name in ipairs({ "AppendLog", "AppendMoneyLog", "Reset" }) do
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

	local onShow = GuildBankFrame_OnShow
	GuildBankFrame_OnShow = function()
		if onShow then onShow() end
		if db.enabled and not classicThisVisit then
			HideTurtleWindow()
			frame:Show()
			MarkDirty()
		end
	end

	local onHide = GuildBankFrame_OnHide
	GuildBankFrame_OnHide = function()
		if onHide then onHide() end
		if not handoffToClassic then RestoreTurtleWindow() end
		classicThisVisit = false
		handoffToClassic = false
		if frame:IsShown() then frame:Hide() end
	end
end

---------------------------------------------------------------------------------------------------
-- settings and slash command
---------------------------------------------------------------------------------------------------

local function Slash(msg)
	local _, _, cmd, value = string.find(string.lower(msg or ""), "^%s*(%S*)%s*(.-)%s*$")
	local number = tonumber(value)
	if cmd == "on" or cmd == "off" then
		db.enabled = cmd == "on"
		Print(db.enabled and L.Chat.On or L.Chat.Off)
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
		Print(L.LogDisabled)
	elseif cmd == "skin" then
		db.skin = value == "bagshui" and "bagshui" or "auto"
		Skin.SetMode(db.skin)
		Print(string.format(L.Chat.Skin, L.SkinNames[db.skin] or db.skin))
		MarkDirty()
		ReloadUI()
	elseif cmd == "reset" then
		db.left, db.top = nil, nil
		PlaceWindow()
		Print(L.Chat.Reset)
	else
		for _, line in ipairs(L.HelpLines) do Print(string.format(line, db.columns, db.columns, db.itemSize, db.itemSize)) end
	end
end

local function ApplySkin()
	if not frame or not db or not Skin.Enabled(db.skin) then return end
	Skin.Frame(frame)
	Skin.EditBox(frame.search)
	Skin.MessageFrame(frame.log)
	for _, b in ipairs(tabButtons) do Skin.Frame(b) end
	for _, f in ipairs(skinnedFrames) do Skin.Frame(f) end
	Skin.CloseButton(closeButton, frame, -STYLE.padding + 2, -STYLE.padding + 1)
	Skin.Button(getglobal("GuildBankshuiDepositMoney"))
	Skin.Button(getglobal("GuildBankshuiWithdrawMoney"))
end

local skinLoader = CreateFrame("Frame")
skinLoader:RegisterEvent("ADDON_LOADED")
skinLoader:SetScript("OnEvent", function()
	if arg1 == "pfUI" then ApplySkin() end
end)

local loader = CreateFrame("Frame")
loader:RegisterEvent("VARIABLES_LOADED")
loader:SetScript("OnEvent", function()
	GuildBankshuiDB = GuildBankshuiDB or {}
	db = GuildBankshuiDB
	for key, value in pairs(DEFAULTS) do
		if db[key] == nil then db[key] = value end
	end
	db.pane = "items"
	Skin.SetMode(db.skin)
	if not frame then
		CreateWindow()
		InstallHooks()
	end
	PlaceWindow()
end)

SLASH_GUILDBANKSHUI1 = "/gbshui"
SLASH_GUILDBANKSHUI2 = "/guildbankshui"
SlashCmdList["GUILDBANKSHUI"] = Slash

-- for tests and macros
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
