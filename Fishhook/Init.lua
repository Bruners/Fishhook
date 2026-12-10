local addonName, ns = ...

local eventFrame = CreateFrame("Frame", "FishhookEventFrame", UIParent)
local stateTicker
local tickCounter = 0

local function SafeRegisterEvent(frame, eventName)
	pcall(frame.RegisterEvent, frame, eventName)
end

local function SyncTicker()
	local r = ns.State.runtime
	local hasLureTimer = r.activeLure and (r.activeLure.timeLeft or 0) > 0
	local shouldTick = (r.hasPole or hasLureTimer) and (C_Timer and C_Timer.NewTicker)

	if shouldTick and not stateTicker then
		tickCounter = 0
		stateTicker = C_Timer.NewTicker(0.25, function()
			tickCounter = tickCounter + 1
			local stateChanged = false

			-- Re-evaluate pause conditions (e.g., landing from jump, closing chat, stopping movement)
			if not InCombatLockdown() then
				local nextReason = ns.ActionController:GetPauseReason()
				if nextReason ~= ns.ActionController.pauseReason then
					ns.ActionController:UpdateBindings()
					stateChanged = true
				end
			end

			-- Every 1.0s refresh active lure timer or vendor proximity display
			if tickCounter >= 4 then
				tickCounter = 0
				local r = ns.State.runtime
				local lure = r.activeLure
				if lure and (lure.timeLeft or 0) > 0 then
					ns.State:RefreshActiveLure()
					ns.State:SelectPendingLure()
					if not InCombatLockdown() then
						ns.ActionController:UpdateBindings()
					end
					stateChanged = true
				elseif r.bagLureCount == 0 and r.lureVendor then
					stateChanged = true
				end
			end

			if stateChanged then
				ns.HUD:Update()
			end

			local active = ns.State.runtime.activeLure
			if not ns.State.runtime.hasPole and not (active and (active.timeLeft or 0) > 0) then
				if stateTicker then
					stateTicker:Cancel()
					stateTicker = nil
				end
			end
		end)
	elseif (not shouldTick) and stateTicker then
		stateTicker:Cancel()
		stateTicker = nil
	end
end

local function FullRefresh()
	ns.State:RefreshAll()
	ns.ActionController:UpdateBindings()
	ns.Equipment:SyncSecureButtons()
	ns.HUD:Update()
	if ns.MinimapUI and ns.MinimapUI.Update then
		ns.MinimapUI:Update()
	end
	SyncTicker()
end

local function HandleFishingLoot()
	local r = ns.State.runtime
	local now = GetTime and GetTime() or 0
	local isFishing = (IsFishingLoot and IsFishingLoot()) or r.isChannelingFishing or ((now - r.recentFishingChannelAt) <= 3.0)
	if isFishing then
		ns.State:RecordCatch()
		ns.HUD:Update()
	end
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
eventFrame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
eventFrame:RegisterEvent("PLAYER_STARTED_MOVING")
eventFrame:RegisterEvent("PLAYER_STOPPED_MOVING")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("LOOT_READY")
eventFrame:RegisterEvent("LOOT_OPENED")
eventFrame:RegisterEvent("LOOT_CLOSED")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("GAME_PAD_ACTIVE_CHANGED")
SafeRegisterEvent(eventFrame, "INPUT_DEVICE_INTERFACE_TRANSITION")

eventFrame:SetScript("OnEvent", function(self, event, arg1, _, arg3)
	if event == "ADDON_LOADED" then
		if arg1 ~= addonName then
			return
		end
		self:UnregisterEvent("ADDON_LOADED")
		ns.State:InitSavedVariables()
		ns.ActionController:Init()
		ns.Equipment:Init()
		ns.Equipment:InitBindings()
		ns.HUD:Create()
		ns.Options:Register()
		ns.Options:RegisterSlashCommands()
		ns.MinimapUI:Create()
		return
	end

	if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
		ns.State:MarkBagLuresDirty()
		FullRefresh()
		return
	end

	if event == "PLAYER_LOGOUT" then
		ns.ActionController:SetSoftTargetActive(false)
		return
	end

	if event == "PLAYER_REGEN_DISABLED" then
		ns.State.runtime.inCombat = true
		ns.ActionController:OnCombatStart()
		if ns.Equipment and ns.Equipment.OnCombatStart then
			ns.Equipment:OnCombatStart()
		end
		ns.HUD:Update()
		return
	end

	if event == "PLAYER_REGEN_ENABLED" then
		ns.State.runtime.inCombat = false
		ns.State:MarkBagLuresDirty()
		ns.ActionController:OnCombatEnd()
		ns.Equipment:OnCombatEnd()
		FullRefresh()
		return
	end

	if event == "PLAYER_STARTED_MOVING" then
		ns.State.runtime.isMoving = true
		ns.ActionController:UpdateBindings()
		ns.Equipment:SyncSecureButtons()
		ns.HUD:Update()
		return
	end

	if event == "PLAYER_STOPPED_MOVING" then
		ns.State.runtime.isMoving = false
		ns.ActionController:UpdateBindings()
		ns.Equipment:SyncSecureButtons()
		ns.HUD:Update()
		return
	end

	if event == "UNIT_SPELLCAST_CHANNEL_START" then
		if arg1 == "player" and ns.ActionController:OnChannelStart(arg3) then
			ns.HUD:Update()
		end
		return
	end

	if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if arg1 == "player" and ns.ActionController:OnChannelStop() then
			ns.HUD:Update()
		end
		return
	end

	if event == "LOOT_READY" or event == "LOOT_OPENED" then
		HandleFishingLoot()
		return
	end

	if event == "LOOT_CLOSED" then
		ns.State:OnLootClosed()
		return
	end

	if event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player" then
		return
	end

	if event == "PLAYER_EQUIPMENT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
		ns.State:RefreshAll()
		if not ns.State.runtime.hasPole then
			ns.ActionController:SetSoftTargetActive(false)
		end
		ns.ActionController:UpdateBindings()
		ns.Equipment:SyncSecureButtons()
		ns.HUD:Update()
		if ns.MinimapUI and ns.MinimapUI.Update then
			ns.MinimapUI:Update()
		end
		SyncTicker()
		return
	end

	if event == "BAG_UPDATE_DELAYED" then
		ns.State:MarkBagLuresDirty()
		ns.State:SelectPendingLure()
		if not InCombatLockdown() then
			ns.ActionController:UpdateBindings()
			if ns.Equipment and ns.Equipment.SyncSecureButtonsIfPending then
				ns.Equipment:SyncSecureButtonsIfPending()
			end
		end
		ns.HUD:Update()
		return
	end

	if event == "SKILL_LINES_CHANGED" then
		ns.State:MarkBagLuresDirty()
		FullRefresh()
		return
	end

	if event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA"
		or event == "GAME_PAD_ACTIVE_CHANGED" or event == "INPUT_DEVICE_INTERFACE_TRANSITION" then
		FullRefresh()
	end
end)
