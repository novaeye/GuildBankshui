-- GuildBankshui log window: displays Turtle's parsed guild bank logs.
-- Reads GuildBank.log[tab] and GuildBank.moneyLog; never parses addon messages itself.

GuildBankshuiLog = {}
local Log = GuildBankshuiLog

local MAX_TABS = 5
local LOG_WIDTH = 480
local LOG_GAP = 8
local STAMP_FORMAT = "%Y-%m-%d %H:%M:%S"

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

local frame, entries, scrollBar
local currentView = "items"
local currentTab = 1
local hooked
local totalLines = 0
local updatingScroll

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
	-- line.name comes from the server and may be in another language; resolve the
	-- client's localized name the same way Turtle's ShowLog does.
	local name, _, quality = GetItemInfo(line.item)
	name = name or line.name or UNKNOWN
	quality = quality or line.quality or 1
	local hex = ITEM_QUALITY_COLORS[quality] and ITEM_QUALITY_COLORS[quality].hex or "|cffffffff"
	local count = line.count and line.count > 1 and (" x" .. line.count) or ""
	return "|Hitem:" .. line.item .. ":" .. (line.enchant or 0) .. ":" ..
		(line.randomProperty or 0) .. ":0:0:0:0:0:0|h" .. hex .. "[" .. name .. "]|h|r" .. count
end

local function ActionColor(action)
	return ACTION_COLORS[action] or "|cffffffff"
end

-- The client's log format strings wrap the timestamp in parentheses.
-- Convert "(YYYY-MM-DD HH:MM:SS)" to "[YYYY-MM-DD HH:MM:SS]".
local function BracketTimestamp(text)
	return string.gsub(text, "%((%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d)%)", "[%1]")
end

-- ScrollingMessageFrame has no "current line" API, so the scroll bar's value
-- is our single source of truth. A larger value means a newer (lower) line:
-- scrolling toward value 0 shows older lines via ScrollUp.
local function SyncScrollBar()
	if not scrollBar then return end
	updatingScroll = true
	scrollBar:SetMinMaxValues(0, math.max(0, totalLines - 1))
	local value = math.max(0, totalLines - 1)
	scrollBar:SetValue(value)
	scrollBar._lastOffset = value
	updatingScroll = nil
end

local function ScrollBy(delta)
	if not scrollBar then return end
	local max = math.max(0, totalLines - 1)
	local value = math.max(0, math.min(max, scrollBar:GetValue() + delta))
	scrollBar:SetValue(value)
end

function Log.Refresh()
	if not frame or not frame:IsShown() then return end
	entries:Clear()
	totalLines = 0
	local function add(text)
		entries:AddMessage(text)
		totalLines = totalLines + 1
	end
	if currentView == "items" then
		local log = GuildBank.log[currentTab]
		if not log or table.getn(log) == 0 then
			add(GUILD_BANK_NO_LOG)
		else
			for _, line in ipairs(log) do
				if line.item then
					local fmt
					if line.action == ACTION_WITHDRAW then fmt = GUILD_BANK_WITHDREW
					elseif line.action == ACTION_DEPOSIT then fmt = GUILD_BANK_DEPOSITED
					elseif line.action == ACTION_DESTROY then fmt = GUILD_BANK_DESTROYED end
					if fmt then
						local text = format(fmt, date(STAMP_FORMAT, line.stamp), line.player, ItemLink(line))
						add(ActionColor(line.action) .. BracketTimestamp(text) .. "|r")
					end
				end
			end
		end
	else
		local log = GuildBank.moneyLog
		if not log or table.getn(log) == 0 then
			add(GUILD_BANK_NO_LOG)
		else
			for _, line in ipairs(log) do
				local fmt
				if line.action == ACTION_UNLOCK_GUILD_BANK then fmt = GUILD_BANK_LOG_UNLOCK_BANK
				elseif line.action == ACTION_UNLOCK_GUILD_TAB_GUILD_MONEY then fmt = GUILD_BANK_LOG_UNLOCK_TAB1
				elseif line.action == ACTION_UNLOCK_GUILD_TAB_PERSONAL_MONEY then fmt = GUILD_BANK_LOG_UNLOCK_TAB2
				elseif line.action == ACTION_WITHDRAW_MONEY then fmt = GUILD_BANK_WITHDREW
				elseif line.action == ACTION_DEPOSIT_MONEY then fmt = GUILD_BANK_DEPOSITED end
				if fmt then
					local text = format(fmt, date(STAMP_FORMAT, line.stamp), line.player, FormatMoney(line.money))
					add(ActionColor(line.action) .. BracketTimestamp(text) .. "|r")
				end
			end
		end
	end
	SyncScrollBar()
end

local function SetSelected(name, selected, checkable)
	local b = getglobal(name)
	if not b then return end
	if checkable and b.SetChecked then b:SetChecked(selected) end
	if selected then
		if type(b.LockHighlight) == "function" then b:LockHighlight() end
	else
		if type(b.UnlockHighlight) == "function" then b:UnlockHighlight() end
	end
end

-- Mirror the main window's tab buttons: show only unlocked tabs, use their
-- icons, and highlight the one whose log is on screen.
local function UpdateBankTabs()
	for i = 1, MAX_TABS do
		local b = getglobal("GuildBankshuiLogBankTab" .. i)
		if b then
			local turtleTab = getglobal("GuildBankFrameGuildTab" .. i)
			if turtleTab and turtleTab:IsShown() then
				local texture = turtleTab:GetNormalTexture()
				b.icon:SetTexture(texture and texture:GetTexture())
				b:SetChecked(currentView == "items" and i == currentTab)
				b:Show()
			else
				b:Hide()
			end
		end
	end
end

local function SetLogView(view)
	currentView = view
	SetSelected("GuildBankshuiLogTabItems", view == "items", false)
	SetSelected("GuildBankshuiLogTabMoney", view == "money", false)
	local bankTabs = getglobal("GuildBankshuiLogBankTabs")
	if bankTabs then
		if view == "items" then bankTabs:Show() else bankTabs:Hide() end
	end
	UpdateBankTabs()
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
	close:SetScript("OnClick", function() Log.Hide() end)

	local bankTabs = CreateFrame("Frame", "GuildBankshuiLogBankTabs", frame)
	bankTabs:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -42)
	bankTabs:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -42)
	bankTabs:SetHeight(28)
	for i = 1, MAX_TABS do
		local b = CreateFrame("CheckButton", "GuildBankshuiLogBankTab" .. i, bankTabs)
		b:SetID(i)
		b:SetWidth(24); b:SetHeight(24)
		b:SetPoint("LEFT", bankTabs, "LEFT", (i - 1) * 32 + 3, 0)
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
		b.border:SetBackdropBorderColor(0.9, 0.85, 0.9, 0.5)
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
	entries:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -26, 10)
	entries:SetMaxLines(512)
	entries:SetFontObject(GameFontNormalSmall)
	entries:SetJustifyH("LEFT")
	entries:EnableMouse(true)
	entries:EnableMouseWheel(true)
	entries:SetFading(false)
	entries:SetTimeVisible(1800)
	entries:SetScript("OnMouseWheel", function() ScrollBy(-arg1) end)

	scrollBar = CreateFrame("Slider", "GuildBankshuiLogScrollBar", frame, "UIPanelScrollBarTemplate")
	scrollBar:SetWidth(16)
	scrollBar:SetPoint("TOPRIGHT", entries, "TOPRIGHT", 20, 0)
	scrollBar:SetPoint("BOTTOMRIGHT", entries, "BOTTOMRIGHT", 20, 0)
	scrollBar:SetMinMaxValues(0, 0)
	scrollBar:SetValueStep(1)
	scrollBar:SetScript("OnValueChanged", function()
		if updatingScroll then return end
		local value = this:GetValue()
		-- No SetScrollOffset in Vanilla: move relative to the last value.
		-- A lower value means older lines, so delta < 0 scrolls up.
		local delta = value - (this._lastOffset or 0)
		if delta < 0 then
			for _ = 1, -delta do entries:ScrollUp() end
		elseif delta > 0 then
			for _ = 1, delta do entries:ScrollDown() end
		end
		this._lastOffset = value
	end)
	entries:SetScript("OnHyperlinkEnter", function()
		local _, _, linktype = string.find(arg1 or "", "^(.-):(.+)$")
		if linktype == "item" then
			GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink(arg1)
			GameTooltip:Show()
		end
	end)
	entries:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)

	SetLogView("items")
end

function Log.Show()
	if not frame then CreateFrameLog() end
	local main = getglobal("GuildBankshuiFrame")
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", main, "TOPRIGHT", LOG_GAP, 0)
	frame:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", LOG_GAP, 0)
	frame:Show()
	SetSelected("GuildBankshuiLogButton", true, false)
	UpdateBankTabs()
	Log.Refresh()
end

function Log.Hide()
	if frame then frame:Hide() end
	SetSelected("GuildBankshuiLogButton", false, false)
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
CreateFrameLog()
frame:Hide()
