local _, ns = ...

local Options = {}
ns.Options = Options

local category
local registered = false

local function NotifyRefresh(needsBindingUpdate)
	ns.State:SelectPendingLure()
	if needsBindingUpdate then
		ns.ActionController:UpdateBindings()
	end
	ns.HUD:Update()
	if ns.MinimapUI and ns.MinimapUI.Update then
		ns.MinimapUI:Update()
	end
end

local function AddCheckbox(cat, varKey, dbKey, label, tooltip, defaultVal, needsBindings)
	local setting = Settings.RegisterAddOnSetting(
		cat,
		"FISHHOOK_" .. varKey,
		dbKey,
		ns.State.db,
		Settings.VarType.Boolean,
		label,
		defaultVal
	)
	setting:SetValueChangedCallback(function()
		NotifyRefresh(needsBindings)
	end)
	return Settings.CreateCheckbox(cat, setting, tooltip)
end

local function AddDropdown(cat, varKey, dbKey, label, tooltip, defaultVal, items, needsBindings)
	if not (Settings.CreateDropdown and Settings.CreateControlTextContainer) then
		return nil
	end
	local setting = Settings.RegisterAddOnSetting(
		cat,
		"FISHHOOK_" .. varKey,
		dbKey,
		ns.State.db,
		Settings.VarType.String,
		label,
		defaultVal
	)
	local function GetOptions()
		local c = Settings.CreateControlTextContainer()
		for _, item in ipairs(items) do
			c:Add(item.value, item.label, item.tooltip)
		end
		return c:GetData()
	end
	setting:SetValueChangedCallback(function()
		NotifyRefresh(needsBindings)
	end)
	return Settings.CreateDropdown(cat, setting, GetOptions, tooltip)
end

local function AddSlider(cat, varKey, dbKey, label, tooltip, defaultVal, minVal, maxVal, stepVal, isPercent, needsBindings)
	if not (Settings.CreateSlider and Settings.CreateSliderOptions) then
		return nil
	end
	local setting = Settings.RegisterAddOnSetting(
		cat,
		"FISHHOOK_" .. varKey,
		dbKey,
		ns.State.db,
		Settings.VarType.Number,
		label,
		defaultVal
	)
	local sliderOpts = Settings.CreateSliderOptions(minVal, maxVal, stepVal)
	if sliderOpts.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
		sliderOpts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(val)
			if isPercent then
				return string.format("%d%%", math.floor(val * 100 + 0.5))
			end
			return string.format("%ds", math.floor(val + 0.5))
		end)
	end
	setting:SetValueChangedCallback(function()
		NotifyRefresh(needsBindings)
	end)
	return Settings.CreateSlider(cat, setting, sliderOpts, tooltip)
end

local function AddSectionHeader(layout, title)
	if layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title))
	end
end

local function AddActionButton(layout, label, buttonText, onClick, tooltip)
	if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
		layout:AddInitializer(CreateSettingsButtonInitializer(label, buttonText, onClick, tooltip, true))
	end
end

function Options:Register()
	if registered then
		return
	end
	local L = ns.L
	if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting
		and Settings.CreateCheckbox and Settings.RegisterAddOnCategory) then
		print(L.OPTIONS_UNAVAILABLE)
		return
	end

	local rootCategory, rootLayout = Settings.RegisterVerticalLayoutCategory(L.ADDON_NAME)
	category = rootCategory

	local castingCat, castingLayout = rootCategory, rootLayout
	local controllerCat, controllerLayout = rootCategory, rootLayout
	if Settings.RegisterVerticalLayoutSubcategory then
		castingCat, castingLayout = Settings.RegisterVerticalLayoutSubcategory(rootCategory, L.OPT_SUBCAT_CASTING)
		controllerCat, controllerLayout = Settings.RegisterVerticalLayoutSubcategory(rootCategory, L.OPT_SUBCAT_CONTROLLER)
	end

	-- Page 1 (Root): HUD & Display + HUD Elements
	AddSectionHeader(rootLayout, L.OPT_SEC_HUD)
	AddCheckbox(rootCategory, "ENABLED", "enabled", L.OPT_ENABLED, L.OPT_ENABLED_TT, true, true)
	AddCheckbox(rootCategory, "AUTOPOLE", "autoShowWithPole", L.OPT_AUTOPOLE, L.OPT_AUTOPOLE_TT, true, false)
	AddDropdown(rootCategory, "HUD_STYLE", "hudStyle", L.OPT_STYLE, L.OPT_STYLE_TT, "minimal", {
		{ value = "transparent", label = L.OPT_STYLE_TRANSPARENT },
		{ value = "minimal", label = L.OPT_STYLE_MINIMAL },
		{ value = "framed", label = L.OPT_STYLE_FRAMED },
	}, false)
	AddSlider(rootCategory, "HUD_SCALE", "hudScale", L.OPT_SCALE, L.OPT_SCALE_TT, 1.0, 0.75, 1.50, 0.05, true, false)
	AddCheckbox(rootCategory, "HUD_LOCKED", "hudLocked", L.OPT_LOCK, L.OPT_LOCK_TT, true, false)
	AddActionButton(rootLayout, L.OPT_RESET_POS, L.OPT_RESET_POS_BTN, function()
		ns.State:ResetHUDPosition()
		ns.HUD:ApplyPosition()
		ns.HUD:Update()
		print(L.MSG_RESET)
	end, L.OPT_RESET_POS_TT)

	AddSectionHeader(rootLayout, L.OPT_SEC_ELEMENTS)
	AddCheckbox(rootCategory, "SHOW_CATCHES", "showCatchesToNext", L.OPT_SHOW_CATCHES, L.OPT_SHOW_CATCHES_TT, true, false)
	AddCheckbox(rootCategory, "SHOW_TOOLTIP", "showTooltip", L.OPT_SHOW_TOOLTIP, L.OPT_SHOW_TOOLTIP_TT, true, false)
	AddCheckbox(rootCategory, "SHOW_KEYBIND", "showKeybindHint", L.OPT_SHOW_KEYBIND, L.OPT_SHOW_KEYBIND_TT, true, false)
	AddCheckbox(rootCategory, "HUD_RIGHTCLICK_OPTS", "hudRightClickOptions", L.OPT_HUD_RIGHTCLICK_OPTS, L.OPT_HUD_RIGHTCLICK_OPTS_TT, true, false)
	AddCheckbox(rootCategory, "SHOW_MINIMAP", "showMinimapButton", L.OPT_MINIMAP_BTN, L.OPT_MINIMAP_BTN_TT, true, false)
	AddCheckbox(rootCategory, "SHOW_SESSION_LOG", "showSessionLog", L.OPT_SHOW_SESSION_LOG, L.OPT_SHOW_SESSION_LOG_TT, true, false)
	AddDropdown(rootCategory, "SESSION_RESET_MODE", "sessionResetMode", L.OPT_SESSION_RESET, L.OPT_SESSION_RESET_TT, "login", {
		{ value = "login", label = L.OPT_SESSION_RESET_LOGIN },
		{ value = "zone", label = L.OPT_SESSION_RESET_ZONE },
		{ value = "pole", label = L.OPT_SESSION_RESET_POLE },
		{ value = "manual", label = L.OPT_SESSION_RESET_MANUAL },
	}, false)
	AddActionButton(rootLayout, L.OPT_CLEAR_SESSION_LOG, L.OPT_CLEAR_SESSION_LOG_BTN, function()
		ns.State:ClearSessionLog()
		ns.HUD:Update()
		print(L.MSG_SESSION_LOG_CLEARED)
	end, L.OPT_CLEAR_SESSION_LOG_TT)

	-- Page 2: Casting & Lures
	AddSectionHeader(castingLayout, L.OPT_SEC_CASTING)
	AddDropdown(castingCat, "KEYBIND", "keybind", L.OPT_KEYBIND, L.OPT_KEYBIND_TT, "SPACE", {
		{ value = "SPACE", label = L.OPT_KEY_SPACE },
		{ value = "F", label = L.OPT_KEY_F },
		{ value = "G", label = L.OPT_KEY_G },
		{ value = "BUTTON4", label = L.OPT_KEY_BUTTON4 },
		{ value = "BUTTON5", label = L.OPT_KEY_BUTTON5 },
	}, true)
	AddCheckbox(castingCat, "SHIFT_RECAST", "shiftRecast", L.OPT_SHIFT_RECAST, L.OPT_SHIFT_RECAST_TT, true, true)
	AddCheckbox(castingCat, "JUMP_FALLBACK", "smartJumpFallback", L.OPT_JUMPFALLBACK, L.OPT_JUMPFALLBACK_TT, true, true)
	AddCheckbox(castingCat, "AUTO_SOFTTARGET", "autoSoftTarget", L.OPT_SOFTTARGET, L.OPT_SOFTTARGET_TT, true, false)

	AddSectionHeader(castingLayout, L.OPT_SEC_LURES)
	local lureModeInit = AddDropdown(castingCat, "AUTO_LURE_MODE", "autoLureMode", L.OPT_LURE_MODE, L.OPT_LURE_MODE_TT, "smart", {
		{ value = "smart", label = L.OPT_LURE_SMART },
		{ value = "always", label = L.OPT_LURE_ALWAYS },
		{ value = "off", label = L.OPT_LURE_OFF },
	}, true)
	local lurePickInit = AddDropdown(castingCat, "LURE_PRIORITY", "lurePriority", L.OPT_LURE_PICK, L.OPT_LURE_PICK_TT, "best", {
		{ value = "best", label = L.OPT_LURE_BEST },
		{ value = "lowest", label = L.OPT_LURE_LOWEST },
	}, true)
	local lureReapplyInit = AddSlider(castingCat, "LURE_REAPPLY", "lureReapplySeconds", L.OPT_LURE_REAPPLY, L.OPT_LURE_REAPPLY_TT, 15, 0, 60, 5, false, true)
	AddDropdown(castingCat, "LURE_DISPLAY", "lureDisplayMode", L.OPT_LURE_DISPLAY, L.OPT_LURE_DISPLAY_TT, "compact", {
		{ value = "compact", label = L.OPT_LURE_DISPLAY_COMPACT },
		{ value = "named", label = L.OPT_LURE_DISPLAY_NAMED },
	}, false)

	local function IsAutoLureEnabled()
		return ns.State.db and ns.State.db.autoLureMode ~= "off"
	end
	if lureModeInit then
		if lurePickInit and lurePickInit.SetParentInitializer then
			lurePickInit:SetParentInitializer(lureModeInit, IsAutoLureEnabled)
		end
		if lureReapplyInit and lureReapplyInit.SetParentInitializer then
			lureReapplyInit:SetParentInitializer(lureModeInit, IsAutoLureEnabled)
		end
	end

	-- Page 3: Controller
	AddSectionHeader(controllerLayout, L.OPT_SEC_CONTROLLER)
	local gpEnableInit = AddCheckbox(controllerCat, "GP_ENABLED", "gamepadEnabled", L.OPT_GP_ENABLE, L.OPT_GP_ENABLE_TT, true, true)
	local gpHintsInit = AddCheckbox(controllerCat, "GP_HINTS", "gamepadShowHints", L.OPT_GP_HINTS, L.OPT_GP_HINTS_TT, true, false)
	local gpGlyphsInit = AddDropdown(controllerCat, "GP_GLYPHS", "gamepadGlyphSet", L.OPT_GP_GLYPHS, L.OPT_GP_GLYPHS_TT, "auto", {
		{ value = "auto", label = L.OPT_GP_AUTO },
		{ value = "xbox", label = L.OPT_GP_XBOX },
		{ value = "ps", label = L.OPT_GP_PS },
		{ value = "switch", label = L.OPT_GP_SWITCH },
	}, false)
	local gpBindInit = AddDropdown(controllerCat, "GP_BIND", "gamepadKeybind", L.OPT_GP_BIND, L.OPT_GP_BIND_TT, "NONE", {
		{ value = "NONE", label = L.OPT_GP_BIND_NONE },
		{ value = "PAD1", label = L.OPT_GP_BIND_PAD1 },
		{ value = "PAD2", label = L.OPT_GP_BIND_PAD2 },
		{ value = "PAD3", label = L.OPT_GP_BIND_PAD3 },
		{ value = "PAD4", label = L.OPT_GP_BIND_PAD4 },
		{ value = "PADRTRIGGER", label = L.OPT_GP_BIND_PADRTRIGGER },
	}, true)

	local function IsGamepadEnabled()
		return ns.State.db and ns.State.db.gamepadEnabled == true
	end
	if gpEnableInit then
		if gpHintsInit and gpHintsInit.SetParentInitializer then
			gpHintsInit:SetParentInitializer(gpEnableInit, IsGamepadEnabled)
		end
		if gpGlyphsInit and gpGlyphsInit.SetParentInitializer then
			gpGlyphsInit:SetParentInitializer(gpEnableInit, IsGamepadEnabled)
		end
		if gpBindInit and gpBindInit.SetParentInitializer then
			gpBindInit:SetParentInitializer(gpEnableInit, IsGamepadEnabled)
		end
	end

	Settings.RegisterAddOnCategory(rootCategory)
	registered = true
end

function Options:Open()
	if InCombatLockdown() then
		print(ns.L.CANNOT_OPEN_IN_COMBAT)
		return
	end
	if category and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	end
end

function Options:RegisterSlashCommands()
	SLASH_FISHHOOK1 = "/fishhook"
	SLASH_FISHHOOK2 = "/fh"
	SlashCmdList.FISHHOOK = function(msg)
		local cmd = string.lower(string.gsub(msg or "", "^%s*(.-)%s*$", "%1"))
		local L = ns.L
		if cmd == "" or cmd == "options" or cmd == "config" then
			self:Open()
		elseif cmd == "show" then
			ns.State.db.manualShowOverride = not ns.State.db.manualShowOverride
			print(ns.State.db.manualShowOverride and L.MSG_SHOW_ON or L.MSG_SHOW_OFF)
			ns.HUD:Update()
		elseif cmd == "gear" or cmd == "equip" then
			ns.Equipment:ToggleFishingGear()
		elseif cmd == "style" then
			local cur = ns.State.db.hudStyle
			local nextStyle = "minimal"
			local label = L.OPT_STYLE_MINIMAL
			if cur == "minimal" then
				nextStyle = "framed"
				label = L.OPT_STYLE_FRAMED
			elseif cur == "framed" then
				nextStyle = "transparent"
				label = L.OPT_STYLE_TRANSPARENT
			end
			ns.State.db.hudStyle = nextStyle
			print(string.format(L.MSG_STYLE_FMT, label))
			ns.HUD:Update()
		elseif cmd == "lock" then
			ns.State.db.hudLocked = not ns.State.db.hudLocked
			print(ns.State.db.hudLocked and L.MSG_LOCK_ON or L.MSG_LOCK_OFF)
			ns.HUD:Update()
		elseif cmd == "lure" or cmd == "vendor" or cmd == "buy" then
			ns.State:RefreshAll()
			if ns.VendorData then
				ns.VendorData:SetWaypoint(ns.State.runtime.lureVendor)
			end
		elseif cmd == "train" or cmd == "trainer" then
			ns.State:RefreshAll()
			if ns.VendorData then
				ns.VendorData:SetTrainingWaypoint()
			end
		elseif cmd == "reset" then
			ns.State:ResetHUDPosition()
			print(L.MSG_RESET)
			ns.HUD:ApplyPosition()
			ns.HUD:Update()
		elseif cmd == "clear" or cmd == "clearlog" then
			ns.State:ClearSessionLog()
			print(L.MSG_SESSION_LOG_CLEARED)
			ns.HUD:Update()
		elseif cmd == "status" then
			ns.State:RefreshAll()
			local r = ns.State.runtime
			local zone = r.zone or {}
			local cvarState = ns.ActionController:IsSoftTargetApplied() and L.STATUS_ON or L.STATUS_RESTORED
			local actionDesc = ns.ActionController:GetActionLabel()
			local pauseWhy = ns.ActionController:GetLocalizedPauseReason()
			if pauseWhy then
				actionDesc = actionDesc .. " (" .. pauseWhy .. ")"
			end
			print(string.format(
				L.MSG_STATUS_FMT,
				r.baseRank,
				r.maxRank,
				r.effectiveSkill,
				zone.zoneName or L.UNKNOWN_ZONE,
				zone.source or "unknown",
				actionDesc,
				cvarState
			))
		else
			print(L.SLASH_HELP_HEADER)
			print(L.SLASH_HELP_OPTIONS)
			print(L.SLASH_HELP_SHOW)
			print(L.SLASH_HELP_GEAR)
			print(L.SLASH_HELP_STYLE)
			print(L.SLASH_HELP_LOCK)
			print(L.SLASH_HELP_LURE)
			print(L.SLASH_HELP_TRAIN)
			print(L.SLASH_HELP_STATUS)
			print(L.SLASH_HELP_CLEAR)
			print(L.SLASH_HELP_RESET)
		end
	end
end

-- Minimap Addon Compartment entry point referenced in Fishhook.toc
function Fishhook_OnAddonCompartmentClick(_, buttonName)
	if buttonName == "RightButton" then
		Options:Open()
		return
	end
	ns.Equipment:ToggleFishingGear()
end
