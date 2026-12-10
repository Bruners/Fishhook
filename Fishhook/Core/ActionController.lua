local _, ns = ...

local ActionController = {}
ns.ActionController = ActionController

local castButton
local recastButton
local bindingOwner
local pendingCombatUpdate = false
local softTargetApplied = false

local lastBindMode = nil
local lastBindReason = nil
local lastKbKey = nil
local lastGpKey = nil
local lastShiftRecast = nil
local lastLureID = nil
local lastFishingSpell = nil

local PAUSE_REASON_KEYS = {
	disabled = "PAUSE_DISABLED",
	no_pole = "PAUSE_NO_POLE",
	combat = "PAUSE_COMBAT",
	moving = "PAUSE_MOVING",
	falling = "PAUSE_FALLING",
	swimming = "PAUSE_SWIMMING",
	flying = "PAUSE_FLYING",
	dead = "PAUSE_DEAD",
	chat = "PAUSE_CHAT",
}

local function ResetBindingCache()
	lastBindMode = nil
	lastBindReason = nil
	lastKbKey = nil
	lastGpKey = nil
	lastShiftRecast = nil
	lastLureID = nil
	lastFishingSpell = nil
end

ActionController.mode = "paused" -- "cast" | "lure" | "reel" | "paused"
ActionController.pauseReason = nil

function ActionController:Init()
	if not castButton then
		castButton = CreateFrame("Button", "FishhookCastButton", UIParent, "SecureActionButtonTemplate")
		castButton:RegisterForClicks("AnyDown")
		castButton:Hide()
	end
	if not recastButton then
		recastButton = CreateFrame("Button", "FishhookRecastButton", UIParent, "SecureActionButtonTemplate")
		recastButton:RegisterForClicks("AnyDown")
		recastButton:Hide()
	end
	if not bindingOwner then
		bindingOwner = CreateFrame("Frame", "FishhookBindingOwner", UIParent)
	end
end

function ActionController:IsFishingSpellID(spellID)
	if not spellID then
		return false
	end
	if issecretvalue and issecretvalue(spellID) then
		return false
	end
	if canaccessvalue and not canaccessvalue(spellID) then
		return false
	end
	if ns.LureData.FISHING_SPELL_IDS[spellID] then
		return true
	end
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(spellID)
		local fishingName = ns.State:GetFishingSpellName()
		if info and info.name and fishingName and info.name == fishingName then
			return true
		end
	end
	return false
end

function ActionController:SetSoftTargetActive(enable)
	local db = ns.State.db
	if not (C_CVar and C_CVar.SetTempCVar and C_CVar.RemoveTempCVar) then
		return
	end

	if enable and db and db.autoSoftTarget then
		if not softTargetApplied then
			local ok = pcall(C_CVar.SetTempCVar, "SoftTargetInteract", "3")
			if ok then
				softTargetApplied = true
			end
		end
	elseif softTargetApplied then
		pcall(C_CVar.RemoveTempCVar, "SoftTargetInteract")
		softTargetApplied = false
	end
end

function ActionController:IsSoftTargetApplied()
	return softTargetApplied
end

function ActionController:GetPauseReason()
	local db = ns.State.db
	local r = ns.State.runtime

	if not db or not db.enabled then
		return "disabled"
	end
	if not r.hasPole then
		return "no_pole"
	end
	if InCombatLockdown() then
		return "combat"
	end

	if db.smartJumpFallback then
		if GetUnitSpeed then
			local speed = GetUnitSpeed("player")
			local accessible = not (issecretvalue and issecretvalue(speed)) and (not canaccessvalue or canaccessvalue(speed))
			if accessible and type(speed) == "number" and speed > 0 then
				return "moving"
			elseif accessible and type(speed) == "number" and speed == 0 then
				r.isMoving = false
			end
		end
		if r.isMoving then
			return "moving"
		end
		if IsFalling and IsFalling() then
			return "falling"
		end
		if IsSwimming and IsSwimming() then
			return "swimming"
		end
		if IsFlying and IsFlying() then
			return "flying"
		end
		if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
			return "dead"
		end
		if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() ~= nil then
			return "chat"
		end
	end

	return nil
end

local function ApplyBindingForKey(key, commandOrButton, isClick)
	if not key or key == "" or key == "NONE" then
		return
	end
	if isClick then
		SetOverrideBindingClick(bindingOwner, true, key, commandOrButton)
	else
		SetOverrideBinding(bindingOwner, true, key, commandOrButton)
	end
end

local function BindShiftRecastKey(key)
	if not key or key == "" or key == "NONE" or string.find(key, "SHIFT%-") then
		return
	end
	SetOverrideBindingClick(bindingOwner, true, "SHIFT-" .. key, "FishhookRecastButton")
end

local function BindShiftRecast(kbKey, gpKey, fishingSpell)
	recastButton:SetAttribute("type", "macro")
	recastButton:SetAttribute("macrotext", "/stopcasting\n/cast " .. fishingSpell)
	BindShiftRecastKey(kbKey)
	BindShiftRecastKey(gpKey)
end

function ActionController:UpdateBindings()
	self:Init()

	if InCombatLockdown() then
		pendingCombatUpdate = true
		ResetBindingCache()
		self.mode = "paused"
		self.pauseReason = "combat"
		return
	end

	pendingCombatUpdate = false

	local db = ns.State.db
	local r = ns.State.runtime

	local reason = self:GetPauseReason()
	self.pauseReason = reason
	if reason then
		self.mode = "paused"
		if lastBindMode == "paused" and lastBindReason == reason then
			return
		end
		ClearOverrideBindings(bindingOwner)
		ResetBindingCache()
		lastBindMode = "paused"
		lastBindReason = reason
		return
	end

	local kbKey = db.keybind or "SPACE"
	local gpKey = (db.gamepadEnabled and db.gamepadKeybind ~= "NONE") and db.gamepadKeybind or nil
	local shiftRecast = (db.shiftRecast == true)
	local fishingSpell = ns.State:GetFishingSpellName()

	local nextMode = "cast"
	local lure = nil
	local lureID = nil
	if r.isChannelingFishing then
		nextMode = "reel"
	else
		lure = ns.State:SelectPendingLure()
		if lure then
			nextMode = "lure"
			lureID = lure.itemID
		end
	end

	self.mode = nextMode

	if lastBindMode == nextMode
		and lastBindReason == nil
		and lastKbKey == kbKey
		and lastGpKey == gpKey
		and lastShiftRecast == shiftRecast
		and lastLureID == lureID
		and lastFishingSpell == fishingSpell then
		return
	end

	ClearOverrideBindings(bindingOwner)

	if shiftRecast then
		BindShiftRecast(kbKey, gpKey, fishingSpell)
	end

	if nextMode == "reel" then
		ApplyBindingForKey(kbKey, "INTERACTTARGET", false)
		ApplyBindingForKey(gpKey, "INTERACTTARGET", false)
	elseif nextMode == "lure" and lure then
		r.lastAppliedLureBonus = lure.bonus
		r.lastAppliedLureName = lure.name
		r.lastAppliedLureItemID = lure.itemID
		r.lastAppliedLureIcon = lure.icon
		castButton:SetAttribute("type", "macro")
		castButton:SetAttribute("spell", nil)
		castButton:SetAttribute("macrotext", string.format("/use item:%d\n/use 16", lure.itemID))
		ApplyBindingForKey(kbKey, "FishhookCastButton", true)
		ApplyBindingForKey(gpKey, "FishhookCastButton", true)
	else
		castButton:SetAttribute("type", "spell")
		castButton:SetAttribute("macrotext", nil)
		castButton:SetAttribute("spell", fishingSpell)
		ApplyBindingForKey(kbKey, "FishhookCastButton", true)
		ApplyBindingForKey(gpKey, "FishhookCastButton", true)
	end

	lastBindMode = nextMode
	lastBindReason = nil
	lastKbKey = kbKey
	lastGpKey = gpKey
	lastShiftRecast = shiftRecast
	lastLureID = lureID
	lastFishingSpell = fishingSpell
end

function ActionController:OnCombatStart()
	self:SetSoftTargetActive(false)
	ResetBindingCache()
	self.mode = "paused"
	self.pauseReason = "combat"
	if not InCombatLockdown() and bindingOwner then
		ClearOverrideBindings(bindingOwner)
	else
		pendingCombatUpdate = true
	end
end

function ActionController:OnCombatEnd()
	if pendingCombatUpdate then
		self:UpdateBindings()
	end
end

function ActionController:OnChannelStart(spellID)
	if self:IsFishingSpellID(spellID) then
		ns.State.runtime.isChannelingFishing = true
		ns.State.runtime.recentFishingChannelAt = GetTime and GetTime() or 0
		self:SetSoftTargetActive(true)
		self:UpdateBindings()
		return true
	end
	return false
end

function ActionController:OnChannelStop()
	if ns.State.runtime.isChannelingFishing then
		ns.State.runtime.isChannelingFishing = false
		ns.State.runtime.recentFishingChannelAt = GetTime and GetTime() or 0
		self:SetSoftTargetActive(false)
		self:UpdateBindings()
		return true
	end
	return false
end

function ActionController:GetActionLabel()
	local L = ns.L
	if not ns.State.runtime.hasPole then
		return L.ACTION_NO_POLE
	end
	if self.mode == "reel" then
		return L.ACTION_REEL
	elseif self.mode == "lure" then
		return L.ACTION_APPLY_LURE
	elseif self.mode == "cast" then
		return L.ACTION_CAST
	end
	return L.ACTION_PAUSED
end

function ActionController:GetLocalizedPauseReason()
	local key = self.pauseReason and PAUSE_REASON_KEYS[self.pauseReason] or nil
	return key and ns.L[key] or nil
end
