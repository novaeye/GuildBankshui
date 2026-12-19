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

function Skin.BorderMetrics()
	local a = api()
	if a and a.GetBorderSize then
		local _, bagBorder = a.GetBorderSize("bags")
		return pfUI.pixel or 1, bagBorder or 1
	end
	return 1, 0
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

function Skin.CloseButton(button, parent, offsetX, offsetY)
	if not button or button.pfui_skinned then return end
	local a = api()
	if not a or not a.SkinCloseButton then return end
	button:SetNormalTexture(nil)
	button:SetPushedTexture(nil)
	button:SetHighlightTexture(nil)
	a.SkinCloseButton(button, parent, offsetX, offsetY)
	button.pfui_skinned = true
end

function Skin.MessageFrame(frame)
	if not frame or frame.pfui_font_skinned then return end
	local font, size, flags = Skin.Font()
	if not font then return end
	frame:SetFont(font, size, flags)
	frame.pfui_font_skinned = true
	Skin.Frame(frame)
end
