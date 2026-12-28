local _, ns = ...

local HUD = {}
ns.HUD = HUD

local ATLAS_SETS = {
	xbox = {
		PAD1 = "gamepad-xbox1-buttona-normal",
		PAD2 = "gamepad-xbox1-buttonb-normal",
		PAD3 = "gamepad-xbox1-buttonx-normal",
		PAD4 = "gamepad-xbox1-buttony-normal",
		PADRTRIGGER = "gamepad-xbox1-rt-normal",
	},
	ps = {
		PAD1 = "gamepad-ps-buttoncrox-normal",
		PAD2 = "gamepad-ps-buttoncircle-normal",
		PAD3 = "gamepad-ps-buttonsquare-normal",
		PAD4 = "gamepad-ps-buttontriangle-normal",
		PADRTRIGGER = "gamepad-ps-r2-normal",
	},
	switch = {
		PAD1 = "gamepad-switch-128x-buttonb-normal",
		PAD2 = "gamepad-switch-128x-buttona-normal",
		PAD3 = "gamepad-switch-128x-buttony-normal",
		PAD4 = "gamepad-switch-128x-buttonx-normal",
		PADRTRIGGER = "gamepad-switch-128x-zr-normal",
	},
}

local MAX_TOOLTIP_LOG_ITEMS = 10
local sessionLogSortBuf = {}

local function SortSessionLog(a, b)
	local ac = a.count or 0
	local bc = b.count or 0
	if ac ~= bc then
		return ac > bc
	end
	return (a.name or "") < (b.name or "")
end

local function FormatSeconds(sec)
	sec = math.max(0, math.floor(sec or 0))
	local m = math.floor(sec / 60)
	local s = sec % 60
	return string.format("%02d:%02d", m, s)
end

local function ApplyTextShadow(fs)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.95)
	return fs
end

local function WireDragAndTooltipScripts(btn, parentFrame)
	btn:SetScript("OnDragStart", function()
		local handler = parentFrame:GetScript("OnDragStart")
		if handler then
			handler(parentFrame)
		end
	end)
	btn:SetScript("OnDragStop", function()
		local handler = parentFrame:GetScript("OnDragStop")
		if handler then
			handler(parentFrame)
		end
	end)
	btn:SetScript("OnEnter", function()
		if ns.State.db and ns.State.db.showTooltip then
			HUD:ShowTooltip(parentFrame)
		end
	end)
	btn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
end

local function CreateBorderEdges(parent, thickness, r, g, b, a)
	local edges = {}
	local top = parent:CreateTexture(nil, "BORDER")
	top:SetColorTexture(r, g, b, a)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(thickness)
	edges.top = top

	local bottom = parent:CreateTexture(nil, "BORDER")
	bottom:SetColorTexture(r, g, b, a)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	bottom:SetHeight(thickness)
	edges.bottom = bottom

	local left = parent:CreateTexture(nil, "BORDER")
	left:SetColorTexture(r, g, b, a)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(thickness)
	edges.left = left

	local right = parent:CreateTexture(nil, "BORDER")
	right:SetColorTexture(r, g, b, a)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetWidth(thickness)
	edges.right = right

	function edges:SetShownState(shown)
		for _, tex in pairs(self) do
			if type(tex) == "table" and tex.SetShown then
				tex:SetShown(shown)
			end
		end
	end

	function edges:SetColor(nr, ng, nb, na)
		top:SetColorTexture(nr, ng, nb, na)
		bottom:SetColorTexture(nr, ng, nb, na)
		left:SetColorTexture(nr, ng, nb, na)
		right:SetColorTexture(nr, ng, nb, na)
	end

	return edges
end

local function ResolveGamepadFamily()
	local db = ns.State.db
	if db and db.gamepadGlyphSet and db.gamepadGlyphSet ~= "auto" then
		return db.gamepadGlyphSet
	end
	if C_GamePad and C_GamePad.GetDeviceMappedState then
		local ok, state = pcall(C_GamePad.GetDeviceMappedState)
		if ok and state and state.labelStyle then
			if state.labelStyle == "Shapes" then
				return "ps"
			elseif state.labelStyle == "Reverse" then
				return "switch"
			end
		end
	end
	return "xbox"
end

local TRAVEL_PAUSE_REASONS = {
	moving = true,
	falling = true,
	swimming = true,
	flying = true,
}

local function IsPausedWeaponSwapReady()
	if InCombatLockdown() then
		return false
	end
	local r = ns.State.runtime
	local ac = ns.ActionController
	if not (r and r.hasPole and ac and ac.mode == "paused") then
		return false
	end
	if not (ns.Equipment and ns.Equipment:HasSavedCombatWeapon()) then
		return false
	end
	return TRAVEL_PAUSE_REASONS[ac.pauseReason] == true
end

function HUD:Create()
	if self.frame then
		return
	end

	local f = CreateFrame("Frame", "FishhookHUD", UIParent)
	f:SetSize(328, 100)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetFrameStrata("MEDIUM")

	-- Translucent backdrop
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.035, 0.047, 0.071, 0.65)

	f.outerBorder = CreateBorderEdges(f, 1, 1, 1, 1, 0.12)

	-- Inner bevel & corner diamonds for Framed (Forever Gold) style
	f.innerFrame = CreateFrame("Frame", nil, f)
	f.innerFrame:SetPoint("TOPLEFT", 2, -2)
	f.innerFrame:SetPoint("BOTTOMRIGHT", -2, 2)
	f.innerBorder = CreateBorderEdges(f.innerFrame, 1, 0.37, 0.29, 0.14, 0.9)

	f.corners = {}
	local cornerPoints = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
	for _, pt in ipairs(cornerPoints) do
		local c = f:CreateTexture(nil, "OVERLAY")
		c:SetSize(6, 6)
		c:SetPoint(pt, f, pt, 0, 0)
		c:SetColorTexture(0.85, 0.71, 0.40, 1.0)
		if c.SetRotation then
			c:SetRotation(math.rad(45))
		end
		table.insert(f.corners, c)
	end

	-- Row 1: Concise Area + Catch Chance
	f.catchText = ApplyTextShadow(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.catchText:SetPoint("TOPRIGHT", -10, -8)
	f.catchText:SetJustifyH("RIGHT")

	f.zoneText = ApplyTextShadow(f:CreateFontString(nil, "OVERLAY", "GameFontNormal"))
	f.zoneText:SetPoint("TOPLEFT", 10, -8)
	f.zoneText:SetPoint("RIGHT", f.catchText, "LEFT", -6, 0)
	f.zoneText:SetJustifyH("LEFT")
	f.zoneText:SetWordWrap(false)
	f.zoneText:SetTextColor(0.98, 0.86, 0.55)

	f.headerDivider = f:CreateTexture(nil, "ARTWORK")
	f.headerDivider:SetHeight(1)
	f.headerDivider:SetPoint("TOPLEFT", 8, -23)
	f.headerDivider:SetPoint("TOPRIGHT", -8, -23)
	f.headerDivider:SetColorTexture(1, 1, 1, 0.10)

	-- Row 2: Skill + Zone Thresholds
	f.zoneReqText = ApplyTextShadow(f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"))
	f.zoneReqText:SetPoint("TOPRIGHT", -10, -27)
	f.zoneReqText:SetJustifyH("RIGHT")
	f.zoneReqText:SetTextColor(0.75, 0.80, 0.86)

	f.skillText = ApplyTextShadow(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.skillText:SetPoint("TOPLEFT", 10, -27)
	f.skillText:SetPoint("RIGHT", f.zoneReqText, "LEFT", -6, 0)
	f.skillText:SetJustifyH("LEFT")
	f.skillText:SetWordWrap(false)

	-- Row 3: Progress bar + Fishbringer catches-to-next + Session count
	f.progressGroup = CreateFrame("Frame", nil, f)
	f.progressGroup:SetPoint("TOPLEFT", 10, -44)
	f.progressGroup:SetPoint("TOPRIGHT", -10, -44)
	f.progressGroup:SetHeight(24)

	f.barBg = f.progressGroup:CreateTexture(nil, "BACKGROUND")
	f.barBg:SetPoint("TOPLEFT")
	f.barBg:SetPoint("TOPRIGHT")
	f.barBg:SetHeight(5)
	f.barBg:SetColorTexture(0.08, 0.11, 0.16, 0.90)

	f.bar = CreateFrame("StatusBar", nil, f.progressGroup)
	f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT")
	f.bar:SetPoint("BOTTOMRIGHT", f.barBg, "BOTTOMRIGHT")
	f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.bar:SetStatusBarColor(0.28, 0.78, 0.56, 1.0)
	f.bar:SetMinMaxValues(0, 300)
	f.bar:SetValue(0)

	f.catchesNextText = ApplyTextShadow(f.progressGroup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.catchesNextText:SetPoint("TOPLEFT", 0, -10)
	f.catchesNextText:SetJustifyH("LEFT")
	f.catchesNextText:SetTextColor(0.84, 0.88, 0.94)

	f.sessionText = ApplyTextShadow(f.progressGroup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.sessionText:SetPoint("TOPRIGHT", 0, -10)
	f.sessionText:SetJustifyH("RIGHT")
	f.sessionText:SetTextColor(0.84, 0.88, 0.94)

	f.catchesNextText:SetPoint("RIGHT", f.sessionText, "LEFT", -6, 0)
	f.catchesNextText:SetWordWrap(false)

	f.trainButton = CreateFrame("Button", nil, f.progressGroup)
	f.trainButton:SetHeight(14)
	f.trainButton:SetPoint("TOPLEFT", 0, -8)
	f.trainButton:SetPoint("RIGHT", f.sessionText, "LEFT", -6, 0)
	f.trainButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f.trainButton:RegisterForDrag("LeftButton")
	f.trainButton:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			if (not InCombatLockdown()) and ns.State.db and ns.State.db.hudRightClickOptions ~= false and ns.Options and ns.Options.Open then
				ns.Options:Open()
			end
			return
		end
		if ns.State:NeedsTraining() and ns.VendorData then
			ns.VendorData:SetTrainingWaypoint()
		end
	end)
	WireDragAndTooltipScripts(f.trainButton, f)

	-- Row 4: Footer (Lure status + One-Button Action Pill)
	f.footerDivider = f:CreateTexture(nil, "ARTWORK")
	f.footerDivider:SetHeight(1)
	f.footerDivider:SetPoint("BOTTOMLEFT", 8, 28)
	f.footerDivider:SetPoint("BOTTOMRIGHT", -8, 28)
	f.footerDivider:SetColorTexture(1, 1, 1, 0.10)

	f.actionPill = CreateFrame("Button", "FishhookHUDActionButton", f, "SecureActionButtonTemplate")
	f.actionPill:SetSize(104, 18)
	f.actionPill:SetPoint("BOTTOMRIGHT", -10, 6)
	f.actionPill:RegisterForClicks("AnyUp")
	f.actionPill:SetAttribute("useOnKeyDown", false)
	f.actionPill.bg = f.actionPill:CreateTexture(nil, "BACKGROUND")
	f.actionPill.bg:SetAllPoints()
	f.actionPill.bg:SetColorTexture(0.08, 0.24, 0.36, 0.85)
	f.actionPill.border = CreateBorderEdges(f.actionPill, 1, 0.30, 0.65, 0.90, 0.75)

	f.actionGlyph = f.actionPill:CreateTexture(nil, "ARTWORK")
	f.actionGlyph:SetSize(14, 14)
	f.actionGlyph:SetPoint("LEFT", 4, 0)
	f.actionGlyph:Hide()

	f.actionText = ApplyTextShadow(f.actionPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.actionText:SetPoint("CENTER", 0, 0)
	f.actionText:SetJustifyH("CENTER")

	f.actionPill:SetScript("PostClick", function(btn, button)
		if button == "RightButton" then
			if (not InCombatLockdown()) and ns.State.db and ns.State.db.hudRightClickOptions ~= false and ns.Options and ns.Options.Open then
				ns.Options:Open()
			end
			return
		end
		if InCombatLockdown() and btn:GetAttribute("type1") == "macro" and ns.Equipment and ns.Equipment.OnSecureTogglePostClick then
			ns.Equipment:OnSecureTogglePostClick(btn)
		elseif button == "LeftButton" and IsPausedWeaponSwapReady() and ns.Equipment and ns.Equipment.EquipCombatGear then
			ns.Equipment:EquipCombatGear()
			ns.ActionController:UpdateBindings()
			HUD:Update()
			if ns.MinimapUI and ns.MinimapUI.Update then
				ns.MinimapUI:Update()
			end
		end
	end)
	f.actionPill:SetScript("OnEnter", function()
		local r = ns.State.runtime
		if (r.inCombat or InCombatLockdown()) and r.hasPole and ns.Equipment and ns.Equipment:HasSavedCombatWeapon() then
			GameTooltip:SetOwner(f.actionPill, "ANCHOR_TOP")
			GameTooltip:SetText(ns.L.TT_COMBAT_SWAP_TITLE, 1.0, 0.84, 0.40)
			GameTooltip:AddLine(ns.L.TT_COMBAT_SWAP_HINT, 0.95, 0.95, 0.95, true)
			GameTooltip:Show()
		elseif IsPausedWeaponSwapReady() then
			GameTooltip:SetOwner(f.actionPill, "ANCHOR_TOP")
			GameTooltip:SetText(ns.L.ACTION_EQUIP_WEAPONS, 1.0, 0.84, 0.40)
			GameTooltip:AddLine(ns.L.TT_PAUSED_SWAP_HINT, 0.95, 0.95, 0.95, true)
			GameTooltip:Show()
		elseif ns.State.db and ns.State.db.showTooltip then
			HUD:ShowTooltip(f)
		end
	end)
	f.actionPill:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	f.lureIcon = f:CreateTexture(nil, "ARTWORK")
	f.lureIcon:SetSize(14, 14)
	f.lureIcon:SetPoint("BOTTOMLEFT", 10, 8)
	f.lureIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.lureIcon:Hide()

	f.lureText = ApplyTextShadow(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
	f.lureText:SetPoint("BOTTOMLEFT", 10, 9)
	f.lureText:SetPoint("RIGHT", f.actionPill, "LEFT", -8, 0)
	f.lureText:SetJustifyH("LEFT")
	f.lureText:SetWordWrap(false)

	f.lureButton = CreateFrame("Button", "FishhookHUDLureButton", f, "SecureActionButtonTemplate")
	f.lureButton:SetHeight(18)
	f.lureButton:SetPoint("BOTTOMLEFT", 10, 6)
	f.lureButton:SetPoint("RIGHT", f.actionPill, "LEFT", -6, 0)
	f.lureButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f.lureButton:SetAttribute("useOnKeyDown", false)
	f.lureButton:RegisterForDrag("LeftButton")
	f.lureButton:SetScript("PostClick", function(btn, button)
		if button == "RightButton" then
			if (not InCombatLockdown()) and ns.State.db and ns.State.db.hudRightClickOptions ~= false and ns.Options and ns.Options.Open then
				ns.Options:Open()
			end
			return
		end
		local r = ns.State.runtime
		if r.bagLureCount == 0 and r.lureVendor and ns.VendorData then
			if btn:GetAttribute("type1") == "macro" then
				ns.VendorData:MarkIfTargeted(r.lureVendor)
			else
				ns.VendorData:SetWaypoint(r.lureVendor)
				HUD:Update()
			end
		end
	end)
	WireDragAndTooltipScripts(f.lureButton, f)

	-- Dragging and right-click options
	f:SetScript("OnDragStart", function(frame)
		if InCombatLockdown() then
			return
		end
		local db = ns.State.db
		if (not db.hudLocked) or IsAltKeyDown() then
			frame.isDragging = true
			HUD:ApplyStyle()
			frame:StartMoving()
		end
	end)
	f:SetScript("OnDragStop", function(frame)
		if not InCombatLockdown() then
			frame:StopMovingOrSizing()
		end
		frame.isDragging = false
		HUD:ApplyStyle()
		local point, _, relativePoint, x, y = frame:GetPoint()
		ns.State.db.position = {
			point = point or "CENTER",
			relativePoint = relativePoint or "CENTER",
			x = math.floor((x or 0) + 0.5),
			y = math.floor((y or 0) + 0.5),
		}
	end)
	f:SetScript("OnHide", function(frame)
		if frame.isDragging then
			if not InCombatLockdown() then
				frame:StopMovingOrSizing()
			end
			frame.isDragging = false
			HUD:ApplyStyle()
		end
	end)
	f:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and ns.State.db and ns.State.db.hudRightClickOptions ~= false and ns.Options and ns.Options.Open then
			ns.Options:Open()
		end
	end)

	-- Hover Tooltip
	f:SetScript("OnEnter", function(frame)
		if ns.State.db and ns.State.db.showTooltip then
			HUD:ShowTooltip(frame)
		end
	end)
	f:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	self.frame = f
	self.lastStyle = nil
	self.lastScale = nil
	self.lastShowProgress = nil
	self.lastDragging = nil
	self.lastLureMacro = false
	if ns.Equipment and ns.Equipment.RegisterSecureButton then
		ns.Equipment:RegisterSecureButton(f.actionPill, true)
	end
	self:ApplyPosition()
	self:ApplyStyle()
end

function HUD:ApplyPosition()
	if not self.frame or self.frame.isDragging or InCombatLockdown() then
		return
	end
	local f = self.frame
	local pos = ns.State.db.position or ns.State.DEFAULTS.position
	f:ClearAllPoints()
	f:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
end

function HUD:ApplyStyle()
	if not self.frame then
		return
	end
	local f = self.frame
	local db = ns.State.db
	local inCombat = InCombatLockdown()

	local scale = db.hudScale or 1.0
	if (not inCombat) and self.lastScale ~= scale then
		f:SetScale(scale)
		self.lastScale = scale
	end

	local style = db.hudStyle or "minimal"
	local dragging = (f.isDragging == true)
	if self.lastStyle ~= style or self.lastDragging ~= dragging then
		if style == "framed" then
			f.bg:SetColorTexture(0.043, 0.051, 0.078, 0.86)
			f.outerBorder:SetShownState(true)
			f.outerBorder:SetColor(0.784, 0.635, 0.325, 0.95)
			f.innerBorder:SetShownState(true)
			f.headerDivider:Show()
			f.footerDivider:Show()
			for _, c in ipairs(f.corners) do
				c:Show()
			end
		elseif style == "transparent" then
			f.bg:SetColorTexture(0, 0, 0, dragging and 0.45 or 0)
			f.outerBorder:SetShownState(false)
			f.innerBorder:SetShownState(false)
			f.headerDivider:Hide()
			f.footerDivider:Hide()
			for _, c in ipairs(f.corners) do
				c:Hide()
			end
		else
			f.bg:SetColorTexture(0.035, 0.047, 0.071, 0.65)
			f.outerBorder:SetShownState(true)
			f.outerBorder:SetColor(1, 1, 1, 0.12)
			f.innerBorder:SetShownState(false)
			f.headerDivider:Show()
			f.footerDivider:Show()
			for _, c in ipairs(f.corners) do
				c:Hide()
			end
		end
		self.lastStyle = style
		self.lastDragging = dragging
	end

	local showProgress = (db.showCatchesToNext == true)
	if (not inCombat) and self.lastShowProgress ~= showProgress then
		f.progressGroup:SetShown(showProgress)
		f:SetHeight(showProgress and 100 or 74)
		self.lastShowProgress = showProgress
	end
end

function HUD:UpdateActionPill()
	local f = self.frame
	local db = ns.State.db
	local r = ns.State.runtime
	local inCombat = InCombatLockdown() or r.inCombat
	local hasCombatSwap = ns.Equipment and ns.Equipment:HasSavedCombatWeapon()

	if inCombat and r.hasPole and hasCombatSwap then
		f.actionPill.bg:SetColorTexture(0.58, 0.12, 0.12, 0.95)
		f.actionPill.border:SetColor(1.0, 0.42, 0.28, 0.95)
		f.actionText:SetTextColor(1.0, 0.94, 0.86)
		f.actionGlyph:Hide()
		f.actionText:ClearAllPoints()
		f.actionText:SetPoint("CENTER", 0, 0)
		f.actionText:SetText(ns.L.ACTION_EQUIP_WEAPONS)
		if not InCombatLockdown() then
			local w = f.actionText:GetStringWidth() + 14
			f.actionPill:SetWidth(math.max(104, math.ceil(w)))
		end
		return
	elseif inCombat and not r.hasPole then
		f.actionPill.bg:SetColorTexture(0.06, 0.36, 0.24, 0.90)
		f.actionPill.border:SetColor(0.24, 0.85, 0.56, 0.88)
		f.actionText:SetTextColor(0.84, 1.0, 0.90)
		f.actionGlyph:Hide()
		f.actionText:ClearAllPoints()
		f.actionText:SetPoint("CENTER", 0, 0)
		f.actionText:SetText(ns.L.ACTION_WEAPONS_READY)
		if not InCombatLockdown() then
			local w = f.actionText:GetStringWidth() + 14
			f.actionPill:SetWidth(math.max(104, math.ceil(w)))
		end
		return
	end

	if IsPausedWeaponSwapReady() then
		f.actionPill.bg:SetColorTexture(0.26, 0.22, 0.14, 0.90)
		f.actionPill.border:SetColor(0.85, 0.68, 0.32, 0.85)
		f.actionText:SetTextColor(0.98, 0.92, 0.78)
		f.actionGlyph:Hide()
		f.actionText:ClearAllPoints()
		f.actionText:SetPoint("CENTER", 0, 0)
		f.actionText:SetText(ns.L.ACTION_EQUIP_WEAPONS)
		if not InCombatLockdown() then
			local w = f.actionText:GetStringWidth() + 14
			f.actionPill:SetWidth(math.max(104, math.ceil(w)))
		end
		return
	end

	local mode = ns.ActionController.mode
	local label = ns.ActionController:GetActionLabel()
	local minWidth = (r.hasPole and hasCombatSwap) and 104 or 0

	if not r.hasPole or mode == "paused" then
		f.actionPill.bg:SetColorTexture(0.12, 0.14, 0.19, 0.82)
		f.actionPill.border:SetColor(0.45, 0.50, 0.58, 0.55)
		f.actionText:SetTextColor(0.74, 0.78, 0.84)
	elseif mode == "lure" then
		f.actionPill.bg:SetColorTexture(0.45, 0.27, 0.05, 0.88)
		f.actionPill.border:SetColor(0.95, 0.68, 0.22, 0.88)
		f.actionText:SetTextColor(1.0, 0.92, 0.72)
	elseif mode == "reel" then
		f.actionPill.bg:SetColorTexture(0.06, 0.36, 0.24, 0.90)
		f.actionPill.border:SetColor(0.24, 0.85, 0.56, 0.88)
		f.actionText:SetTextColor(0.84, 1.0, 0.90)
	else
		f.actionPill.bg:SetColorTexture(0.07, 0.26, 0.42, 0.88)
		f.actionPill.border:SetColor(0.32, 0.68, 0.95, 0.88)
		f.actionText:SetTextColor(0.88, 0.95, 1.0)
	end

	local showHint = (db.showKeybindHint ~= false)
	local usedAtlas = false
	if showHint and r.gamepadActive and db.gamepadShowHints and db.gamepadKeybind ~= "NONE" and C_Texture and C_Texture.GetAtlasInfo then
		local family = ResolveGamepadFamily()
		local atlasMap = ATLAS_SETS[family]
		local atlasName = atlasMap and atlasMap[db.gamepadKeybind] or nil
		if atlasName and C_Texture.GetAtlasInfo(atlasName) then
			f.actionGlyph:SetAtlas(atlasName)
			f.actionGlyph:Show()
			f.actionText:ClearAllPoints()
			f.actionText:SetPoint("LEFT", f.actionGlyph, "RIGHT", 4, 0)
			f.actionText:SetText(label)
			if not InCombatLockdown() then
				local w = f.actionText:GetStringWidth() + 26
				f.actionPill:SetWidth(math.max(66, minWidth, math.ceil(w)))
			end
			usedAtlas = true
		end
	end

	if not usedAtlas then
		f.actionGlyph:Hide()
		f.actionText:ClearAllPoints()
		f.actionText:SetPoint("CENTER", 0, 0)
		if showHint then
			local keyText = db.keybind or "SPACE"
			if r.gamepadActive and db.gamepadShowHints and db.gamepadKeybind ~= "NONE" then
				keyText = db.gamepadKeybind
			end
			f.actionText:SetText(string.format("[%s] %s", keyText, label))
			if not InCombatLockdown() then
				local w = f.actionText:GetStringWidth() + 14
				f.actionPill:SetWidth(math.max(76, minWidth, math.ceil(w)))
			end
		else
			f.actionText:SetText(label)
			if not InCombatLockdown() then
				local w = f.actionText:GetStringWidth() + 14
				f.actionPill:SetWidth(math.max(58, minWidth, math.ceil(w)))
			end
		end
	end
end

local function SetLureRow(f, iconID, alpha, text, r, g, b)
	local hasIcon = (iconID ~= nil)
	if f.lureHasIcon ~= hasIcon then
		f.lureHasIcon = hasIcon
		f.lureText:ClearAllPoints()
		if hasIcon then
			f.lureIcon:Show()
			f.lureText:SetPoint("LEFT", f.lureIcon, "RIGHT", 5, 0)
		else
			f.lureIcon:Hide()
			f.lureText:SetPoint("BOTTOMLEFT", 10, 9)
		end
		f.lureText:SetPoint("RIGHT", f.actionPill, "LEFT", -8, 0)
	end
	if hasIcon then
		if f.lureIconID ~= iconID then
			f.lureIcon:SetTexture(iconID)
			f.lureIconID = iconID
		end
		local nextAlpha = alpha or 1.0
		if f.lureIconAlpha ~= nextAlpha then
			f.lureIcon:SetAlpha(nextAlpha)
			f.lureIconAlpha = nextAlpha
		end
	else
		f.lureIconID = nil
		f.lureIconAlpha = nil
	end
	f.lureText:SetText(text)
	if f.lureColorR ~= r or f.lureColorG ~= g or f.lureColorB ~= b then
		f.lureText:SetTextColor(r, g, b)
		f.lureColorR, f.lureColorG, f.lureColorB = r, g, b
	end
end

function HUD:UpdateLureRow()
	if not self.frame or not self.frame:IsShown() then
		return
	end
	local f = self.frame
	local db = ns.State.db
	local r = ns.State.runtime
	local L = ns.L
	local zone = r.zone or {}
	local isCompactLure = (db.lureDisplayMode ~= "named")
	local canTargetVendor = false

	if r.activeLure and (r.activeLure.timeLeft or 0) > 0 then
		local txt = isCompactLure
			and string.format(L.LURE_ACTIVE_COMPACT_FMT, r.activeLure.bonus or 0, FormatSeconds(r.activeLure.timeLeft))
			or string.format(L.LURE_ACTIVE_FMT, r.activeLure.name or L.LURE_DEFAULT_NAME, r.activeLure.bonus or 0, FormatSeconds(r.activeLure.timeLeft))
		SetLureRow(f, r.activeLure.icon, 1.0, txt, 0.42, 0.92, 0.98)
	elseif r.pendingLure then
		local txt = isCompactLure
			and string.format(L.LURE_READY_COMPACT_FMT, r.pendingLure.bonus, r.pendingLure.count)
			or string.format(L.LURE_READY_FMT, r.pendingLure.name, r.pendingLure.bonus, r.pendingLure.count)
		SetLureRow(f, r.pendingLure.icon, 0.85, txt, 0.98, 0.78, 0.34)
	elseif db.autoLureMode == "off" then
		SetLureRow(f, nil, 1.0, L.LURE_MANUAL_MODE, 0.65, 0.70, 0.76)
	elseif db.autoLureMode == "smart" and zone.noEscapeSkill and r.effectiveSkill >= zone.noEscapeSkill then
		SetLureRow(f, nil, 1.0, L.LURE_NOT_NEEDED, 0.55, 0.86, 0.65)
	elseif r.lureVendor then
		local zoneSub = zone.subZoneName
		local isNear = ns.VendorData and ns.VendorData:IsNearVendor(r.lureVendor, zoneSub) or false
		canTargetVendor = (r.bagLureCount == 0 and ns.VendorData
			and ns.VendorData:CanTargetActiveVendor(r.lureVendor, zoneSub, isNear)) or false
		if canTargetVendor then
			SetLureRow(f, nil, 1.0, string.format(L.LURE_TARGET_FMT, r.lureVendor.name), 0.42, 0.92, 0.98)
		else
			local targetLabel = (ns.VendorData and ns.VendorData:GetVendorDisplayLabel(r.lureVendor, zoneSub, isNear))
				or r.lureVendor.hub
				or r.lureVendor.name
			SetLureRow(f, nil, 1.0, string.format(L.LURE_BUY_FMT, targetLabel), 0.98, 0.80, 0.36)
		end
	else
		SetLureRow(f, nil, 1.0, L.LURE_NONE_IN_BAGS, 0.70, 0.74, 0.78)
	end

	self:SyncLureButton(canTargetVendor)
end

function HUD:Update()
	if not self.frame then
		self:Create()
	end
	local f = self.frame
	local db = ns.State.db
	local r = ns.State.runtime
	local L = ns.L

	self:ApplyStyle()

	local shouldShow = db.enabled and (db.manualShowOverride or (not db.autoShowWithPole) or r.hasPole)
	if not InCombatLockdown() then
		f:SetShown(shouldShow)
	end
	if not f:IsShown() then
		return
	end

	-- Row 1: Concise area name + Catch Chance
	local zone = r.zone or {}
	local displayArea = zone.zoneName or L.UNKNOWN_ZONE
	if zone.source == "subzone" and zone.subZoneName and zone.subZoneName ~= "" then
		displayArea = zone.subZoneName .. " (" .. L.SOURCE_SUBZONE .. ")"
	elseif zone.source == "instance" then
		displayArea = displayArea .. " (" .. L.SOURCE_INSTANCE .. ")"
	end
	f.zoneText:SetText(displayArea)

	local catchLabel
	local cr, cg, cb
	if r.catchChance == nil then
		catchLabel = L.CATCH_UNKNOWN
		cr, cg, cb = 0.65, 0.70, 0.76
	elseif r.catchChance == 0 then
		catchLabel = string.format(L.CATCH_RATE_FMT, 0)
		cr, cg, cb = 0.96, 0.25, 0.25
	elseif r.catchChance >= 100 then
		catchLabel = string.format(L.CATCH_RATE_FMT, 100)
		cr, cg, cb = 0.25, 0.85, 0.35
	elseif r.catchChance <= 50 then
		catchLabel = string.format(L.CATCH_RATE_FMT, r.catchChance)
		cr, cg, cb = 1.0, 0.50, 0.25
	else
		catchLabel = string.format(L.CATCH_RATE_FMT, r.catchChance)
		cr, cg, cb = 1.0, 0.92, 0.25
	end
	f.catchText:SetText(catchLabel)
	f.catchText:SetTextColor(cr, cg, cb)
	f.zoneText:SetTextColor(cr, cg, cb)

	-- Row 2: Skill + Zone reqs
	if r.hasFishing then
		local bonus = r.modifier + r.tempPoints
		if bonus > 0 then
			f.skillText:SetText(string.format(L.SKILL_READOUT, r.baseRank, bonus, r.maxRank, r.effectiveSkill))
		else
			f.skillText:SetText(string.format(L.SKILL_READOUT_NO_BONUS, r.baseRank, r.maxRank))
		end
	else
		f.skillText:SetText(L.SKILL_NOT_LEARNED)
	end

	if zone.minSkill and zone.noEscapeSkill then
		f.zoneReqText:SetText(string.format(L.ZONE_REQ_FMT, zone.minSkill, zone.noEscapeSkill))
	else
		f.zoneReqText:SetText(L.ZONE_REQ_UNKNOWN)
	end

	-- Row 3: Progress bar + Fishbringer catches-to-next + Session
	if db.showCatchesToNext then
		local maxVal = math.max(1, r.maxRank)
		f.bar:SetMinMaxValues(0, maxVal)
		f.bar:SetValue(math.min(maxVal, r.baseRank))

		local sinceUp = ns.State.charDb and ns.State.charDb.catchesSinceSkillUp or 0
		if ns.State:NeedsTraining() then
			f.bar:SetStatusBarColor(0.95, 0.72, 0.20, 1.0)
			f.catchesNextText:SetText(L.SKILL_TRAIN_NOW)
			f.catchesNextText:SetTextColor(1.0, 0.78, 0.25)
			f.sessionText:SetText(string.format(L.LEVEL_AND_SESSION_FMT, sinceUp, r.sessionCaught))
		elseif r.maxRank > 0 and r.baseRank < r.maxRank then
			f.bar:SetStatusBarColor(0.28, 0.78, 0.56, 1.0)
			f.catchesNextText:SetText(string.format(L.CATCHES_TO_NEXT_FMT, r.skillUpChance, r.catchesToNext))
			f.catchesNextText:SetTextColor(0.84, 0.88, 0.94)
			f.sessionText:SetText(string.format(L.LEVEL_AND_SESSION_FMT, sinceUp, r.sessionCaught))
		else
			f.bar:SetStatusBarColor(0.25, 0.85, 0.35, 1.0)
			f.catchesNextText:SetText(string.format(L.SKILL_CAPPED_FMT, r.maxRank))
			f.catchesNextText:SetTextColor(0.25, 0.85, 0.35)
			f.sessionText:SetText(string.format(L.SESSION_CAUGHT_FMT, r.sessionCaught))
		end
	end

	-- Row 4: Lure icon + text + Action Pill
	self:UpdateLureRow()
	self:UpdateActionPill()
end

function HUD:SyncLureButton(precomputedCanTarget)
	if not self.frame or not self.frame.lureButton or InCombatLockdown() then
		return
	end
	local r = ns.State.runtime
	local canTarget = precomputedCanTarget
	if canTarget == nil then
		local zone = r.zone or {}
		canTarget = (r.bagLureCount == 0 and r.lureVendor and ns.VendorData
			and ns.VendorData:CanTargetActiveVendor(r.lureVendor, zone.subZoneName)) or false
	end

	local nextMacro = nil
	if canTarget and r.lureVendor then
		local tmCmd = SLASH_TARGET_MARKER1 or "/tm"
		nextMacro = string.format("/cleartarget\n/targetexact %s\n%s [exists] !1", r.lureVendor.name, tmCmd)
	end

	if self.lastLureMacro == nextMacro then
		return
	end

	if nextMacro then
		self.frame.lureButton:SetAttribute("type1", "macro")
		self.frame.lureButton:SetAttribute("macrotext1", nextMacro)
	else
		self.frame.lureButton:SetAttribute("type1", nil)
		self.frame.lureButton:SetAttribute("macrotext1", nil)
	end
	self.lastLureMacro = nextMacro
end

function HUD:ShowTooltip(owner)
	local r = ns.State.runtime
	local L = ns.L
	local zone = r.zone or {}

	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	local title = zone.zoneName or L.UNKNOWN_ZONE
	if zone.subZoneName and zone.subZoneName ~= "" and zone.subZoneName ~= zone.zoneName then
		title = title .. " — " .. zone.subZoneName
	end
	GameTooltip:SetText(title, 1.0, 0.84, 0.40)

	if zone.source == "subzone" then
		GameTooltip:AddLine(L.TT_SOURCE_SUBZONE, 0.65, 0.70, 0.76)
	elseif zone.source == "instance" then
		GameTooltip:AddLine(L.TT_SOURCE_INSTANCE, 0.65, 0.70, 0.76)
	elseif zone.source == "unknown" then
		GameTooltip:AddLine(L.TT_SOURCE_UNKNOWN, 0.65, 0.70, 0.76)
	end

	GameTooltip:AddLine(" ")
	if r.hasPole then
		local poleLabel = r.poleBonus > 0 and string.format("+%d (%s)", r.poleBonus, r.poleName) or r.poleName
		GameTooltip:AddDoubleLine(L.TT_POLE_BONUS, poleLabel, 0.75, 0.80, 0.86, 0.40, 0.92, 0.60)
	else
		GameTooltip:AddDoubleLine(L.TT_POLE_BONUS, L.TT_POLE_NONE, 0.75, 0.80, 0.86, 0.65, 0.65, 0.65)
	end
	if r.gearBonus > r.poleBonus then
		GameTooltip:AddDoubleLine(L.TT_GEAR_BONUS, string.format("+%d", r.gearBonus), 0.75, 0.80, 0.86, 0.40, 0.92, 0.60)
	end

	local hasActiveLure = r.activeLure and (r.activeLure.timeLeft or 0) > 0
	if hasActiveLure and ns.State.db.lureDisplayMode ~= "named" then
		GameTooltip:AddDoubleLine(
			L.TT_ACTIVE_LURE,
			string.format("%s (+%d)", r.activeLure.name or L.LURE_DEFAULT_NAME, r.activeLure.bonus or 0),
			0.75, 0.80, 0.86,
			0.42, 0.92, 0.98
		)
	end
	local totalBonus = (r.modifier or 0) + (r.tempPoints or 0)
	local accountedGear = math.max(r.gearBonus or 0, r.poleBonus or 0)
	local lureBonus = hasActiveLure and (r.activeLure.bonus or 0) or 0
	local otherBonus = totalBonus - accountedGear - lureBonus
	if otherBonus > 0 then
		GameTooltip:AddDoubleLine(L.TT_OTHER_BONUS, string.format("+%d", otherBonus), 0.75, 0.80, 0.86, 0.40, 0.92, 0.60)
	end

	if ns.State:NeedsTraining() then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(ns.State:GetTrainingHint(), 1.0, 0.85, 0.45, true)
		GameTooltip:AddLine(L.TT_TRAIN_WAY_HINT, 0.42, 0.92, 0.98)
	end

	if zone.fish and zone.fish ~= "" then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.TT_NOTABLE_FISH, 0.65, 0.70, 0.76)
		GameTooltip:AddLine(zone.fish, 0.92, 0.94, 0.98, true)
	end

	local sessionLog = ns.State.db.showSessionLog and ns.State.charDb and ns.State.charDb.sessionLog or nil
	if type(sessionLog) == "table" then
		for i = #sessionLogSortBuf, 1, -1 do
			sessionLogSortBuf[i] = nil
		end
		for _, entry in pairs(sessionLog) do
			if type(entry) == "table" and (entry.count or 0) > 0 and entry.name then
				table.insert(sessionLogSortBuf, entry)
			end
		end
		if #sessionLogSortBuf > 0 then
			table.sort(sessionLogSortBuf, SortSessionLog)
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(L.TT_SESSION_LOG, 0.65, 0.70, 0.76)
			local shownCount = math.min(#sessionLogSortBuf, MAX_TOOLTIP_LOG_ITEMS)
			for i = 1, shownCount do
				local entry = sessionLogSortBuf[i]
				local qr, qg, qb = 1, 1, 1
				if entry.quality ~= nil and C_Item and C_Item.GetItemQualityColor then
					local rCol, gCol, bCol = C_Item.GetItemQualityColor(entry.quality)
					if type(rCol) == "number" then
						qr, qg, qb = rCol, gCol, bCol
					end
				end
				local label = entry.icon
					and string.format("|T%s:12:12:0:0:64:64:5:59:5:59|t %s", tostring(entry.icon), entry.name)
					or entry.name
				GameTooltip:AddDoubleLine(label, string.format("x%d", entry.count), qr, qg, qb, 1, 1, 1)
			end
			if #sessionLogSortBuf > MAX_TOOLTIP_LOG_ITEMS then
				GameTooltip:AddLine(string.format(L.TT_SESSION_LOG_MORE_FMT, #sessionLogSortBuf - MAX_TOOLTIP_LOG_ITEMS), 0.65, 0.70, 0.76)
			end
		end
	end

	if r.bagLureCount == 0 then
		GameTooltip:AddLine(" ")
		if r.lureVendor then
			GameTooltip:AddDoubleLine(
				L.TT_BUY_LURES,
				string.format("%s (%s, %.1f, %.1f)", r.lureVendor.name, r.lureVendor.hub, r.lureVendor.x, r.lureVendor.y),
				0.75, 0.80, 0.86,
				0.98, 0.82, 0.36
			)
			if ns.VendorData and ns.VendorData:CanTargetActiveVendor(r.lureVendor, zone.subZoneName) then
				GameTooltip:AddLine(string.format(L.TT_BUY_LURES_TARGET_HINT, r.lureVendor.name), 0.42, 0.92, 0.98)
			else
				GameTooltip:AddLine(L.TT_BUY_LURES_WAY_HINT, 0.42, 0.92, 0.98)
			end
		else
			GameTooltip:AddDoubleLine(L.TT_BUY_LURES, L.TT_BUY_LURES_NONE, 0.75, 0.80, 0.86, 0.65, 0.65, 0.65)
		end
	end

	local pauseWhy = ns.ActionController:GetLocalizedPauseReason()
	if ns.ActionController.mode == "paused" and pauseWhy then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(string.format(L.TT_PAUSED_FMT, pauseWhy), 0.98, 0.62, 0.30)
	end

	GameTooltip:AddLine(" ")
	if ns.State.db.shiftRecast and r.hasPole then
		GameTooltip:AddLine(string.format(L.TT_SHIFT_RECAST_FMT, ns.State.db.keybind or "SPACE"), 0.42, 0.92, 0.98)
	end
	local allowRightClick = (ns.State.db.hudRightClickOptions ~= false)
	if r.gamepadActive then
		GameTooltip:AddLine(allowRightClick and L.TT_HINT_GAMEPAD or L.TT_HINT_GAMEPAD_NO_RCLICK, 0.95, 0.80, 0.42)
	else
		GameTooltip:AddLine(allowRightClick and L.TT_HINT_KBM or L.TT_HINT_KBM_NO_RCLICK, 0.95, 0.80, 0.42)
	end
	GameTooltip:Show()
end
