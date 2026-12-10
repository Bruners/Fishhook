local _, ns = ...

local VendorData = {}
ns.VendorData = VendorData

local activeWaypoint = nil -- { uiMapID, name, hasNativePin }

-- Classic/Forever lure & fishing supplies vendors keyed by uiMapID (x, y in 0..100 map coordinates).
local VENDORS_BY_MAP_ID = {
	[1411] = { { name = "Zansoa", hub = "Sen'jin Village", x = 56.0, y = 73.4, faction = "Horde" } },
	[1412] = { { name = "Harn Longcast", hub = "Bloodhoof Village", x = 47.5, y = 55.1, faction = "Horde" } },
	[1413] = { { name = "Kilxx", hub = "Ratchet", x = 62.8, y = 38.2, faction = "Neutral" } },
	[1417] = {
		{ name = "Hammon Karwn", hub = "Refuge Pointe", x = 46.5, y = 47.4, faction = "Alliance" },
		{ name = "Keena", hub = "Hammerfall", x = 69.2, y = 33.6, faction = "Horde" },
	},
	[1420] = { { name = "Martine Tramblay", hub = "Brill", x = 65.9, y = 59.6, faction = "Horde" } },
	[1421] = { { name = "Andrew Hilbert", hub = "The Sepulcher", x = 43.2, y = 40.6, faction = "Horde" } },
	[1422] = { { name = "Leonard Porter", hub = "Chillwind Camp", x = 43.1, y = 84.3, faction = "Alliance" } },
	[1423] = { { name = "Jase Farlane", hub = "Light's Hope Chapel", x = 70.9, y = 48.1, faction = "Neutral" } },
	[1424] = {
		{ name = "Lindea Rabonne", hub = "Southshore", x = 51.0, y = 61.0, faction = "Alliance" },
		{ name = "Christoph Jeffcoat", hub = "Tarren Mill", x = 62.3, y = 19.0, faction = "Horde" },
	},
	[1425] = {
		{ name = "Katoom the Angler", hub = "Revantusk Village", x = 80.3, y = 81.5, faction = "Horde" },
		{ name = "Gigget Zipcoil", hub = "Quel'Danil Lodge", x = 34.5, y = 38.6, faction = "Neutral" },
	},
	[1426] = { { name = "Gretta Ganter", hub = "Brewnall Village", x = 31.5, y = 44.7, faction = "Alliance" } },
	[1429] = { { name = "Tharynn Bouden", hub = "Goldshire", x = 41.9, y = 67.1, faction = "Alliance" } },
	[1431] = { { name = "Gunder Thornbush", hub = "Darkshire", x = 73.8, y = 45.1, faction = "Alliance" } },
	[1432] = { { name = "Khara Deepwater", hub = "Thelsamar", x = 40.3, y = 39.3, faction = "Alliance" } },
	[1433] = { { name = "Amy Davenport", hub = "Lakeshire", x = 24.1, y = 47.3, faction = "Alliance" } },
	[1434] = {
		{ name = "Old Man Heming", hub = "Booty Bay", x = 27.4, y = 77.2, faction = "Neutral" },
		{ name = "Nerrist", hub = "Grom'gol Base Camp", x = 32.7, y = 29.2, faction = "Horde" },
	},
	[1435] = { { name = "Banalash", hub = "Stonard", x = 44.4, y = 57.0, faction = "Horde" } },
	[1436] = { { name = "Gina MacGregor", hub = "Sentinel Hill", x = 57.6, y = 54.0, faction = "Alliance" } },
	[1437] = { { name = "Stuart Fleming", hub = "Menethil Harbor", x = 8.0, y = 58.2, faction = "Alliance" } },
	[1438] = { { name = "Nessa Shadowsong", hub = "Rut'theran Village", x = 56.3, y = 92.4, faction = "Alliance" } },
	[1439] = { { name = "Gubber Blump", hub = "Auberdine", x = 36.1, y = 44.9, faction = "Alliance" } },
	[1440] = {
		{ name = "Dalria", hub = "Astranaar", x = 35.1, y = 52.1, faction = "Alliance" },
		{ name = "Wik'Tar", hub = "Zoram'gar Outpost", x = 11.8, y = 34.0, faction = "Horde" },
	},
	[1441] = { { name = "Jandia", hub = "Freewind Post", x = 46.2, y = 51.5, faction = "Horde" } },
	[1442] = { { name = "Kulwia", hub = "Sun Rock Retreat", x = 45.4, y = 59.3, faction = "Horde" } },
	[1443] = { { name = "Mai'Lahii", hub = "Shadowprey Village", x = 22.6, y = 72.0, faction = "Horde" } },
	[1444] = {
		{ name = "Savanne", hub = "Feathermoon Stronghold", x = 31.1, y = 46.1, faction = "Alliance" },
		{ name = "Sheendra Tallgrass", hub = "Camp Mojache", x = 74.5, y = 42.7, faction = "Horde" },
	},
	[1445] = { { name = "\"Dirty\" Michael Crowe", hub = "Theramore Isle", x = 67.4, y = 49.0, faction = "Alliance" } },
	[1446] = { { name = "Gikkix", hub = "Steamwheedle Port", x = 66.6, y = 22.1, faction = "Neutral" } },
	[1447] = { { name = "Blimo Gadgetspring", hub = "The Ruined Reaches", x = 45.2, y = 90.8, faction = "Neutral" } },
	[1453] = { { name = "Catherine Leland", hub = "The Canals", x = 55.0, y = 69.6, faction = "Alliance" } },
	[1454] = { { name = "Shankys", hub = "Valley of Honor", x = 70.0, y = 29.4, faction = "Horde" } },
	[1455] = { { name = "Tansy Puddlefizz", hub = "Forlorn Cavern", x = 48.4, y = 6.4, faction = "Alliance" } },
	[1456] = { { name = "Sewa Mistrunner", hub = "High Rise", x = 55.8, y = 47.0, faction = "Horde" } },
	[1457] = { { name = "Mythrin'dir", hub = "Craftsmen's Terrace", x = 61.0, y = 17.7, faction = "Alliance" } },
	[1458] = { { name = "Lizbeth Cromwell", hub = "Magic Quarter", x = 81.0, y = 30.8, faction = "Horde" } },
}

-- Classic/Forever Fishing Trainers keyed by uiMapID (used for Apprentice/Journeyman training).
local TRAINERS_BY_MAP_ID = {
	[1411] = { { name = "Lau'Tiki", hub = "Sen'jin Village", x = 53.2, y = 81.6, faction = "Horde" } },
	[1412] = { { name = "Uthan Stillwater", hub = "Bloodhoof Village", x = 44.6, y = 60.6, faction = "Horde" } },
	[1420] = { { name = "Clyde Kellen", hub = "Brill", x = 67.2, y = 51.0, faction = "Horde" } },
	[1424] = { { name = "Donald Rabonne", hub = "Southshore", x = 50.8, y = 61.2, faction = "Alliance" } },
	[1425] = { { name = "Katoom the Angler", hub = "Revantusk Village", x = 80.3, y = 81.5, faction = "Horde" } },
	[1426] = { { name = "Paxton Ganter", hub = "Brewnall Village", x = 35.6, y = 40.4, faction = "Alliance" } },
	[1429] = { { name = "Lee Brown", hub = "Goldshire", x = 47.6, y = 62.2, faction = "Alliance" } },
	[1432] = { { name = "Warg Deepwater", hub = "Thelsamar", x = 40.6, y = 39.6, faction = "Alliance" } },
	[1433] = { { name = "Matthew Hooper", hub = "Lakeshire", x = 21.9, y = 51.1, faction = "Alliance" } },
	[1434] = { { name = "Myizz Luckycatch", hub = "Booty Bay", x = 27.6, y = 77.0, faction = "Neutral" } },
	[1437] = { { name = "Harold Riggs", hub = "Menethil Harbor", x = 8.2, y = 58.6, faction = "Alliance" } },
	[1438] = { { name = "Androl Oakhand", hub = "Rut'theran Village", x = 55.9, y = 93.5, faction = "Alliance" } },
	[1443] = { { name = "Lui'Mala", hub = "Shadowprey Village", x = 22.6, y = 72.4, faction = "Horde" } },
	[1445] = { { name = "\"Dirty\" Michael Crowe", hub = "Theramore Isle", x = 69.2, y = 51.8, faction = "Alliance" } },
	[1453] = { { name = "Arnold Leland", hub = "Stormwind City", x = 55.1, y = 69.5, faction = "Alliance" } },
	[1454] = { { name = "Lumak", hub = "Orgrimmar", x = 69.8, y = 29.6, faction = "Horde" } },
	[1455] = { { name = "Grimnur Stonebrand", hub = "Ironforge", x = 48.4, y = 6.4, faction = "Alliance" } },
	[1456] = { { name = "Kah Mistrunner", hub = "Thunder Bluff", x = 56.0, y = 46.8, faction = "Horde" } },
	[1457] = { { name = "Astaia", hub = "Darnassus", x = 47.6, y = 56.6, faction = "Alliance" } },
	[1458] = { { name = "Armand Cromwell", hub = "Undercity", x = 80.8, y = 31.2, faction = "Horde" } },
}

local EXPERT_BOOK_VENDOR = { uiMapID = 1434, name = "Old Man Heming", hub = "Booty Bay", x = 27.4, y = 77.2, faction = "Neutral" }
local ARTISAN_QUEST_NPC = { uiMapID = 1445, name = "Nat Pagle", hub = "Dustwallow Marsh", x = 58.6, y = 59.9, faction = "Neutral" }

local function GetSafePlayerCoords(uiMapID)
	if not (uiMapID and C_Map and C_Map.GetPlayerMapPosition) then
		return nil, nil
	end
	local ok, pos = pcall(C_Map.GetPlayerMapPosition, uiMapID, "player")
	if not ok or not pos then
		return nil, nil
	end
	if issecretvalue and issecretvalue(pos) then
		return nil, nil
	end
	if canaccessvalue and not canaccessvalue(pos) then
		return nil, nil
	end
	if pos.GetXY then
		local x, y = pos:GetXY()
		if type(x) == "number" and type(y) == "number" then
			return x * 100, y * 100
		end
	elseif type(pos.x) == "number" and type(pos.y) == "number" then
		return pos.x * 100, pos.y * 100
	end
	return nil, nil
end

local function PickBestFromList(uiMapID, list)
	if not (uiMapID and list) then
		return nil
	end

	local playerFaction = UnitFactionGroup and UnitFactionGroup("player") or nil
	local best = nil
	local bestDist = math.huge
	local px, py
	local checkedCoords = false

	for _, entry in ipairs(list) do
		if entry.faction == "Neutral" or (playerFaction and entry.faction == playerFaction) then
			if not best then
				best = entry
			else
				if not checkedCoords then
					checkedCoords = true
					px, py = GetSafePlayerCoords(uiMapID)
					if px and py then
						local dx = best.x - px
						local dy = best.y - py
						bestDist = dx * dx + dy * dy
					end
				end
				if px and py then
					local dx = entry.x - px
					local dy = entry.y - py
					local dist = dx * dx + dy * dy
					if dist < bestDist then
						bestDist = dist
						best = entry
					end
				end
			end
		end
	end

	if not best then
		return nil
	end

	return {
		uiMapID = uiMapID,
		name = best.name,
		hub = best.hub,
		x = best.x,
		y = best.y,
		faction = best.faction,
	}
end

local function CopyFixedTarget(entry)
	return {
		uiMapID = entry.uiMapID,
		name = entry.name,
		hub = entry.hub,
		x = entry.x,
		y = entry.y,
		faction = entry.faction,
	}
end

local function GetContinentMapID(uiMapID)
	if not (uiMapID and C_Map and C_Map.GetMapInfo) then
		return nil
	end
	local cur = uiMapID
	for _ = 1, 6 do
		if cur == 1414 or cur == 1415 then
			return cur
		end
		local info = C_Map.GetMapInfo(cur)
		if not (info and info.parentMapID and info.parentMapID ~= cur and info.parentMapID > 0) then
			break
		end
		cur = info.parentMapID
	end
	return nil
end

local CAPITAL_MAP_IDS = {
	[1453] = true,
	[1454] = true,
	[1455] = true,
	[1456] = true,
	[1457] = true,
	[1458] = true,
}

function VendorData:GetZoneLureVendor(uiMapID)
	return PickBestFromList(uiMapID, uiMapID and VENDORS_BY_MAP_ID[uiMapID] or nil)
end

function VendorData:IsNearVendor(vendor, subZoneName)
	if not vendor then
		return false
	end
	if subZoneName and subZoneName ~= "" and vendor.hub and vendor.hub ~= "" then
		if string.lower(subZoneName) == string.lower(vendor.hub) then
			return true
		end
	end
	local px, py = GetSafePlayerCoords(vendor.uiMapID)
	if px and py then
		local threshold = CAPITAL_MAP_IDS[vendor.uiMapID] and 12 or 6
		local dx = vendor.x - px
		local dy = vendor.y - py
		if (dx * dx + dy * dy) <= (threshold * threshold) then
			return true
		end
	end
	return false
end

function VendorData:GetVendorDisplayLabel(vendor, subZoneName, precomputedNear)
	if not vendor then
		return nil
	end
	local isNear = (precomputedNear ~= nil) and precomputedNear or self:IsNearVendor(vendor, subZoneName)
	if isNear or (not vendor.hub) or vendor.hub == "" then
		return vendor.name
	end
	return vendor.hub
end

function VendorData:GetZoneTrainer(uiMapID)
	return PickBestFromList(uiMapID, uiMapID and TRAINERS_BY_MAP_ID[uiMapID] or nil)
end

function VendorData:GetNextTrainingTarget(maxRank, uiMapID)
	if maxRank and maxRank >= 300 then
		return nil
	end
	if maxRank == 150 then
		return CopyFixedTarget(EXPERT_BOOK_VENDOR)
	end
	if maxRank == 225 then
		return CopyFixedTarget(ARTISAN_QUEST_NPC)
	end

	local localTrainer = self:GetZoneTrainer(uiMapID)
	if localTrainer then
		return localTrainer
	end

	local playerFaction = UnitFactionGroup and UnitFactionGroup("player") or nil
	local continentID = GetContinentMapID(uiMapID)
	if playerFaction == "Alliance" then
		local capitalID = (continentID == 1414) and 1457 or 1453
		return self:GetZoneTrainer(capitalID)
	elseif playerFaction == "Horde" then
		local capitalID = (continentID == 1415) and 1458 or 1454
		return self:GetZoneTrainer(capitalID)
	end

	return self:GetZoneTrainer(1434)
end

function VendorData:SetTrainingWaypoint()
	local maxRank = ns.State.runtime.maxRank
	if maxRank and maxRank >= 300 then
		print(ns.L.MSG_TRAIN_MAXED)
		return false
	end
	local uiMapID = ns.State.runtime.zone and ns.State.runtime.zone.uiMapID or nil
	local target = self:GetNextTrainingTarget(maxRank, uiMapID)
	return self:SetWaypoint(target)
end

-- Set TomTom / slash /way and Blizzard native Forever map waypoint for the zone lure vendor.
function VendorData:SetWaypoint(vendor)
	if not vendor then
		local uiMapID = ns.State.runtime.zone and ns.State.runtime.zone.uiMapID or nil
		vendor = self:GetZoneLureVendor(uiMapID)
	end
	if not vendor then
		print(ns.L.MSG_VENDOR_NONE)
		return false
	end

	local title = string.format("%s (%s)", vendor.name, vendor.hub)
	local tomtomHandled = false

	local tomtom = _G.TomTom
	if tomtom and tomtom.AddWaypoint then
		local ok = pcall(tomtom.AddWaypoint, tomtom, vendor.uiMapID, vendor.x / 100, vendor.y / 100, {
			title = title,
			persistent = false,
			minimap = true,
			world = true,
		})
		if ok then
			tomtomHandled = true
		end
	end

	if not tomtomHandled then
		local wayHandler = (hash_SlashCmdList and hash_SlashCmdList["/WAY"])
			or (SlashCmdList and (SlashCmdList["TOMTOM_WAY"] or SlashCmdList["WAY"]))
		if wayHandler then
			pcall(wayHandler, string.format("#%d %.1f %.1f %s", vendor.uiMapID, vendor.x, vendor.y, title))
		end
	end

	local pinLink = nil
	local setNativePin = false
	if (not InCombatLockdown()) and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		if (not C_Map.CanSetUserWaypointOnMap) or C_Map.CanSetUserWaypointOnMap(vendor.uiMapID) then
			local ok, wasSet = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(vendor.uiMapID, vendor.x / 100, vendor.y / 100))
			if ok and (wasSet ~= false) then
				setNativePin = true
				if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
					pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
				end
				if C_Map.GetUserWaypointHyperlink then
					local linkOk, link = pcall(C_Map.GetUserWaypointHyperlink)
					if linkOk and type(link) == "string" and link ~= "" then
						pinLink = link
					end
				end
			end
		end
	end

	activeWaypoint = {
		uiMapID = vendor.uiMapID,
		name = vendor.name,
		hasNativePin = setNativePin,
	}

	if pinLink then
		print(string.format(ns.L.MSG_VENDOR_WAYPOINT_LINK_FMT, vendor.name, vendor.hub, vendor.x, vendor.y, pinLink))
	else
		print(string.format(ns.L.MSG_VENDOR_WAYPOINT_FMT, vendor.name, vendor.hub, vendor.x, vendor.y))
	end
	return true
end

function VendorData:IsWaypointActiveFor(vendor)
	if not (vendor and activeWaypoint) then
		return false
	end
	if activeWaypoint.uiMapID ~= vendor.uiMapID or activeWaypoint.name ~= vendor.name then
		return false
	end
	if activeWaypoint.hasNativePin and C_Map and C_Map.HasUserWaypoint and not C_Map.HasUserWaypoint() then
		activeWaypoint = nil
		return false
	end
	return true
end

function VendorData:CanTargetActiveVendor(vendor, subZoneName, precomputedNear)
	if not vendor or not self:IsWaypointActiveFor(vendor) then
		return false
	end
	if precomputedNear ~= nil then
		return precomputedNear == true
	end
	return self:IsNearVendor(vendor, subZoneName)
end

local function IsSafeAccessibleValue(val)
	if val == nil then
		return false
	end
	if issecretvalue and issecretvalue(val) then
		return false
	end
	if canaccessvalue and not canaccessvalue(val) then
		return false
	end
	return true
end

function VendorData:MarkIfTargeted(vendor)
	if not vendor then
		return false
	end
	local targetName = UnitName and UnitName("target") or nil
	if IsSafeAccessibleValue(targetName) and targetName == vendor.name then
		print(string.format(ns.L.MSG_VENDOR_TARGETED_FMT, vendor.name))
		return true
	end
	print(string.format(ns.L.MSG_VENDOR_OUT_OF_RANGE_FMT, vendor.name))
	return false
end
