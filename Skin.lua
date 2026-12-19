-- GuildBankshui pfUI skin adapter. No-op unless pfUI is loaded and mode is "auto".

GuildBankshuiSkin = {}
local Skin = GuildBankshuiSkin
local mode = "auto"

function Skin.SetMode(value) mode = value end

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
	if not a then return nil end
	return pfUI.font_default, size or tonumber(config().global.font_size), "OUTLINE"
end

function Skin.BorderColor()
	local a = api()
	if not a then return nil end
	return a.GetStringColor(config().appearance.border.color)
end

function Skin.Frame(frame, transparency)
	if not frame or frame.pfui_skinned then return end
	local a = api()
	if not a then return end
	a.CreateBackdrop(frame, nil, true, transparency)
	a.CreateBackdropShadow(frame)
	frame.pfui_skinned = true
end

function Skin.Button(button)
	if not button or button.pfui_skinned then return end
	local a = api()
	if not a then return end
	a.SkinButton(button, nil, nil, nil, nil, true)
	button.pfui_skinned = true
end

function Skin.EditBox(box)
	if not box or box.pfui_skinned then return end
	Skin.Frame(box)
	local font, size, flags = Skin.Font()
	if font then box:SetFont(font, size, flags) end
	box.pfui_skinned = true
end

function Skin.MessageFrame(frame)
	if not frame or frame.pfui_skinned then return end
	Skin.Frame(frame)
	local font, size, flags = Skin.Font()
	if font then frame:SetFont(font, size, flags) end
	frame.pfui_skinned = true
end
