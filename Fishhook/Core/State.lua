local _, ns = ...

local State = {}
ns.State = State

local finishedLooting = true

local LURE_BY_ITEM_ID = {}
if ns.LureData and ns.LureData.LURES then
	for _, lure in ipairs(ns.LureData.LURES) do
		LURE_BY_ITEM_ID[lure.itemID] = lure
	end
end

local bagLuresDirty = true
local cachedBagLures = {}
local cachedBagLuresRank = -1
local nextLureCooldownExpiry = 0

local gearBonusDirty = true
local cachedGearBonus = 0
local cachedFishingSpellName = nil
local activeLureBuf = {}

local function SortBagLures(a, b)
	if a.bonus ~= b.bonus then
		return a.bonus > b.bonus
	end
	return a.itemID < b.itemID
end

local function CopyDefaults(dst, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then
				dst[k] = {}
			end
			CopyDefaults(dst[k], v)
		elseif dst[k] == nil or type(dst[k]) ~= type(v) then
			dst[k] = v
		end
	end
end

State.DEFAULTS = {
	enabled = true,
	autoShowWithPole = true,
	hudStyle = "minimal", -- User-chosen default: Minimal (Fishbringer Clean)
	hudScale = 1.0,
	hudLocked = true,
	showCatchesToNext = true,
	showTooltip = true,
	showKeybindHint = true,
	hudRightClickOptions = true,
	showSessionLog = true,

	keybind = "SPACE",
	shiftRecast = true,
	smartJumpFallback = true,
	autoSoftTarget = true,

	autoLureMode = "smart",
	lurePriority = "best",
	lureReapplySeconds = 15,
	lureDisplayMode = "compact",

	gamepadEnabled = true,
	gamepadShowHints = true,
	gamepadGlyphSet = "auto",
	gamepadKeybind = "NONE",

	manualShowOverride = false,
	showMinimapButton = true,
	sessionResetMode = "login",
	minimapAngle = 220,
	position = {
		point = "CENTER",
		relativePoint = "CENTER",
		x = 0,
		y = -180,
	},
}

State.CHAR_DEFAULTS = {
	lastKnownRank = 0,
	catchesSinceSkillUp = 0,
	totalCatches = 0,
	sessionCaught = 0,
	savedCombatGear = {},
	sessionLog = {},
	catchHistory = {
		items = {},
		zones = {},
	},
}

State.runtime = {
	hasFishing = false,
	skillName = nil,
	baseRank = 0,
	maxRank = 0,
	modifier = 0,
	tempPoints = 0,
	gearBonus = 0,
	effectiveSkill = 0,

	hasPole = false,
	poleItemID = nil,
	poleName = nil,
	poleBonus = 0,

	activeLure = nil, -- { bonus, timeLeft, enchantID, name, itemID, icon }
	pendingLure = nil, -- { itemID, bonus, name, count, icon }
	bagLureCount = 0,
	lastAppliedLureBonus = 0,
	lastAppliedLureName = nil,
	lastAppliedLureItemID = nil,
	lastAppliedLureIcon = nil,

	zone = nil,
	lureVendor = nil,
	catchChance = 0,
	catchesToNext = 0,
	skillUpChance = 0,
	sessionCaught = 0,

	isMoving = false,
	inCombat = false,
	isChannelingFishing = false,
	recentFishingChannelAt = 0,
	lastLootEventAt = 0,
	lastSkillUpAt = 0,
	notifiedTrainCap = nil,
	gamepadActive = false,
	inputStyle = 0,
}

local MAX_FISHING_CAP = 300
local MAX_HISTORY_ZONES = 100
local MAX_HISTORY_ITEMS = 250

local function CountTableKeys(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

function State:InitSavedVariables()
	if type(FishhookDB) ~= "table" then
		FishhookDB = {}
	end
	if type(FishhookCharDB) ~= "table" then
		FishhookCharDB = {}
	end
	CopyDefaults(FishhookDB, self.DEFAULTS)
	CopyDefaults(FishhookCharDB, self.CHAR_DEFAULTS)

	if FishhookDB.hudScale < 0.75 or FishhookDB.hudScale > 1.50 then
		FishhookDB.hudScale = 1.0
	end
	if FishhookDB.lureReapplySeconds < 0 or FishhookDB.lureReapplySeconds > 60 then
		FishhookDB.lureReapplySeconds = 15
	end
	if FishhookDB.hudStyle ~= "minimal" and FishhookDB.hudStyle ~= "framed" and FishhookDB.hudStyle ~= "transparent" then
		FishhookDB.hudStyle = "minimal"
	end
	if FishhookDB.lureDisplayMode ~= "compact" and FishhookDB.lureDisplayMode ~= "named" then
		FishhookDB.lureDisplayMode = "compact"
	end
	if FishhookDB.sessionResetMode ~= "login" and FishhookDB.sessionResetMode ~= "zone"
		and FishhookDB.sessionResetMode ~= "pole" and FishhookDB.sessionResetMode ~= "manual" then
		FishhookDB.sessionResetMode = "login"
	end

	self.db = FishhookDB
	self.charDb = FishhookCharDB
end

local lastSessionZoneKey = nil
local combatInterruptedPole = false
local lastKnownHasPole = nil

local function ResolveZoneKey(zone)
	if zone and type(zone.uiMapID) == "number" and zone.uiMapID > 0 then
		return zone.uiMapID
	end
	if zone and zone.source == "instance" and GetInstanceInfo then
		local instID = select(8, GetInstanceInfo())
		if type(instID) == "number" and instID > 0 then
			return "i:" .. instID
		end
	end
	return nil
end

function State:ClearSessionLog()
	self.runtime.sessionCaught = 0
	if self.charDb then
		self.charDb.sessionCaught = 0
		self.charDb.sessionLog = {}
	end
end

function State:StartNewSession()
	if self.db and self.db.sessionResetMode == "manual" then
		self:RestoreSessionOnReload()
		return
	end
	self:ClearSessionLog()
end

function State:RestoreSessionOnReload()
	if self.charDb then
		self.runtime.sessionCaught = self.charDb.sessionCaught or 0
	end
end

function State:SyncSessionZoneKey()
	lastSessionZoneKey = ResolveZoneKey(self.runtime.zone)
end

function State:OnZoneChanged()
	local nextKey = ResolveZoneKey(self.runtime.zone)
	if not nextKey then
		return
	end
	if self.db and self.db.sessionResetMode == "zone" and lastSessionZoneKey ~= nil and nextKey ~= lastSessionZoneKey then
		self:ClearSessionLog()
	end
	lastSessionZoneKey = nextKey
end

function State:OnCombatStartSessionCheck()
	if self.runtime.hasPole then
		combatInterruptedPole = true
	end
end

local function HandlePoleTransition(self, prevHasPole, nowHasPole)
	if (not prevHasPole) and nowHasPole then
		if combatInterruptedPole then
			combatInterruptedPole = false
		elseif self.db and self.db.sessionResetMode == "pole" then
			self:ClearSessionLog()
		end
	elseif prevHasPole and (not nowHasPole) and (not self.runtime.inCombat) and (not InCombatLockdown()) then
		combatInterruptedPole = false
	end
end

function State:ResetHUDPosition()
	self.db.position = {
		point = self.DEFAULTS.position.point,
		relativePoint = self.DEFAULTS.position.relativePoint,
		x = self.DEFAULTS.position.x,
		y = self.DEFAULTS.position.y,
	}
	self:ClearSessionLog()
end

function State:MarkGearBonusDirty()
	gearBonusDirty = true
end

function State:InvalidateFishingSpellCache()
	cachedFishingSpellName = nil
end

-- In WoW Forever, equipped fishing gear (poles, hats, enchants) is not added to GetProfessionInfo's modifier.
function State:GetEquippedFishingGearBonus()
	if not (GetInventoryItemLink and C_Item and C_Item.GetItemStats) then
		return self.runtime.poleBonus or 0
	end
	if not gearBonusDirty then
		return cachedGearBonus
	end
	local total = 0
	for slot = 1, 18 do
		local link = GetInventoryItemLink("player", slot)
		if link then
			local stats = C_Item.GetItemStats(link)
			if stats and stats.ITEM_MOD_FISHING_SHORT then
				total = total + stats.ITEM_MOD_FISHING_SHORT
			end
		end
	end
	cachedGearBonus = total
	gearBonusDirty = false
	return total
end

function State:RefreshSkill()
	local r = self.runtime
	local found = false
	local skillName, baseRank, maxRank, profMod = nil, 0, 0, 0

	-- Primary WoW Forever path: GetProfessions + GetProfessionInfo
	if GetProfessions and GetProfessionInfo then
		local fishingIndex = select(4, GetProfessions())
		if fishingIndex then
			local name, _, rank, maxSkill, _, _, _, modifier = GetProfessionInfo(fishingIndex)
			if rank and maxSkill and maxSkill > 0 then
				found = true
				skillName = name
				baseRank = rank
				maxRank = maxSkill
				profMod = modifier or 0
			end
		end
	end

	-- Fallback path via C_SkillInfo
	if not found and C_SkillInfo then
		local info = C_SkillInfo.GetSkillLineInfoByID and C_SkillInfo.GetSkillLineInfoByID(ns.LureData.FISHING_SKILL_LINE_ID) or nil
		if (not info or not info.rank) and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
			local numLines = C_SkillInfo.GetNumSkillLines() or 0
			local fishingLocalized = self:GetFishingSpellName()
			for i = 1, numLines do
				local line = C_SkillInfo.GetSkillLineInfo(i)
				if line and not line.isHeader and (line.skillID == ns.LureData.FISHING_SKILL_LINE_ID or line.name == fishingLocalized) then
					info = line
					break
				end
			end
		end
		if info and (info.maxRank or 0) > 0 then
			found = true
			skillName = info.name
			baseRank = info.rank or 0
			maxRank = info.maxRank or 0
			profMod = (info.modifier or 0) + (info.tempPoints or 0)
		end
	end

	if found then
		local gearBonus = self:GetEquippedFishingGearBonus()
		r.hasFishing = true
		r.skillName = skillName or ns.L.FISHING_FALLBACK_NAME
		r.baseRank = baseRank
		r.maxRank = maxRank
		r.gearBonus = gearBonus
		r.modifier = gearBonus
		r.tempPoints = profMod
		r.effectiveSkill = baseRank + gearBonus + profMod

		if self.charDb then
			if self.charDb.lastKnownRank > 0 and r.baseRank > self.charDb.lastKnownRank then
				self.charDb.catchesSinceSkillUp = 0
				r.lastSkillUpAt = GetTime and GetTime() or 0
			end
			self.charDb.lastKnownRank = r.baseRank
		end
	else
		r.hasFishing = false
		r.skillName = ns.L.FISHING_FALLBACK_NAME
		r.baseRank = 0
		r.maxRank = 0
		r.gearBonus = 0
		r.modifier = 0
		r.tempPoints = 0
		r.effectiveSkill = 0
	end

	self:CheckTrainingNotification()
end

function State:NeedsTraining()
	local r = self.runtime
	return r.hasFishing and r.maxRank > 0 and r.maxRank < MAX_FISHING_CAP and r.baseRank >= r.maxRank
end

function State:GetTrainingHint()
	local L = ns.L
	local maxRank = self.runtime.maxRank
	if maxRank == 75 then
		return L.TRAIN_HINT_75
	elseif maxRank == 150 then
		return L.TRAIN_HINT_150
	elseif maxRank == 225 then
		return L.TRAIN_HINT_225
	end
	return L.TRAIN_HINT_GENERIC
end

function State:CheckTrainingNotification()
	local r = self.runtime
	local L = ns.L
	if not self:NeedsTraining() then
		r.notifiedTrainCap = nil
		return
	end
	if not self.db or not self.db.enabled then
		return
	end
	if not (r.hasPole or self.db.manualShowOverride) then
		return
	end
	if r.notifiedTrainCap == r.maxRank then
		return
	end
	r.notifiedTrainCap = r.maxRank
	print(string.format(L.MSG_TRAIN_NOW_FMT, r.baseRank, r.maxRank, self:GetTrainingHint()))
	if UIErrorsFrame and UIErrorsFrame.AddMessage then
		UIErrorsFrame:AddMessage(string.format(L.ALERT_TRAIN_NOW_FMT, r.maxRank), 1.0, 0.82, 0.20)
	end
end

function State:RefreshPole()
	local r = self.runtime
	local prevPoleID = r.poleItemID
	local itemID = GetInventoryItemID and GetInventoryItemID("player", 16) or nil
	local isPole = itemID and ns.LureData:IsFishingPoleItem(itemID) or false

	if isPole then
		r.hasPole = true
		r.poleItemID = itemID
		local poleName = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
		if not poleName and C_Item and C_Item.GetItemInfo then
			poleName = C_Item.GetItemInfo(itemID)
		end
		r.poleName = poleName or ns.L.LURE_DEFAULT_NAME
		local knownPole = ns.LureData.POLES[itemID]
		r.poleBonus = knownPole and knownPole.bonus or 0
	else
		r.hasPole = false
		r.poleItemID = nil
		r.poleName = nil
		r.poleBonus = 0
	end

	if r.poleItemID ~= prevPoleID then
		gearBonusDirty = true
	end

	local prevHasPole = lastKnownHasPole
	lastKnownHasPole = r.hasPole
	if prevHasPole ~= nil and prevHasPole ~= r.hasPole then
		HandlePoleTransition(self, prevHasPole, r.hasPole)
	end
end

local function GetItemIcon(itemID)
	if not (itemID and C_Item and C_Item.GetItemInfoInstant) then
		return nil
	end
	return select(5, C_Item.GetItemInfoInstant(itemID))
end

-- Both C_Item.GetWeaponEnchantInfo().timeLeft and legacy GetWeaponEnchantInfo() return milliseconds.
local function NormalizeEnchantSeconds(rawTime)
	if (issecretvalue and issecretvalue(rawTime)) or (canaccessvalue and not canaccessvalue(rawTime)) then
		return 0
	end
	if type(rawTime) ~= "number" or rawTime <= 0 then
		return 0
	end
	return math.ceil(rawTime / 1000)
end

local function BuildActiveLure(enchantID, rawTimeLeft, rawIconID, r)
	local sec = NormalizeEnchantSeconds(rawTimeLeft)
	local enchantBonus = enchantID and ns.LureData.ENCHANT_BONUSES[enchantID] or nil
	local bonus = enchantBonus or r.lastAppliedLureBonus or 0

	local itemID = nil
	if r.lastAppliedLureItemID and (not enchantBonus or r.lastAppliedLureBonus == enchantBonus) then
		itemID = r.lastAppliedLureItemID
	elseif enchantID then
		itemID = ns.LureData.ENCHANT_TO_ITEM_ID[enchantID]
	end

	local name = (itemID and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
		or r.lastAppliedLureName
		or ns.L.LURE_DEFAULT_NAME
	local icon = GetItemIcon(itemID)
		or (rawIconID and rawIconID > 0 and rawIconID)
		or r.lastAppliedLureIcon

	activeLureBuf.bonus = bonus
	activeLureBuf.timeLeft = sec
	activeLureBuf.enchantID = enchantID or 0
	activeLureBuf.itemID = itemID
	activeLureBuf.name = name
	activeLureBuf.icon = icon
	return activeLureBuf
end

function State:RefreshActiveLure()
	local r = self.runtime
	local active = nil

	if C_Item and C_Item.GetWeaponEnchantInfo then
		local slot = (Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand) or 0
		local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, slot)
		if ok and type(enchants) == "table" then
			local tempType = (Enum and Enum.ItemEnchantType and Enum.ItemEnchantType.Temporary) or 2
			local imbueType = (Enum and Enum.ItemEnchantType and Enum.ItemEnchantType.Imbue) or 3
			for _, e in ipairs(enchants) do
				if e.hasEnchant and (e.enchantType == tempType or e.enchantType == imbueType or (e.timeLeft and e.timeLeft > 0)) then
					active = BuildActiveLure(e.enchantID, e.timeLeft, e.enchantIconID, r)
					break
				end
			end
		end
	end

	if not active and GetWeaponEnchantInfo then
		local hasMH, expMH, _, enchantID = GetWeaponEnchantInfo()
		if hasMH then
			active = BuildActiveLure(enchantID, expMH, nil, r)
		end
	end

	r.activeLure = active
end

function State:MarkBagLuresDirty()
	bagLuresDirty = true
	nextLureCooldownExpiry = 0
end

function State:FindBagLures()
	local now = GetTime and GetTime() or 0
	if (not bagLuresDirty)
		and cachedBagLuresRank == self.runtime.baseRank
		and (nextLureCooldownExpiry == 0 or now < nextLureCooldownExpiry) then
		return cachedBagLures
	end

	local available = {}
	local seenID = {}
	local maxBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
	local earliestExpiry = 0

	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then
		cachedBagLures = available
		bagLuresDirty = false
		cachedBagLuresRank = self.runtime.baseRank
		nextLureCooldownExpiry = 0
		return cachedBagLures
	end

	for bag = 0, maxBag do
		local slots = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			local lure = itemID and LURE_BY_ITEM_ID[itemID] or nil
			if lure and not seenID[itemID] and self.runtime.baseRank >= lure.reqSkill then
				local onLongCd = false
				if C_Container.GetContainerItemCooldown then
					local startTime, dur, enable = C_Container.GetContainerItemCooldown(bag, slot)
					if enable == 1 and dur and dur > 1.5 then
						onLongCd = true
						if type(startTime) == "number" and startTime > 0 then
							local expiry = startTime + dur
							if expiry > now and (earliestExpiry == 0 or expiry < earliestExpiry) then
								earliestExpiry = expiry
							end
						end
					end
				end
				if not onLongCd then
					seenID[itemID] = true
					local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID, false, false)) or 1
					local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)) or lure.defaultName
					table.insert(available, {
						itemID = itemID,
						bonus = lure.bonus,
						name = name,
						count = count,
						icon = GetItemIcon(itemID),
					})
				end
			end
		end
	end

	table.sort(available, SortBagLures)

	cachedBagLures = available
	bagLuresDirty = false
	cachedBagLuresRank = self.runtime.baseRank
	nextLureCooldownExpiry = earliestExpiry
	return cachedBagLures
end

function State:SelectPendingLure()
	local db = self.db
	local r = self.runtime
	local bagLures = self:FindBagLures()
	r.bagLureCount = #bagLures

	if not db or db.autoLureMode == "off" or not r.hasPole then
		r.pendingLure = nil
		return nil
	end

	local zoneCap = r.zone and r.zone.noEscapeSkill or nil
	local activeRemaining = r.activeLure and r.activeLure.timeLeft or 0
	local needsRefresh = (not r.activeLure) or (activeRemaining <= db.lureReapplySeconds)
	if not needsRefresh then
		r.pendingLure = nil
		return nil
	end

	local activeLureBonus = (r.activeLure and activeRemaining > 0) and (r.activeLure.bonus or 0) or 0
	local otherBonus = math.max(0, (r.tempPoints or 0) - activeLureBonus)
	local baseWithoutLure = r.baseRank + r.gearBonus + otherBonus

	if db.autoLureMode == "smart" then
		if not zoneCap or baseWithoutLure >= zoneCap then
			r.pendingLure = nil
			return nil
		end
	end

	if #bagLures == 0 then
		r.pendingLure = nil
		return nil
	end

	local chosen = bagLures[1]
	if db.lurePriority == "lowest" then
		if zoneCap then
			local deficit = math.max(0, zoneCap - baseWithoutLure)
			for i = #bagLures, 1, -1 do
				if bagLures[i].bonus >= deficit then
					chosen = bagLures[i]
					break
				end
			end
		else
			chosen = bagLures[#bagLures]
		end
	end

	r.pendingLure = chosen
	return chosen
end

-- Exact Fishbringer Classic/Forever catch chance formula: (effective - rawZoneSkill) * 0.01 + 0.05.
function State:CalculateCatchChance(effective, rawZoneSkill, minSkill, noEscapeSkill)
	if not minSkill or not noEscapeSkill then
		return nil
	end
	local raw = rawZoneSkill or (noEscapeSkill - 95)
	local chance = (effective - raw) * 0.01 + 0.05
	if chance > 1 then
		chance = 1
	elseif chance < 0 then
		chance = 0
	end
	return math.floor(chance * 100)
end

-- Exact Fishbringer Classic/Forever catches-to-level and skill-up % formulas.
function State:CalculateSkillUpStats(baseRank, maxRank)
	if maxRank <= 0 or baseRank >= maxRank then
		return 0, 0
	end
	local raw = (baseRank <= 300) and ((baseRank - 50) / 25) or (math.floor((baseRank - 315) / 75) + 10)
	if raw < 1 then
		raw = 1
	end
	local chance = math.min(100, math.floor(100 / raw))
	local catches = math.floor(raw + 0.5)
	return catches, chance
end

function State:GetFishingSpellName()
	if cachedFishingSpellName then
		return cachedFishingSpellName
	end
	if C_SpellBook and C_SpellBook.IsSpellKnown and C_Spell and C_Spell.GetSpellInfo then
		for _, spellID in ipairs(ns.LureData.FISHING_SPELL_LIST) do
			if C_SpellBook.IsSpellKnown(spellID) then
				local info = C_Spell.GetSpellInfo(spellID)
				if info and info.name then
					cachedFishingSpellName = info.name
					return cachedFishingSpellName
				end
			end
		end
	end
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(7620)
		if info and info.name then
			cachedFishingSpellName = info.name
			return cachedFishingSpellName
		end
	end
	return self.runtime.skillName or ns.L.FISHING_FALLBACK_NAME
end

function State:OnLootClosed()
	finishedLooting = true
end

local function IsSafeValue(val)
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

local function RecordAllTimeCatch(charDb, zone, itemID, qty)
	if type(itemID) ~= "number" or itemID <= 0 then
		return
	end
	if type(charDb.catchHistory) ~= "table" then
		charDb.catchHistory = { items = {}, zones = {} }
	end
	local history = charDb.catchHistory
	if type(history.items) ~= "table" then
		history.items = {}
	end
	if type(history.zones) ~= "table" then
		history.zones = {}
	end

	local items = history.items
	if items[itemID] or CountTableKeys(items) < MAX_HISTORY_ITEMS then
		items[itemID] = (items[itemID] or 0) + qty
	end

	local zoneKey = ResolveZoneKey(zone)

	if zoneKey then
		local zones = history.zones
		local zTable = zones[zoneKey]
		if type(zTable) ~= "table" then
			if CountTableKeys(zones) >= MAX_HISTORY_ZONES then
				return
			end
			zTable = {}
			zones[zoneKey] = zTable
		end
		if zTable[itemID] or CountTableKeys(zTable) < MAX_HISTORY_ITEMS then
			zTable[itemID] = (zTable[itemID] or 0) + qty
		end
	end
end

function State:RecordSessionLoot()
	if not self.charDb then
		return
	end
	if not (GetNumLootItems and GetLootSlotInfo) then
		return
	end
	local saveSessionLog = (self.db and self.db.showSessionLog == true)
	local log = nil
	if saveSessionLog then
		if type(self.charDb.sessionLog) ~= "table" then
			self.charDb.sessionLog = {}
		end
		log = self.charDb.sessionLog
	end

	local itemSlotType = (Enum and Enum.LootSlotType and Enum.LootSlotType.Item) or 1
	local numItems = GetNumLootItems() or 0

	for slot = 1, numItems do
		local isItemSlot = (not GetLootSlotType) or (GetLootSlotType(slot) == itemSlotType)
		if isItemSlot then
			local icon, name, quantity, _, quality = GetLootSlotInfo(slot)
			local link = GetLootSlotLink and GetLootSlotLink(slot) or nil
			if IsSafeValue(name) and type(name) == "string" and name ~= "" then
				local itemID = nil
				if IsSafeValue(link) and type(link) == "string" then
					local idStr = string.match(link, "item:(%d+)")
					itemID = idStr and tonumber(idStr) or nil
				end
				local qty = (IsSafeValue(quantity) and type(quantity) == "number" and quantity > 0) and quantity or 1

				if itemID then
					RecordAllTimeCatch(self.charDb, self.runtime.zone, itemID, qty)
				end

				if log then
					local key = itemID or name
					local itemQuality = (IsSafeValue(quality) and type(quality) == "number") and quality or 1
					local itemIcon = (IsSafeValue(icon) and icon) or nil

					local entry = log[key]
					if type(entry) ~= "table" then
						log[key] = {
							name = name,
							count = qty,
							quality = itemQuality,
							icon = itemIcon,
						}
					else
						entry.name = name
						entry.count = (entry.count or 0) + qty
						entry.quality = itemQuality
						if itemIcon then
							entry.icon = itemIcon
						end
					end
				end
			end
		end
	end
end

function State:RecordCatch()
	if not finishedLooting then
		return
	end
	local now = GetTime and GetTime() or 0
	if (now - self.runtime.lastLootEventAt) < 0.5 then
		return
	end
	finishedLooting = false
	self.runtime.lastLootEventAt = now
	self.runtime.sessionCaught = self.runtime.sessionCaught + 1
	if self.charDb then
		-- Prevent the catch that just triggered a skill-up from immediately counting as 1 on the new rank.
		if (now - self.runtime.lastSkillUpAt) >= 0.5 then
			self.charDb.catchesSinceSkillUp = self.charDb.catchesSinceSkillUp + 1
		end
		self.charDb.totalCatches = self.charDb.totalCatches + 1
		self.charDb.sessionCaught = self.runtime.sessionCaught
	end
	self:RecordSessionLoot()
end

function State:RefreshInputStyle()
	local r = self.runtime
	if C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle then
		r.inputStyle = C_InputInterfaceStyle.GetCurrentStyle() or 0
		r.gamepadActive = (r.inputStyle == ((Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad) or 1))
	end
end

function State:RefreshZone()
	local r = self.runtime
	r.zone = ns.ZoneData:GetCurrentZoneFishingInfo()
	r.lureVendor = (ns.VendorData and r.zone and r.zone.uiMapID)
		and ns.VendorData:GetZoneLureVendor(r.zone.uiMapID) or nil
	r.catchChance = self:CalculateCatchChance(
		r.effectiveSkill,
		r.zone.rawZoneSkill,
		r.zone.minSkill,
		r.zone.noEscapeSkill
	)
	self:SelectPendingLure()
end

function State:RefreshAll()
	self:RefreshPole()
	self:RefreshSkill()
	self:RefreshActiveLure()
	self.runtime.catchesToNext, self.runtime.skillUpChance = self:CalculateSkillUpStats(self.runtime.baseRank, self.runtime.maxRank)
	self:RefreshZone()
	self:RefreshInputStyle()
end
