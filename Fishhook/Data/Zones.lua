local _, ns = ...

local ZoneData = {}
ns.ZoneData = ZoneData

-- Classic/Forever Azeroth uiMapID database (locale-independent primary keys).
-- raw = Fishbringer raw zoneSkill; displayed min = max(1, raw), 100% no-escape cap = raw + 95.
local BY_MAP_ID = {
	-- Starter Zones (raw = -70 -> min 1, no-escape 25)
	[1411] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper, Slitherskin Mackerel" }, -- Durotar
	[1412] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Mulgore
	[1420] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper, Slitherskin Mackerel" }, -- Tirisfal Glades
	[1426] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Dun Morogh
	[1429] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Elwynn Forest
	[1438] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper, Slitherskin Mackerel" }, -- Teldrassil
	[2521] = { raw = -70, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Zephras Isle (WoW Forever)

	-- Capitals & Low Zones (raw = -20 -> min 1, no-escape 75)
	[1413] = { raw = -20, fish = "Deviate Fish (Wailing Caverns), Longjaw Mud Snapper, Bristle Whisker Catfish" }, -- The Barrens
	[1421] = { raw = -20, fish = "Longjaw Mud Snapper, Bristle Whisker Catfish, Oily Blackmouth" }, -- Silverpine Forest
	[1432] = { raw = -20, fish = "Loch Frenzy, Longjaw Mud Snapper, Bristle Whisker Catfish" }, -- Loch Modan
	[1436] = { raw = -20, fish = "Oily Blackmouth, Firefin Snapper, Longjaw Mud Snapper" }, -- Westfall
	[1439] = { raw = -20, fish = "Oily Blackmouth, Longjaw Mud Snapper, Bristle Whisker Catfish" }, -- Darkshore
	[1453] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Stormwind City
	[1454] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Orgrimmar
	[1455] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Ironforge
	[1456] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Thunder Bluff
	[1457] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Darnassus
	[1458] = { raw = -20, fish = "Brilliant Smallfish, Longjaw Mud Snapper" }, -- Undercity

	-- Tier 2: Early-Mid Zones (raw = 55 -> min 55, no-escape 150)
	[1424] = { raw = 55, fish = "Bristle Whisker Catfish, Oily Blackmouth, Mithril Head Trout" }, -- Hillsbrad Foothills
	[1431] = { raw = 55, fish = "Bristle Whisker Catfish, Mithril Head Trout" }, -- Duskwood
	[1433] = { raw = 55, fish = "Bristle Whisker Catfish, Longjaw Mud Snapper" }, -- Redridge Mountains
	[1437] = { raw = 55, fish = "Oily Blackmouth, Firefin Snapper, Bristle Whisker Catfish" }, -- Wetlands
	[1440] = { raw = 55, fish = "Bristle Whisker Catfish, Oily Blackmouth, Greater Sagefish" }, -- Ashenvale
	[1442] = { raw = 55, fish = "Bristle Whisker Catfish, Mithril Head Trout" }, -- Stonetalon Mountains

	-- Tier 3: Mid-High Zones (raw = 130 -> min 130, no-escape 225)
	[1416] = { raw = 130, fish = "Mithril Head Trout, Greater Sagefish" }, -- Alterac Mountains
	[1417] = { raw = 130, fish = "Mithril Head Trout, Oily Blackmouth, Firefin Snapper" }, -- Arathi Highlands
	[1434] = { raw = 130, fish = "Firefin Snapper, Spotted Yellowtail, Greater Sagefish, Floating Wreckage" }, -- Stranglethorn Vale
	[1435] = { raw = 130, fish = "Spotted Yellowtail, Glossy Mightfish, Redgill" }, -- Swamp of Sorrows
	[1441] = { raw = 130, fish = "Bristle Whisker Catfish, Oily Blackmouth" }, -- Thousand Needles
	[1443] = { raw = 130, fish = "Firefin Snapper, Oily Blackmouth, Mithril Head Trout" }, -- Desolace
	[1445] = { raw = 130, fish = "Spotted Yellowtail, Firefin Snapper, Mithril Head Trout" }, -- Dustwallow Marsh

	-- Tier 4: High-Level Zones (raw = 205 -> min 205, no-escape 300)
	[1422] = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon, Whitefish" }, -- Western Plaguelands
	[1425] = { raw = 205, fish = "Stonescale Eel, Spotted Yellowtail, Redgill, Mithril Head Trout" }, -- The Hinterlands
	[1444] = { raw = 205, fish = "Nightfin Snapper, Stonescale Eel, Spotted Yellowtail, Winter Squid" }, -- Feralas
	[1446] = { raw = 205, fish = "Stonescale Eel, Winter Squid, Glossy Mightfish, Summer Bass" }, -- Tanaris
	[1447] = { raw = 205, fish = "Stonescale Eel, Winter Squid, Nightfin Snapper, Elemental Water" }, -- Azshara
	[1448] = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon, Whitefish" }, -- Felwood
	[1449] = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon" }, -- Un'Goro Crater
	[1450] = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon, Greater Sagefish" }, -- Moonglade

	-- Tier 5: Endgame Zones (raw = 330 -> min 330, no-escape 425)
	[1423] = { raw = 330, fish = "Nightfin Snapper, Sunscale Salmon, Stonescale Eel" }, -- Eastern Plaguelands
	[1428] = { raw = 330, fish = "Sunscale Salmon, Nightfin Snapper" }, -- Burning Steppes
	[1430] = { raw = 330, fish = "Nightfin Snapper, Sunscale Salmon" }, -- Deadwind Pass
	[1451] = { raw = 330, fish = "Nightfin Snapper, Sunscale Salmon" }, -- Silithus
	[1452] = { raw = 330, fish = "Nightfin Snapper, Sunscale Salmon, Whitefish" }, -- Winterspring
}

-- Fishable Classic/Forever dungeons and raids keyed by GetInstanceInfo() instanceID.
local BY_INSTANCE_ID = {
	[36]   = { raw = -20, fish = "Deviate Fish, Brilliant Smallfish, Longjaw Mud Snapper" }, -- The Deadmines
	[43]   = { raw = -20, fish = "Deviate Fish, Longjaw Mud Snapper" }, -- Wailing Caverns
	[48]   = { raw = -20, fish = "Oily Blackmouth, Firefin Snapper" }, -- Blackfathom Deeps
	[189]  = { raw = 130, fish = "Mithril Head Trout, Greater Sagefish" }, -- Scarlet Monastery
	[1001] = { raw = 130, fish = "Mithril Head Trout, Greater Sagefish" }, -- Scarlet Halls
	[1004] = { raw = 130, fish = "Mithril Head Trout, Greater Sagefish" }, -- Scarlet Monastery (split ID)
	[109]  = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon" }, -- Sunken Temple
	[349]  = { raw = 205, fish = "Nightfin Snapper, Sunscale Salmon" }, -- Maraudon
	[309]  = { raw = 330, fish = "Zulian Mudskunk, Gahz'ranka" }, -- Zul'Gurub
	[329]  = { raw = 330, fish = "Nightfin Snapper, Sunscale Salmon, Stonescale Eel" }, -- Stratholme
	[289]  = { raw = 330, fish = "Stonescale Eel, Nightfin Snapper" }, -- Scholomance
	[1007] = { raw = 330, fish = "Stonescale Eel, Nightfin Snapper" }, -- Scholomance (modern ID)
}

-- Locale-safe subzone overrides keyed by numeric areaID (resolved via C_Map.GetAreaInfo).
local SUBZONE_BY_AREA_ID = {
	[297]  = { raw = 205, fallback = "Jaguero Isle", fish = "Stonescale Eel, Winter Squid, Spotted Yellowtail, Floating Wreckage" },
	[718]  = { raw = -20, fallback = "Wailing Caverns", fish = "Deviate Fish, Longjaw Mud Snapper" },
	[719]  = { raw = -20, fallback = "Blackfathom Deeps", fish = "Oily Blackmouth, Firefin Snapper" },
	[1112] = { raw = 330, fallback = "Jademir Lake", fish = "Nightfin Snapper, Stonescale Eel, Winter Squid" },
	[1222] = { raw = 330, fallback = "Hetaera's Clutch", fish = "Winter Squid, Stonescale Eel, Elemental Water Pools" },
	[1227] = { raw = 330, fallback = "Bay of Storms", fish = "Winter Squid, Stonescale Eel, Elemental Water Pools" },
	[1477] = { raw = 205, fallback = "The Temple of Atal'Hakkar", fish = "Nightfin Snapper, Sunscale Salmon" },
	[1977] = { raw = 330, fallback = "Zul'Gurub", fish = "Zulian Mudskunk, Gahz'ranka" },
	[2100] = { raw = 205, fallback = "Maraudon", fish = "Nightfin Snapper, Sunscale Salmon" },
	[3140] = { raw = 330, fallback = "Scalebeard's Cave", fish = "Winter Squid, Stonescale Eel, Elemental Water Pools" },
}

local subzoneNameMap = nil

local function GetSubzoneLookup()
	if subzoneNameMap then
		return subzoneNameMap
	end
	subzoneNameMap = {}
	for areaID, entry in pairs(SUBZONE_BY_AREA_ID) do
		local localizedName = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID) or nil
		if localizedName and localizedName ~= "" then
			subzoneNameMap[string.lower(localizedName)] = entry
		end
		if entry.fallback then
			subzoneNameMap[string.lower(entry.fallback)] = entry
		end
	end
	return subzoneNameMap
end

local function BuildResult(uiMapID, zoneName, subZoneName, rawSkill, fish, source)
	return {
		uiMapID = uiMapID,
		zoneName = zoneName,
		subZoneName = subZoneName,
		rawZoneSkill = rawSkill,
		minSkill = rawSkill and math.max(1, rawSkill) or nil,
		noEscapeSkill = rawSkill and (rawSkill + 95) or nil,
		fish = fish,
		source = source,
	}
end

local function TryLibTourist(uiMapID, zoneName)
	if not LibStub then
		return nil, nil
	end
	local tourist = LibStub("LibTouristClassic-1.0", true) or LibStub("LibTourist-3.0", true)
	if not tourist or not tourist.GetFishingLevel then
		return nil, nil
	end
	local ok, low, high = pcall(tourist.GetFishingLevel, tourist, uiMapID)
	if (not ok or not low) and zoneName and zoneName ~= "" then
		ok, low, high = pcall(tourist.GetFishingLevel, tourist, zoneName)
	end
	if ok and type(low) == "number" and low > 0 then
		if type(high) ~= "number" or high < low then
			high = low + 95
		end
		return low, high
	end
	return nil, nil
end

-- Resolve current player instance, subzone, or zone fishing thresholds cleanly across locales.
function ZoneData:GetCurrentZoneFishingInfo()
	local zoneName = (GetRealZoneText and GetRealZoneText()) or ns.L.UNKNOWN_ZONE
	local subZoneName = (GetSubZoneText and GetSubZoneText()) or ""

	if IsInInstance and IsInInstance() and GetInstanceInfo then
		local instName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
		local inst = instanceID and BY_INSTANCE_ID[instanceID] or nil
		if inst then
			return BuildResult(nil, instName or zoneName, subZoneName, inst.raw, inst.fish, "instance")
		end
		return BuildResult(nil, instName or zoneName, subZoneName, nil, nil, "unknown")
	end

	local uiMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
	local mapInfo = uiMapID and C_Map.GetMapInfo and C_Map.GetMapInfo(uiMapID) or nil
	if mapInfo and mapInfo.name and mapInfo.name ~= "" then
		zoneName = mapInfo.name
	end

	if subZoneName ~= "" then
		local sub = GetSubzoneLookup()[string.lower(subZoneName)]
		if sub then
			return BuildResult(uiMapID, zoneName, subZoneName, sub.raw, sub.fish, "subzone")
		end
	end

	local builtIn = uiMapID and BY_MAP_ID[uiMapID] or nil
	if builtIn then
		return BuildResult(uiMapID, zoneName, subZoneName, builtIn.raw, builtIn.fish, "builtin")
	end

	local touristLow, touristHigh = TryLibTourist(uiMapID, zoneName)
	if touristLow then
		local res = BuildResult(uiMapID, zoneName, subZoneName, touristHigh - 95, nil, "libtourist")
		res.minSkill = touristLow
		res.noEscapeSkill = touristHigh
		return res
	end

	return BuildResult(uiMapID, zoneName, subZoneName, nil, nil, "unknown")
end
