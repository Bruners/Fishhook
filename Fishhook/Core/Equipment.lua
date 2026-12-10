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

local function EquipFromBags(targetLinkOrID, dstSlot)
	if InCombatLockdown() then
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
	for slot, link in pairs(saved) do
		if slot ~= 16 and slot ~= 17 and link then
			EquipFromBags(link, slot)
		end
	end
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
	if InCombatLockdown() then
		print(L.MSG_GEAR_COMBAT)
		return
	end

	local bestBySlot = FindBestFishingGearInBags()
	ns.State:RefreshPole()
	if not bestBySlot[16] and not ns.State.runtime.hasPole then
		print(L.MSG_GEAR_NO_POLE)
		return
	end

	local charDb = ns.State.charDb
	if not ns.State.runtime.hasPole or type(charDb.savedCombatGear) ~= "table" then
		charDb.savedCombatGear = {}
	end
	local saved = charDb.savedCombatGear

	for slot, entry in pairs(bestBySlot) do
		local curID = GetInventoryItemID and GetInventoryItemID("player", slot) or nil
		local curLink = GetInventoryItemLink and GetInventoryItemLink("player", slot) or nil
		local curScore = curID and GetItemFishingBonus(curID, curLink) or -1
		local shouldSwap = (slot == 16 and (not ns.State.runtime.hasPole or entry.score > curScore))
			or (slot ~= 16 and entry.score > curScore)

		if shouldSwap then
			if curLink and not saved[slot] and not (slot == 16 and ns.LureData:IsFishingPoleItem(curID)) then
				saved[slot] = curLink
			end
			if slot == 16 then
				local offHandLink = GetInventoryItemLink and GetInventoryItemLink("player", 17) or nil
				if offHandLink and not saved[17] then
					saved[17] = offHandLink
				end
			end
			EquipFromBags(entry.link or entry.itemID, slot)
		end
	end

	pendingCombatRestore = false
	ns.State:MarkGearBonusDirty()
	ns.State:RefreshAll()
	self:SyncSecureButtons()
	print(L.MSG_GEAR_EQUIPPED_FISHING)
end

function Equipment:EquipCombatGear()
	local L = ns.L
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

	if saved[16] then
		EquipFromBags(saved[16], 16)
	end
	if saved[17] then
		EquipFromBags(saved[17], 17)
	end
	RestoreArmorSlots(saved)
	pendingCombatRestore = false
	ns.State:MarkGearBonusDirty()
	ns.State:RefreshAll()
	self:SyncSecureButtons()
	print(L.MSG_GEAR_EQUIPPED_COMBAT)
end

function Equipment:OnSecureTogglePostClick(btn)
	local L = ns.L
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

		if saved and next(saved) then
			RestoreArmorSlots(saved)
		end
		pendingCombatRestore = false
		ns.State:MarkGearBonusDirty()
		ns.State:RefreshAll()
		self:SyncSecureButtons()
		print(L.MSG_GEAR_EQUIPPED_COMBAT)
		return
	end

	if InCombatLockdown() then
		print(L.MSG_GEAR_COMBAT)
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
	if pendingCombatRestore and not InCombatLockdown() and saved and next(saved) then
		if saved[16] then
			EquipFromBags(saved[16], 16)
		end
		if saved[17] then
			EquipFromBags(saved[17], 17)
		end
		RestoreArmorSlots(saved)
		pendingCombatRestore = false
		ns.State:MarkGearBonusDirty()
		ns.State:RefreshAll()
		self:SyncSecureButtons()
		print(ns.L.MSG_GEAR_EQUIPPED_COMBAT)
		return
	end

	if pendingSecureSync and not InCombatLockdown() then
		self:SyncSecureButtons()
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
