-- Read Bagshui's active skin at runtime so item slots match the player's Bagshui look.
-- Only reads values; never calls Bagshui's button builders or inventory semantics.

GuildBankshuiBagshuiSkin = {}
local Skin = GuildBankshuiBagshuiSkin

local FALLBACK = {
	iconTexCoord = { 0, 1, 0, 1 },
	iconAnchor = 0,
	backgroundTexCoord = { 0, 1, 0, 1 },
	borderTexture = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 16,
	inset = 0,
	borderAnchor = 3,
	borderAlwaysShow = false,
	borderDefaultColor = { r = 1, g = 1, b = 1, a = 1 },
	borderOpacity = 1,
	glowTexture = "Interface\\Buttons\\UI-ActionButton-Border",
	glowAnchor = 14,
	glowOpacity = 0.4,
	decorationAnchor = 2,
	font = nil,
	fontSize = nil,
	fontStyle = "OUTLINE",
	dimmedOpacity = 0.25,
}

function Skin.Ready()
	return type(IsAddOnLoaded) == "function" and IsAddOnLoaded("Bagshui")
		and type(Bagshui) == "table"
		and type(Bagshui.environment) == "table"
		and type(Bagshui.environment.BsSkin) == "table"
		and type(Bagshui.components) == "table"
		and type(Bagshui.components.Bags) == "table"
end

local function texturePath(path)
	if not path or path == "" then return nil end
	if Skin.Ready() and Bagshui.components.Util and type(Bagshui.components.Util.GetFullTexturePath) == "function" then
		return Bagshui.components.Util.GetFullTexturePath(path)
	end
	if string.find(path, "\\", 1, true) then return path end
	return "Interface\\AddOns\\Bagshui\\Images\\" .. path
end

function Skin.Values()
	local fallback = FALLBACK
	if not Skin.Ready() then return fallback end
	local skin = Bagshui.environment.BsSkin
	local color = skin.itemSlotBorderDefaultColor or fallback.borderDefaultColor
	return {
		iconTexCoord = skin.itemSlotIconTexCoord or fallback.iconTexCoord,
		iconAnchor = skin.itemSlotIconAnchor or fallback.iconAnchor,
		backgroundTexCoord = skin.itemSlotBackgroundTexCoord or fallback.backgroundTexCoord,
		borderTexture = texturePath(skin.itemSlotBorderTexture) or fallback.borderTexture,
		edgeSize = skin.itemSlotEdgeSize or fallback.edgeSize,
		inset = skin.itemSlotInset or fallback.inset,
		borderAnchor = skin.itemSlotBorderAnchor or fallback.borderAnchor,
		borderAlwaysShow = skin.itemSlotBorderAlwaysShow == true,
		borderDefaultColor = color,
		borderOpacity = skin.itemSlotBorderOpacity or fallback.borderOpacity,
		glowTexture = texturePath(skin.itemSlotInnerGlowTexture) or fallback.glowTexture,
		glowAnchor = skin.itemSlotInnerGlowAnchor or fallback.glowAnchor,
		glowOpacity = skin.itemSlotInnerGlowOpacity or fallback.glowOpacity,
		decorationAnchor = skin.itemSlotDecorationAnchor or fallback.decorationAnchor,
		font = skin.itemSlotFont,
		fontSize = skin.itemSlotFontSize,
		fontStyle = skin.itemSlotFontStyle or fallback.fontStyle,
		dimmedOpacity = skin.itemSlotTextureDimmedOpacity or fallback.dimmedOpacity,
	}
end
