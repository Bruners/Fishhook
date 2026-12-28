local _, ns = ...

local LureData = {}
ns.LureData = LureData

-- Classic/Forever temporary fishing lures ordered highest bonus first.
LureData.LURES = {
	{ itemID = 6533,  bonus = 100, duration = 600, reqSkill = 100, defaultName = "Aquadynamic Fish Attractor" },
	{ itemID = 34861, bonus = 100, duration = 600, reqSkill = 100, defaultName = "Sharpened Fish Hook" },
	{ itemID = 6532,  bonus = 75,  duration = 600, reqSkill = 100, defaultName = "Bright Baubles" },
	{ itemID = 7307,  bonus = 75,  duration = 600, reqSkill = 100, defaultName = "Flesh Eating Worm" },
	{ itemID = 6530,  bonus = 50,  duration = 600, reqSkill = 50,  defaultName = "Nightcrawlers" },
	{ itemID = 6811,  bonus = 50,  duration = 600, reqSkill = 50,  defaultName = "Aquadynamic Fish Lens" },
	{ itemID = 6529,  bonus = 25,  duration = 600, reqSkill = 1,   defaultName = "Shiny Bauble" },
}

-- Known temporary weapon enchant IDs produced by Classic/Forever lures.
LureData.ENCHANT_BONUSES = {
	[263] = 25,  -- Shiny Bauble
	[264] = 50,  -- Nightcrawlers
	[265] = 75,  -- Bright Baubles / Flesh Eating Worm
	[266] = 100, -- Aquadynamic Fish Attractor
	[3868] = 100, -- Sharpened Fish Hook
}

-- Fallback itemID per enchantID for post-/reload lure name and icon resolution.
LureData.ENCHANT_TO_ITEM_ID = {
	[263] = 6529,  -- Shiny Bauble
	[264] = 6530,  -- Nightcrawlers
	[265] = 6532,  -- Bright Baubles
	[266] = 6533,  -- Aquadynamic Fish Attractor
	[3868] = 34861, -- Sharpened Fish Hook
}

-- Known Classic/Forever fishing pole bonus values (used for gear swap scoring and tooltip breakdown).
LureData.POLES = {
	[6256]  = { bonus = 0 },  -- Fishing Pole
	[6365]  = { bonus = 5 },  -- Strong Fishing Pole
	[12225] = { bonus = 3 },  -- Blump Family Fishing Pole
	[6366]  = { bonus = 15 }, -- Darkwood Fishing Pole
	[6367]  = { bonus = 20 }, -- Big Iron Fishing Pole
	[19022] = { bonus = 25 }, -- Nat Pagle's Extreme Angler FC-5000
	[19970] = { bonus = 35 }, -- Arcanite Fishing Pole
	[4598]  = { bonus = 5 },  -- Gobber's Fishing Pole
}

-- Known Fishing spell IDs across Classic/Forever ranks and modern client mappings.
LureData.FISHING_SPELL_IDS = {
	[7620]   = true,
	[7731]   = true,
	[7732]   = true,
	[18248]  = true,
	[33095]  = true,
	[131474] = true,
	[131476] = true,
	[131490] = true,
}

LureData.FISHING_SPELL_LIST = { 7620, 7731, 7732, 18248, 33095, 131474, 131476, 131490 }
LureData.FISHING_SKILL_LINE_ID = 356

function LureData:IsFishingPoleItem(itemID)
	if not (itemID and C_Item and C_Item.GetItemInfoInstant) then
		return false
	end
	local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
	local weaponClass = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
	local poleSubclass = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
	return classID == weaponClass and subClassID == poleSubclass
end
