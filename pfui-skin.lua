-- GuildBankshui pfUI skin, modeled on TurtleMail/pfui-skin.lua.
-- Registration is the only hook needed in GuildBankshui.lua; all control lookups
-- and skinning happen here through pfUI's RegisterSkin callback.

GuildBankshuiPfuiSkin = {}
local Skin = GuildBankshuiPfuiSkin

local skinRegistered
local watching

local function environment()
	if not pfUI or not pfUI.api or not pfUI.env or not pfUI.env.C then return nil end
	if type(IsAddOnLoaded) == "function" and not IsAddOnLoaded("pfUI") then return nil end
	if not pfUI.api.SkinButton or not pfUI.api.SkinCloseButton then return nil end
	return pfUI
end

local function moneyButtonColor()
	if not PFUI_CLASS_COLORS or type(UnitClassBase) ~= "function" then return nil end
	local classColors = PFUI_CLASS_COLORS[UnitClassBase("player")]
	if not classColors or type(classColors.GetRGB) ~= "function" then return nil end
	return classColors:GetRGB()
end

local function skinMoneyButton(name)
	local button = getglobal(name)
	if not button or button.pfUISkinned then return end
	local r, g, b = moneyButtonColor()
	pfUI.api.SkinButton(button, r, g, b, nil, false)
	button.pfUISkinned = true
end

local function skinCloseButton()
	local button = getglobal("GuildBankshuiCloseButton")
	if not button or button.pfUISkinned then return end
	button:SetNormalTexture(nil)
	button:SetPushedTexture(nil)
	button:SetHighlightTexture(nil)
	pfUI.api.SkinCloseButton(button, getglobal("GuildBankshuiFrame"), -6, -14)
	button.pfUISkinned = true
	local logClose = getglobal("GuildBankshuiLogCloseButton")
	if logClose and not logClose.pfUISkinned then
		logClose:SetNormalTexture(nil)
		logClose:SetPushedTexture(nil)
		logClose:SetHighlightTexture(nil)
		pfUI.api.SkinCloseButton(logClose, getglobal("GuildBankshuiLogFrame"), -6, -8)
		logClose.pfUISkinned = true
	end
end

local function skinMainWindow()
	local frame = getglobal("GuildBankshuiFrame")
	if not frame or frame.pfUISkinned then return end
	pfUI.api.CreateBackdrop(frame, nil, true)
	pfUI.api.CreateBackdropShadow(frame)
	frame.pfUISkinned = true
end

local function skinLogWindow()
	local frame = getglobal("GuildBankshuiLogFrame")
	if not frame or frame.pfUISkinned then return end
	pfUI.api.CreateBackdrop(frame, nil, true)
	pfUI.api.CreateBackdropShadow(frame)
	frame.pfUISkinned = true
end

local function skinLogScrollbar()
	local bar = getglobal("GuildBankshuiLogScrollBar")
	if not bar or bar.pfUISkinned then return end
	pfUI.api.SkinScrollbar(bar)
	bar.pfUISkinned = true
end

local function skinLogButtons()
	-- Bank tabs keep the main window's native icon style; only the view tabs
	-- and the toolbar button get pfUI borders (their LockHighlight marks selection).
	for _, name in ipairs({
		"GuildBankshuiLogTabItems", "GuildBankshuiLogTabMoney",
		"GuildBankshuiLogButton",
	}) do
		skinMoneyButton(name)
	end
end

function Skin.Apply()
	local p = environment()
	if not p then return end
	if p.env.C.disabled and p.env.C.disabled.skin_GuildBankshui == "1" then return end
	skinMainWindow()
	skinLogWindow()
	skinLogScrollbar()
	skinMoneyButton("GuildBankshuiDepositMoney")
	skinMoneyButton("GuildBankshuiWithdrawMoney")
	skinLogButtons()
	skinCloseButton()
end

function Skin.Register()
	if skinRegistered then return end
	local p = environment()
	if not p then
		if not watching then
			watching = true
			local watcher = CreateFrame("Frame")
			watcher:RegisterEvent("ADDON_LOADED")
			watcher:SetScript("OnEvent", function()
				if arg1 == "pfUI" then Skin.Register() end
			end)
		end
		return
	end
	skinRegistered = true
	p:RegisterSkin("GuildBankshui", "vanilla", Skin.Apply)
end
