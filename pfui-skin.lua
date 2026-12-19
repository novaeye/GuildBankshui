-- Optional pfUI skinning for GuildBankshui's money buttons and close button.
-- Kept separate from Bagshui runtime skin values used by item slots.

GuildBankshuiPfuiSkin = {}
local Skin = GuildBankshuiPfuiSkin

local function api()
	if not pfUI or not pfUI.api then return nil end
	if type(IsAddOnLoaded) == "function" and not IsAddOnLoaded("pfUI") then return nil end
	if not pfUI.api.SkinButton or not pfUI.api.SkinCloseButton then return nil end
	return pfUI.api
end

function Skin.Enabled()
	return api() ~= nil
end

function Skin.Button(button)
	if not button or button.pfui_skinned then return end
	local a = api()
	if not a then return end
	a.SkinButton(button, nil, nil, nil, nil, true)
	button.pfui_skinned = true
end

function Skin.CloseButton(button, parent, offsetX, offsetY)
	if not button or button.pfui_skinned then return end
	local a = api()
	if not a then return end
	button:SetNormalTexture(nil)
	button:SetPushedTexture(nil)
	button:SetHighlightTexture(nil)
	a.SkinCloseButton(button, parent, offsetX, offsetY)
	button.pfui_skinned = true
end
