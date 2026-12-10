local _, ns = ...

local MinimapUI = {}
ns.MinimapUI = MinimapUI

local ICON_PATH = "Interface\\AddOns\\Fishhook\\Media\\FishhookIcon.tga"
local minimapBtn
local ldbObj

local function UpdateButtonPosition(btn)
	local angle = math.rad((ns.State.db and ns.State.db.minimapAngle) or 220)
	local rx = ((Minimap and Minimap:GetWidth()) or 198) / 2 + 6
	local ry = ((Minimap and Minimap:GetHeight()) or 198) / 2 + 6
	local x = math.cos(angle) * rx
	local y = math.sin(angle) * ry
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		x = math.max(-rx, math.min(rx, x * 1.4142))
		y = math.max(-ry, math.min(ry, y * 1.4142))
	end
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function PopulateTooltip(tt)
	local L = ns.L
	local r = ns.State.runtime
	tt:SetText(L.ADDON_NAME, 1.0, 0.84, 0.40)
	if r.hasFishing then
		local bonus = r.modifier + r.tempPoints
		if bonus > 0 then
			tt:AddDoubleLine(L.FISHING_FALLBACK_NAME, string.format("%d +%d / %d", r.baseRank, bonus, r.maxRank), 0.75, 0.80, 0.86, 1, 1, 1)
		else
			tt:AddDoubleLine(L.FISHING_FALLBACK_NAME, string.format("%d / %d", r.baseRank, r.maxRank), 0.75, 0.80, 0.86, 1, 1, 1)
		end
	end
	tt:AddLine(r.hasPole and L.MINIMAP_STATUS_FISHING or L.MINIMAP_STATUS_COMBAT, r.hasPole and 0.40 or 0.92, r.hasPole and 0.92 or 0.80, r.hasPole and 0.60 or 0.42)
	tt:AddLine(" ")
	tt:AddLine(L.MINIMAP_HINT_LEFT, 0.95, 0.80, 0.42)
	tt:AddLine(L.MINIMAP_HINT_RIGHT, 0.95, 0.80, 0.42)
	tt:AddLine(L.MINIMAP_HINT_DRAG, 0.65, 0.70, 0.76)
end

function MinimapUI:InitLDB()
	if ldbObj or not LibStub then
		return
	end
	local ldb = LibStub("LibDataBroker-1.1", true)
	if not ldb or not ldb.NewDataObject then
		return
	end
	ldbObj = ldb:NewDataObject("Fishhook", {
		type = "data source",
		text = ns.L.ADDON_NAME,
		label = ns.L.ADDON_NAME,
		icon = ICON_PATH,
		OnClick = function(_, button)
			if button == "RightButton" then
				ns.Options:Open()
			else
				ns.Equipment:ToggleFishingGear()
			end
		end,
		OnTooltipShow = function(tt)
			if tt then
				PopulateTooltip(tt)
			end
		end,
	})
end

function MinimapUI:Create()
	self:InitLDB()

	if minimapBtn or not Minimap then
		return
	end

	-- SecureActionButtonTemplate allows /equipslot combat weapon swaps directly on LeftButton click.
	local btn = CreateFrame("Button", "FishhookMinimapButton", Minimap, "SecureActionButtonTemplate")
	btn:SetSize(31, 31)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("AnyUp")
	btn:SetAttribute("useOnKeyDown", false)
	btn:RegisterForDrag("LeftButton")
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

	btn.overlay = btn:CreateTexture(nil, "OVERLAY")
	btn.overlay:SetSize(50, 50)
	btn.overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	btn.overlay:SetPoint("TOPLEFT", 0, 0)

	btn.bg = btn:CreateTexture(nil, "BACKGROUND")
	btn.bg:SetSize(24, 24)
	btn.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	btn.bg:SetPoint("CENTER", 0, 0)

	btn.icon = btn:CreateTexture(nil, "ARTWORK")
	btn.icon:SetSize(22, 22)
	btn.icon:SetTexture(ICON_PATH)
	btn.icon:SetTexCoord(0.13, 0.87, 0.13, 0.87)
	btn.icon:SetPoint("CENTER", 0, 0)

	if btn.CreateMaskTexture and btn.icon.AddMaskTexture then
		btn.iconMask = btn:CreateMaskTexture()
		btn.iconMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		btn.iconMask:SetAllPoints(btn.icon)
		btn.icon:AddMaskTexture(btn.iconMask)
	end

	btn:SetScript("PostClick", function(self, button)
		if button == "RightButton" then
			ns.Options:Open()
		else
			ns.Equipment:OnSecureTogglePostClick(self)
		end
	end)

	btn:SetScript("OnDragStart", function(self)
		if InCombatLockdown() then
			return
		end
		self.isDragging = true
		self:LockHighlight()
		self:SetScript("OnUpdate", function()
			if InCombatLockdown() then
				self.isDragging = false
				self:UnlockHighlight()
				self:SetScript("OnUpdate", nil)
				return
			end
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			cx, cy = cx / scale, cy / scale
			local deg = math.deg(math.atan2(cy - my, cx - mx))
			ns.State.db.minimapAngle = deg
			UpdateButtonPosition(self)
		end)
	end)

	btn:SetScript("OnDragStop", function(self)
		self.isDragging = false
		self:UnlockHighlight()
		self:SetScript("OnUpdate", nil)
	end)

	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		PopulateTooltip(GameTooltip)
		GameTooltip:Show()
	end)

	btn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	minimapBtn = btn
	ns.Equipment:RegisterSecureButton(btn)
	UpdateButtonPosition(btn)
	self:Update()
end

function MinimapUI:Update()
	local db = ns.State.db
	local r = ns.State.runtime

	if minimapBtn and db then
		if not InCombatLockdown() then
			if not minimapBtn.isDragging then
				UpdateButtonPosition(minimapBtn)
			end
			minimapBtn:SetShown(db.showMinimapButton ~= false)
		end
		if r.hasPole then
			minimapBtn.icon:SetVertexColor(1.0, 1.0, 1.0)
		else
			minimapBtn.icon:SetVertexColor(0.82, 0.86, 0.92)
		end
	end

	if ldbObj then
		if r.hasFishing then
			local bonus = r.modifier + r.tempPoints
			ldbObj.text = bonus > 0
				and string.format("%d+%d/%d", r.baseRank, bonus, r.maxRank)
				or string.format("%d/%d", r.baseRank, r.maxRank)
		else
			ldbObj.text = ns.L.ADDON_NAME
		end
	end
end
