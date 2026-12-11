local _, ns = ...

local Equipment = {}
ns.Equipment = Equipment

local pendingCombatRestore = false
local pendingSecureSync = false
local gearToggleButton = nil
local secureButtons = {}

local EQUIP_LOC_TO_SLOT = {
	INVTYPE_HEAD = 1,
	INVTYPE_NECK = 2,
	INVTYPE_SHOULDER = 3,
	INVTYPE_CHEST = 5,
	INVTYPE_ROBE = 5,
	INVTYPE_WAIST = 6,
	INVTYPE_LEGS = 7,
	INVTYPE_FEET = 8,
	INVTYPE_WRIST = 9,
	INVTYPE_HAND = 10,
	INVTYPE_FINGER = 11,
	INVTYPE_TRINKET = 13,
	INVTYPE_CLOAK = 15,
}

local function GetItemFishingBonus(itemID, itemLink)
	local bonus = 0
	if itemLink and C_Item and C_Item.GetItemStats then
		local stats = C_Item.GetItemStats(itemLink)
		if stats and stats.ITEM_MOD_FISHING_SHORT and stats.ITEM_MOD_FISHING_SHORT > bonus then
			bonus = stats.ITEM_MOD_FISHING_SHORT
		end
	end
	local knownPole = itemID and ns.LureData.POLES[itemID] or nil
	if knownPole and knownPole.bonus > bonus then
		bonus = knownPole.bonus
	end
	return bonus
end

local function ExtractItemID(linkOrID)
	if type(linkOrID) == "number" then
		return linkOrID
	end
	if type(linkOrID) == "string" then
		local idStr = string.match(linkOrID, "item:(%d+)")
		return idStr and tonumber(idStr) or nil
	end
	return nil
end

local function FindItemInBags(targetLinkOrID)
	local targetLink = type(targetLinkOrID) == "string" and targetLinkOrID or nil
	local targetID = ExtractItemID(targetLinkOrID)
	if not targetID then
		return nil, nil
	end

	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then
		return nil, nil
	end

	local maxBag = NUM_BAG_SLOTS or 4
	local fallbackBag, fallbackSlot = nil, nil

	for bag = 0, maxBag do
		local slots = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID == targetID then
				local link = C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot) or nil
				if targetLink and link == targetLink then
					return bag, slot
				end
				if not fallbackBag then
					fallbackBag, fallbackSlot = bag, slot
				end
			end
		end
	end

	return fallbackBag, fallbackSlot
end

local function IsEquippedInSlot(targetLinkOrID, dstSlot)
	local targetID = ExtractItemID(targetLinkOrID)
	if not targetID then
		return false
	end
	local curID = GetInventoryItemID and GetInventoryItemID("player", dstSlot) or nil
	return curID == targetID
end

local function IsPlayerDead()
	return (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) == true
end

local function IsPlayerCastingOrChanneling()
	if UnitCastingInfo and UnitCastingInfo("player") ~= nil then
		return true
	end
	if UnitChannelInfo and UnitChannelInfo("player") ~= nil then
		return true
	end
	return false
end

local function EquipFromBags(targetLinkOrID, dstSlot)
	if InCombatLockdown() or IsPlayerDead() or IsPlayerCastingOrChanneling() then
		return "blocked"
	end
	if not targetLinkOrID then
		return "missing"
	end
	if IsEquippedInSlot(targetLinkOrID, dstSlot) then
		return "already"
	end

	local bag, slot = FindItemInBags(targetLinkOrID)
	if not bag then
		return "missing"
	end

	if C_Container and C_Container.PickupContainerItem and EquipCursorItem then
		if ClearCursor then
			ClearCursor()
		end
		C_Container.PickupContainerItem(bag, slot)
		if CursorHasItem and not CursorHasItem() then
			return "blocked"
		end
		EquipCursorItem(dstSlot)
		if CursorHasItem and CursorHasItem() then
			if ClearCursor then
				ClearCursor()
			end
			return "blocked"
		end
		return "swapped"
	end

	if C_Item and C_Item.EquipItemByName then
		if ClearCursor then
			ClearCursor()
		end
		C_Item.EquipItemByName(targetLinkOrID, dstSlot)
		return "swapped"
	end

	return "blocked"
end

local function FindBestFishingGearInBags()
	local bestBySlot = {}
	local maxBag = NUM_BAG_SLOTS or 4

	if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID) then
		return bestBySlot
	end

	for bag = 0, maxBag do
		local slots = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, slots do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID then
				local link = C_Container.GetContainerItemLink and C_Container.GetContainerItemLink(bag, slot) or nil
				if ns.LureData:IsFishingPoleItem(itemID) then
					local score = GetItemFishingBonus(itemID, link)
					local cur = bestBySlot[16]
					if not cur or score > cur.score then
						bestBySlot[16] = { itemID = itemID, link = link, score = score }
					end
				elseif C_Item and C_Item.GetItemInfoInstant then
					local _, _, _, equipLoc = C_Item.GetItemInfoInstant(itemID)
					local targetSlot = equipLoc and EQUIP_LOC_TO_SLOT[equipLoc] or nil
					if targetSlot then
						local score = GetItemFishingBonus(itemID, link)
						if score > 0 then
							local cur = bestBySlot[targetSlot]
							if not cur or score > cur.score then
								bestBySlot[targetSlot] = { itemID = itemID, link = link, score = score }
							end
						end
					end
				end
			end
		end
	end

	return bestBySlot
end

local function HasPendingArmor(saved)
	for slot, link in pairs(saved) do
		if slot ~= 16 and slot ~= 17 and link and not IsEquippedInSlot(link, slot) then
			return true
		end
	end
	return false
end

local function RestoreArmorSlots(saved)
	local swappedCount, blockedCount = 0, 0
	for slot, link in pairs(saved) do
		if slot ~= 16 and slot ~= 17 and link then
			local res = EquipFromBags(link, slot)
			if res == "swapped" then
				swappedCount = swappedCount + 1
			elseif res == "blocked" then
				blockedCount = blockedCount + 1
			end
		end
	end
	return swappedCount, blockedCount
end

local function RestoreSavedGear(saved)
	local swappedCount, blockedCount = 0, 0
	for _, slot in ipairs({ 16, 17 }) do
		if saved[slot] then
			local res = EquipFromBags(saved[slot], slot)
			if res == "swapped" then
				swappedCount = swappedCount + 1
			elseif res == "blocked" then
				blockedCount = blockedCount + 1
			end
		end
	end
	local armorSwapped, armorBlocked = RestoreArmorSlots(saved)
	return swappedCount + armorSwapped, blockedCount + armorBlocked
end

function Equipment:Init()
	if gearToggleButton then
		return
	end
	local btn = CreateFrame("Button", "FishhookGearToggleButton", UIParent, "SecureActionButtonTemplate")
	local useDown = true
	if C_CVar and C_CVar.GetCVarBool then
		local cvarDown = C_CVar.GetCVarBool("ActionButtonUseKeyDown")
		if cvarDown == false then
			useDown = false
		end
	end
	btn:RegisterForClicks(useDown and "AnyDown" or "AnyUp")
	btn:SetAttribute("useOnKeyDown", useDown)
	btn:Hide()
	btn:SetScript("PostClick", function(frame)
		Equipment:OnSecureTogglePostClick(frame)
	end)
	gearToggleButton = btn
	self:RegisterSecureButton(btn)
end

function Equipment:InitBindings()
	BINDING_HEADER_FISHHOOK = ns.L.ADDON_NAME
	_G["BINDING_NAME_CLICK FishhookGearToggleButton:LeftButton"] = ns.L.BINDING_TOGGLE_GEAR
end

function Equipment:RegisterSecureButton(btn, combatOnly)
	if not btn then
		return
	end
	for _, existing in ipairs(secureButtons) do
		if existing.button == btn then
			return
		end
	end
	table.insert(secureButtons, { button = btn, combatOnly = (combatOnly == true), lastMacro = false })
	self:SyncSecureButtons()
end

function Equipment:HasSavedCombatWeapon()
	local saved = ns.State.charDb and ns.State.charDb.savedCombatGear or nil
	if not saved then
		return false
	end
	return (ExtractItemID(saved[16]) ~= nil) or (ExtractItemID(saved[17]) ~= nil)
end

function Equipment:BuildCombatWeaponMacro(combatOnly)
	local saved = ns.State.charDb and ns.State.charDb.savedCombatGear or nil
	if not saved then
		return nil
	end
	local prefix = combatOnly and "/equipslot [combat] " or "/equipslot "
	local id16 = ExtractItemID(saved[16])
	local id17 = ExtractItemID(saved[17])
	if id16 and id17 then
		return prefix .. "16 item:" .. id16 .. "\n" .. prefix .. "17 item:" .. id17
	elseif id16 then
		return prefix .. "16 item:" .. id16
	elseif id17 then
		return prefix .. "17 item:" .. id17
	end
	return nil
end

-- Pre-configure secure buttons out of combat so /equipslot works during combat lockdown.
function Equipment:SyncSecureButtons()
	if InCombatLockdown() then
		pendingSecureSync = true
		return
	end
	pendingSecureSync = false

	local hasPole = ns.State.runtime.hasPole
	local fullMacro, combatMacro = false, false

	for _, entry in ipairs(secureButtons) do
		local macroText = nil
		if hasPole then
			if entry.combatOnly then
				if combatMacro == false then
					combatMacro = self:BuildCombatWeaponMacro(true)
				end
				macroText = combatMacro
			else
				if fullMacro == false then
					fullMacro = self:BuildCombatWeaponMacro(false)
				end
				macroText = fullMacro
			end
		end
		if entry.lastMacro ~= macroText then
			local btn = entry.button
			if macroText then
				btn:SetAttribute("type1", "macro")
				btn:SetAttribute("macrotext1", macroText)
			else
				btn:SetAttribute("type1", nil)
				btn:SetAttribute("macrotext1", nil)
			end
			entry.lastMacro = macroText
		end
	end
end

function Equipment:SyncSecureButtonsIfPending()
	if pendingSecureSync and not InCombatLockdown() then
		self:SyncSecureButtons()
	end
end

function Equipment:OnCombatStart()
	if ns.State.runtime.hasPole and self:HasSavedCombatWeapon() then
		if UIErrorsFrame and UIErrorsFrame.AddMessage then
			UIErrorsFrame:AddMessage(ns.L.ALERT_COMBAT_POLE, 1.0, 0.35, 0.20, 1.0)
		end
	end
end

function Equipment:EquipFishingGear()
	local L = ns.L
	if IsPlayerDead() then
		print(L.MSG_GEAR_DEAD)
		return
	end
	if InCombatLockdown() then
		print(L.MSG_GEAR_COMBAT)
		return
	end
	if IsPlayerCastingOrChanneling() then
		print(L.MSG_GEAR_CASTING)
		return
	end

	local bestBySlot = FindBestFishingGearInBags()
	ns.State:RefreshPole()
	if not bestBySlot[16] and not ns.State.runtime.hasPole then
		print(L.MSG_GEAR_NO_POLE)
		return
	end

	local charDb = ns.State.charDb
	local hadPole = ns.State.runtime.hasPole
	local nextSaved = {}
	if hadPole and type(charDb.savedCombatGear) == "table" then
		for k, v in pairs(charDb.savedCombatGear) do
			nextSaved[k] = v
		end
	end

	local swappedCount, blockedCount = 0, 0
	for slot, entry in pairs(bestBySlot) do
		local curID = GetInventoryItemID and GetInventoryItemID("player", slot) or nil
		local curLink = GetInventoryItemLink and GetInventoryItemLink("player", slot) or nil
		local curScore = curID and GetItemFishingBonus(curID, curLink) or -1
		local shouldSwap = (slot == 16 and (not hadPole or entry.score > curScore))
			or (slot ~= 16 and entry.score > curScore)

		if shouldSwap then
			local offHandLink = (slot == 16 and GetInventoryItemLink) and GetInventoryItemLink("player", 17) or nil
			local res = EquipFromBags(entry.link or entry.itemID, slot)
			if res == "swapped" then
				swappedCount = swappedCount + 1
				if curLink and not nextSaved[slot] and not (slot == 16 and ns.LureData:IsFishingPoleItem(curID)) then
					nextSaved[slot] = curLink
				end
				if slot == 16 and offHandLink and not nextSaved[17] then
					nextSaved[17] = offHandLink
				end
			elseif res == "blocked" then
				blockedCount = blockedCount + 1
			end
		end
	end

	if swappedCount == 0 and blockedCount > 0 then
		print(L.MSG_GEAR_BLOCKED)
		return
	end

	if swappedCount > 0 then
		charDb.savedCombatGear = nextSaved
	end
	pendingCombatRestore = false
	ns.State:MarkGearBonusDirty()
	ns.State:RefreshAll()
	self:SyncSecureButtons()
	print(L.MSG_GEAR_EQUIPPED_FISHING)
end

function Equipment:EquipCombatGear()
	local L = ns.L
	if IsPlayerDead() then
		print(L.MSG_GEAR_DEAD)
		return
	end
	local charDb = ns.State.charDb
	local saved = charDb and charDb.savedCombatGear or nil

	if not saved or not next(saved) then
		print(L.MSG_GEAR_NO_SAVED)
		return
	end

	-- Non-secure Lua calls cannot invoke EquipCursorItem/EquipItemByName in combat lockdown.
	if InCombatLockdown() then
		pendingCombatRestore = true
		print(L.MSG_GEAR_COMBAT_QUEUED)
		return
	end
	if IsPlayerCastingOrChanneling() then
		print(L.MSG_GEAR_CASTING)
		return
	end

	local swappedCount, blockedCount = RestoreSavedGear(saved)
	if swappedCount == 0 and blockedCount > 0 then
		print(L.MSG_GEAR_BLOCKED)
		return
	end

	pendingCombatRestore = false
	ns.State:MarkGearBonusDirty()
	ns.State:RefreshAll()
	self:SyncSecureButtons()
	print(L.MSG_GEAR_EQUIPPED_COMBAT)
end

function Equipment:OnSecureTogglePostClick(btn)
	local L = ns.L
	if IsPlayerDead() then
		print(L.MSG_GEAR_DEAD)
		return
	end
	local ranMacro = (btn and btn:GetAttribute("type1") == "macro")

	if ranMacro then
		local saved = ns.State.charDb and ns.State.charDb.savedCombatGear or nil
		if InCombatLockdown() then
			if saved and HasPendingArmor(saved) then
				pendingCombatRestore = true
				print(L.MSG_GEAR_RESTORE_DEFERRED)
			else
				print(L.MSG_GEAR_EQUIPPED_COMBAT)
			end
			return
		end
		if IsPlayerCastingOrChanneling() then
			print(L.MSG_GEAR_CASTING)
			return
		end

		local armorSwapped, armorBlocked = 0, 0
		if saved and next(saved) then
			armorSwapped, armorBlocked = RestoreArmorSlots(saved)
		end
		ns.State:MarkGearBonusDirty()
		ns.State:RefreshAll()
		self:SyncSecureButtons()
		-- /equipslot updates slot 16 asynchronously on server ack (PLAYER_EQUIPMENT_CHANGED), so do not treat
		-- a still-equipped pole on the same frame as a blocked swap; only report blocked if armor swaps failed.
		if armorBlocked > 0 and armorSwapped == 0 then
			print(L.MSG_GEAR_BLOCKED)
			return
		end
		pendingCombatRestore = false
		print(L.MSG_GEAR_EQUIPPED_COMBAT)
		return
	end

	if InCombatLockdown() then
		print(L.MSG_GEAR_COMBAT)w
		return
	end

	ns.State:RefreshPole()
	if ns.State.runtime.hasPole then
		self:EquipCombatGear()
	else
		self:EquipFishingGear()
	end
end

function Equipment:OnCombatEnd()
	local saved = ns.State.charDb and ns.State.charDb.savedCombatGear or nil
	if pendingCombatRestore and not InCombatLockdown() and not IsPlayerDead() and not IsPlayerCastingOrChanneling() and saved and next(saved) then
		local swappedCount, blockedCount = RestoreSavedGear(saved)
		if swappedCount > 0 or blockedCount == 0 then
			pendingCombatRestore = false
			ns.State:MarkGearBonusDirty()
			ns.State:RefreshAll()
			self:SyncSecureButtons()
			print(ns.L.MSG_GEAR_EQUIPPED_COMBAT)
		end
		return
	end

	if pendingSecureSync and not InCombatLockdown() then
		self:SyncSecureButtons()
	end
end

function Equipment:OnPlayerAlive()
	if not IsPlayerDead() then
		self:OnCombatEnd()
	end
end

function Equipment:ToggleFishingGear()
	ns.State:RefreshPole()
	if ns.State.runtime.hasPole then
		self:EquipCombatGear()
	else
		self:EquipFishingGear()
	end
end
