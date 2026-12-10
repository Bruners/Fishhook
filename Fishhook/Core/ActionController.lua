local _, ns = ...

local ActionController = {}
ns.ActionController = ActionController

local castButton
local recastButton
local bindingOwner
local pendingCombatUpdate = false
local softTargetApplied = false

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

function ActionController:ShouldYieldToJump()
	return self:GetPauseReason() ~= nil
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
		self.mode = "paused"
		self.pauseReason = "combat"
		return
	end

	pendingCombatUpdate = false
	ClearOverrideBindings(bindingOwner)

	local db = ns.State.db
	local r = ns.State.runtime

	local reason = self:GetPauseReason()
	self.pauseReason = reason
	if reason then
		self.mode = "paused"
		return
	end

	local kbKey = db.keybind or "SPACE"
	local gpKey = (db.gamepadEnabled and db.gamepadKeybind ~= "NONE") and db.gamepadKeybind or nil
	local fishingSpell = ns.State:GetFishingSpellName()

	if db.shiftRecast then
		BindShiftRecast(kbKey, gpKey, fishingSpell)
	end

	if r.isChannelingFishing then
		self.mode = "reel"
		ApplyBindingForKey(kbKey, "INTERACTTARGET", false)
		ApplyBindingForKey(gpKey, "INTERACTTARGET", false)
		return
	end

	local lure = ns.State:SelectPendingLure()
	if lure then
		self.mode = "lure"
		r.lastAppliedLureBonus = lure.bonus
		r.lastAppliedLureName = lure.name
		r.lastAppliedLureItemID = lure.itemID
		r.lastAppliedLureIcon = lure.icon
		castButton:SetAttribute("type", "macro")
		castButton:SetAttribute("spell", nil)
		castButton:SetAttribute("macrotext", string.format("/use item:%d\n/use 16", lure.itemID))
		ApplyBindingForKey(kbKey, "FishhookCastButton", true)
		ApplyBindingForKey(gpKey, "FishhookCastButton", true)
		return
	end

	self.mode = "cast"
	castButton:SetAttribute("type", "spell")
	castButton:SetAttribute("macrotext", nil)
	castButton:SetAttribute("spell", fishingSpell)
	ApplyBindingForKey(kbKey, "FishhookCastButton", true)
	ApplyBindingForKey(gpKey, "FishhookCastButton", true)
end

function ActionController:OnCombatStart()
	self:SetSoftTargetActive(false)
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
	local L = ns.L
	local map = {
		disabled = L.PAUSE_DISABLED,
		no_pole = L.PAUSE_NO_POLE,
		combat = L.PAUSE_COMBAT,
		moving = L.PAUSE_MOVING,
		falling = L.PAUSE_FALLING,
		swimming = L.PAUSE_SWIMMING,
		flying = L.PAUSE_FLYING,
		dead = L.PAUSE_DEAD,
		chat = L.PAUSE_CHAT,
	}
	return self.pauseReason and map[self.pauseReason] or nil
end
