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
	LogDisabled = "日志功能暂时关闭，等待重新设计。",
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
	PaneNames = {
		items = "物品", itemLog = "物品日志", moneyLog = "金币日志",
	},
	SkinNames = {
		auto = "自动（跟随 pfUI）", bagshui = "原版 Bagshui 风格",
	},
	HelpLines = {
		"/gbshui on | off  使用本窗口或原始窗口",
		"/gbshui columns <8-30>  每行格子数（当前 %d）",
		"/gbshui size <24-48>  格子大小（当前 %d）",
		"/gbshui tab | all  显示所选标签或全部标签",
		"/gbshui log  日志功能暂时关闭",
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
	["武器"] = "Weapon", ["其它"] = "Miscellaneous", ["杂项"] = "Miscellaneous", ["投射物"] = "Projectile",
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
	{ "坐骑收藏中增加一个新坐骑", "use: adds a mount to the player's mount collection" },
	{ "伙伴收藏中增加一个新伙伴", "use: adds a companion to the player's companion collection" },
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
