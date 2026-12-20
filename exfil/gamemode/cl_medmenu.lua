-- Treatment menu (H by default). Treats yourself, or the squadmate / unconscious body you're looking at.
-- Drag a supply onto a body part to use it there. Clicking a supply uses it on the selected part,
-- or where it's needed most when no part is selected.

local M = EXFIL.Med
local frame

local DRAG = "exfil_med"

-- Body diagram layout on a 340 x 440 grid, scaled to fit. Left arm/leg on the left, like the HUD.
local GRID_W, GRID_H = 340, 440
local LAYOUT = {
	head  = { 130, 0,   80,  64 },
	torso = { 100, 70,  140, 160 },
	l_arm = { 26,  70,  68,  180 },
	r_arm = { 246, 70,  68,  180 },
	l_leg = { 100, 236, 68,  204 },
	r_leg = { 172, 236, 68,  204 },
}

local C_PANEL = Color(28, 28, 32)
local C_PART = Color(44, 44, 50)
local C_OK = Color(80, 210, 110)
local C_BAD = Color(230, 60, 50)
local C_SELECT = Color(240, 240, 240)

local function FindPatient()
	local me = LocalPlayer()
	local tr = me:GetEyeTrace()
	local ent = tr.Entity
	if IsValid(ent) and tr.HitPos:DistToSqr(me:GetShootPos()) <= EXFIL.Config.TreatReach * EXFIL.Config.TreatReach then
		if ent:IsPlayer() and EXFIL.InRaid(ent) then return ent, ent end
		if ent:GetClass() == "prop_ragdoll" then
			local owner = ent:GetNW2Entity("exfil_owner")
			if IsValid(owner) then return owner, ent end
		end
	end
	return me, me
end

local function Badge(text, x, y, bg, fg)
	surface.SetFont("ExfilTiny")
	local w = surface.GetTextSize(text) + 8
	draw.RoundedBox(3, x, y, w, 16, bg)
	draw.SimpleText(text, "ExfilTiny", x + 4, y + 8, fg or color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	return w + 3
end

-- Where a supply helps most, for click-to-use. Returns a part, or nil if nowhere.
local function BestPart(view, id, count)
	if not view or not view.parts then return nil end
	local best, bestScore
	for _, part in ipairs(M.PARTS) do
		local pv = view.parts[part]
		local removing = id == "tourniquet" and pv.tq
		if M.Check(view, id, part) == "" and (count > 0 or removing) then
			local score = 0
			if id == "bandage" then
				score = (pv.bleed or 0) * 1000 + (pv.wounds or 0)
			elseif id == "tourniquet" then
				score = pv.bleeding and (pv.bleed or 0) * 1000 or -1
			elseif id == "splint" then
				score = 100
			elseif id == "surgical_kit" then
				score = (pv.dmg or 0) / (M.MAX[part] or 100)
			else
				score = part == "torso" and 1 or 0
			end
			if score >= 0 and (not bestScore or score > bestScore) then best, bestScore = part, score end
		end
	end
	return best
end

function EXFIL.CloseMedMenu()
	if IsValid(frame) then frame:Remove() end
end

function EXFIL.MedMenuOpen()
	return IsValid(frame)
end

function EXFIL.ToggleMedMenu()
	if IsValid(frame) then
		frame:Remove()
		return
	end
	local me = LocalPlayer()
	local myView = EXFIL.MyView()
	if not EXFIL.InRaid(me) or not myView or not myView.conscious then return end
	if EXFIL.CloseInventory then EXFIL.CloseInventory() end

	local patient, target = FindPatient()
	local selected        -- part picked by clicking it
	local hoverPart       -- part under a dragged supply
	local hoverOK, hoverWhy = false, ""

	local function View() return EXFIL.MedViews[patient:EntIndex()] end
	local function Count(id) return ((EXFIL.Inv and EXFIL.Inv.meds) or {})[id] or 0 end

	-- "" if `id` can go on `part` right now, otherwise why not.
	local function Why(id, part)
		local v = View()
		local why = M.Check(v, id, part)
		if why ~= "" then return why end
		local removing = id == "tourniquet" and v.parts[part].tq
		if not removing and Count(id) <= 0 then return "You have no " .. EXFIL.ItemName(id) end
		local a = EXFIL.Action
		if a and CurTime() < a.finish then return "Finish the current treatment first" end
		return ""
	end

	frame = vgui.Create("DFrame")
	frame:SetSize(math.min(ScrW() - 40, 900), math.min(ScrH() - 40, 640))
	frame:Center()
	frame:SetTitle("Treatment")
	frame:SetDeleteOnClose(true)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)  -- keep moving with WASD while it's open

	local info = vgui.Create("DLabel", frame)
	local function Tell(text, bad)
		info:SetText(text)
		info:SetTextColor(bad and Color(255, 150, 130) or color_white)
	end

	local function Apply(id, part)
		local why = Why(id, part)
		if why ~= "" then
			Tell(why, true)
			surface.PlaySound("buttons/button10.wav")
			return
		end
		net.Start("exfil_treat")
		net.WriteEntity(target)
		net.WriteString(id)
		net.WriteString(part)
		net.SendToServer()
		surface.PlaySound("items/medshot4.wav")
		local removing = id == "tourniquet" and View().parts[part].tq
		Tell((removing and "Removing the tourniquet from the " or ("Applying " .. EXFIL.ItemName(id) .. " to the "))
			.. string.lower(M.NAMES[part]) .. "...")
	end

	-- ---------- header ----------
	local head = vgui.Create("DPanel", frame)
	head:Dock(TOP)
	head:SetTall(56)
	head:DockMargin(4, 0, 4, 4)
	head.Paint = function(_, w, h)
		draw.RoundedBox(4, 0, 0, w, h, C_PANEL)
		local v = View()
		draw.SimpleText(patient == me and "Treating: yourself" or ("Treating: " .. patient:Nick()), "ExfilMid", 12, 6, color_white)
		if not v then return end
		local state = v.dead and "DEAD" or (v.conscious and "Conscious" or "UNCONSCIOUS")
		local stateCol = v.dead and C_BAD or (v.conscious and Color(200, 200, 200) or C_BAD)
		draw.SimpleText(state .. "     Pain: " .. M.PainWord(v.pain) .. (v.morphine and "  (morphine)" or ""),
			"ExfilSmall", 12, 32, stateCol)
		-- blood bar
		local bx, bw = w - 330, 240
		local pct = math.Clamp((v.blood - M.BLOOD_DEAD) / (M.BLOOD_MAX - M.BLOOD_DEAD), 0, 1)
		draw.SimpleText("BLOOD" .. (v.transfusing and "  (transfusing)" or ""), "ExfilTiny", bx, 10, Color(220, 220, 220))
		surface.SetDrawColor(60, 0, 0, 255)
		surface.DrawRect(bx, 28, bw, 16)
		surface.SetDrawColor(200, 25, 25, 255)
		surface.DrawRect(bx, 28, bw * pct, 16)
		draw.SimpleText(string.format("%.1f L", v.blood), "ExfilSmall", bx + bw + 10, 26, color_white)
	end

	-- ---------- bottom: action bar, hint, close ----------
	local close = vgui.Create("DButton", frame)
	close:Dock(BOTTOM)
	close:SetTall(30)
	close:DockMargin(4, 0, 4, 4)
	close:SetText("Close  (" .. EXFIL.KeyName("treat") .. " or Esc)")
	close.DoClick = function() frame:Remove() end

	info:Dock(BOTTOM)
	info:SetTall(26)
	info:SetFont("ExfilSmall")
	info:DockMargin(10, 2, 10, 2)
	Tell("Drag a supply onto a body part.  Click a supply to use it on the selected part, or where it's needed most.")

	local action = vgui.Create("DPanel", frame)
	action:Dock(BOTTOM)
	action:SetTall(22)
	action:DockMargin(4, 2, 4, 2)
	action.Paint = function(_, w, h)
		local a = EXFIL.Action
		if not a or CurTime() >= a.finish then return end
		local remain = math.max(0, a.finish - CurTime())
		local frac = 1 - remain / math.max(a.dur, 0.01)
		draw.RoundedBox(4, 0, 0, w, h, C_PANEL)
		draw.RoundedBox(4, 0, 0, w * frac, h, Color(60, 130, 80))
		draw.SimpleText(string.format("%s on %s (%s)   %.1fs", EXFIL.ItemName(a.item), a.who,
			string.lower(M.NAMES[a.part] or ""), remain), "ExfilTiny", w / 2, h / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	-- ---------- right: supplies ----------
	local right = vgui.Create("DPanel", frame)
	right:Dock(RIGHT)
	right:SetWide(300)
	right:DockMargin(4, 0, 4, 0)
	right.Paint = function(_, w, h) draw.RoundedBox(4, 0, 0, w, h, C_PANEL) end

	local supTitle = vgui.Create("DLabel", right)
	supTitle:Dock(TOP)
	supTitle:DockMargin(10, 6, 10, 2)
	supTitle:SetFont("ExfilMid")
	supTitle:SetTextColor(color_white)
	supTitle:SetText("Supplies")
	supTitle:SizeToContentsY()

	local list = vgui.Create("DScrollPanel", right)
	list:Dock(FILL)
	list:DockMargin(6, 2, 6, 6)

	local tiles = {}
	for _, id in ipairs(EXFIL.MedOrder) do
		local it = EXFIL.Items[id]
		local tile = vgui.Create("DButton", list)
		tile:Dock(TOP)
		tile:SetTall(52)
		tile:DockMargin(0, 0, 0, 4)
		tile:SetText("")
		tile:SetCursor("sizeall")
		tile:Droppable(DRAG)
		tile.MedID = id
		tile.Paint = function(self, w, h)
			local n = Count(id)
			local canRemove = id == "tourniquet" and View() and (function()
				for _, p in ipairs(M.PARTS) do if View().parts[p].tq then return true end end
			end)()
			local usable = n > 0 or canRemove
			local dragging = self:IsDragging()
			draw.RoundedBox(4, 0, 0, w, h, (self:IsHovered() and usable) and Color(60, 70, 90) or C_PART)
			draw.RoundedBox(0, 0, 0, 5, h, usable and Color(80, 170, 90) or Color(70, 70, 75))
			local col = usable and color_white or Color(120, 120, 120)
			draw.SimpleText(it.name, "ExfilSmall", 14, 8, col)
			draw.SimpleText(it.time .. "s to apply", "ExfilTiny", 14, 31, Color(170, 170, 170))
			draw.SimpleText("x" .. n, "ExfilMid", w - 12, h / 2, col, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			if dragging then
				surface.SetDrawColor(255, 255, 255, 120)
				surface.DrawOutlinedRect(0, 0, w, h, 2)
			end
		end
		tile.OnCursorEntered = function()
			Tell(it.desc or "")
		end
		tile.DoClick = function()
			local v = View()
			local part = selected
			if not part then
				part = BestPart(v, id, Count(id))
				if not part then
					local why = Count(id) <= 0 and ("You have no " .. it.name) or ("Nowhere needs a " .. string.lower(it.name) .. " right now")
					Tell(why, true)
					surface.PlaySound("buttons/button10.wav")
					return
				end
			end
			Apply(id, part)
		end
		tiles[id] = tile
	end

	-- ---------- left: body ----------
	local body = vgui.Create("DPanel", frame)
	body:Dock(FILL)
	body:DockMargin(4, 0, 0, 0)

	local detail = vgui.Create("DLabel", body)
	detail:SetFont("ExfilSmall")
	detail:SetTextColor(Color(220, 220, 220))
	detail:SetContentAlignment(5)

	body.Paint = function(_, w, h)
		draw.RoundedBox(4, 0, 0, w, h, C_PANEL)
		draw.SimpleText("Click a part to select it.  Drag supplies onto it.", "ExfilTiny", w / 2, 10, Color(150, 150, 150), TEXT_ALIGN_CENTER)
	end

	local partPanels = {}
	for _, part in ipairs(M.PARTS) do
		local pp = vgui.Create("DButton", body)
		pp:SetText("")
		pp.Part = part
		pp.DoClick = function()
			selected = (selected ~= part) and part or nil
			if selected then Tell(M.NAMES[part] .. " selected.  Click a supply to use it here, or click again to unselect.") end
		end
		pp:Receiver(DRAG, function(self, panels, dropped)
			local tile = panels[1]
			if not IsValid(tile) or not tile.MedID then return end
			local why = Why(tile.MedID, part)
			if dropped then
				hoverPart = nil
				Apply(tile.MedID, part)
				return
			end
			hoverPart, hoverOK, hoverWhy = part, why == "", why
			self.HoverTime = CurTime()
			if why == "" then
				local removing = tile.MedID == "tourniquet" and View().parts[part].tq
				Tell((removing and "Remove tourniquet from the " or ("Use " .. EXFIL.ItemName(tile.MedID) .. " on the "))
					.. string.lower(M.NAMES[part]))
			else
				Tell(why, true)
			end
		end)
		pp.Paint = function(self, w, h)
			local v = View()
			local pv = v and v.parts and v.parts[part]
			local dmg = pv and pv.dmg or 0
			local _, sevCol = M.Severity(part, dmg)
			local cond = math.Clamp(1 - dmg / (M.MAX[part] or 100), 0, 1)

			draw.RoundedBox(6, 0, 0, w, h, C_PART)
			-- condition fill from the bottom, in the severity colour
			local fh = math.floor(h * cond)
			draw.RoundedBox(6, 0, h - fh, w, fh, Color(sevCol.r, sevCol.g, sevCol.b, 150))

			if pv and pv.bleeding then
				local a = 120 + math.abs(math.sin(CurTime() * 5)) * 135
				surface.SetDrawColor(255, 30, 30, a)
				surface.DrawOutlinedRect(0, 0, w, h, 3)
			end
			if pv and pv.tq then
				surface.SetDrawColor(240, 200, 40, 255)
				surface.DrawRect(0, 6, w, 5)
			end

			local isHover = hoverPart == part and CurTime() - (self.HoverTime or 0) < 0.1
			if isHover then
				if hoverOK then
					draw.RoundedBox(6, 0, 0, w, h, Color(C_OK.r, C_OK.g, C_OK.b, 90))
					surface.SetDrawColor(C_OK)
				else
					draw.RoundedBox(6, 0, 0, w, h, Color(20, 0, 0, 190))
					surface.SetDrawColor(255, 90, 70, 255)
				end
				surface.DrawOutlinedRect(0, 0, w, h, 4)
			elseif selected == part then
				surface.SetDrawColor(C_SELECT)
				surface.DrawOutlinedRect(0, 0, w, h, 3)
			elseif self:IsHovered() then
				surface.SetDrawColor(255, 255, 255, 60)
				surface.DrawOutlinedRect(0, 0, w, h, 2)
			end

			draw.SimpleTextOutlined(M.NAMES[part], "ExfilTiny", w / 2, 16, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, color_black)
			draw.SimpleTextOutlined(math.Round(cond * 100) .. "%", "ExfilSmall", w / 2, 34, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, color_black)

			-- status badges, stacked from the bottom
			if pv then
				local y = h - 20
				local function Stack(text, bg)
					surface.SetFont("ExfilTiny")
					local bw = surface.GetTextSize(text) + 8
					Badge(text, math.floor((w - bw) / 2), y, bg)
					y = y - 19
				end
				local n = pv.wounds or 0
				if n > 0 then
					local word = pv.bleeding and "BLEED" or "WOUND"
					Stack(n > 1 and (word .. " x" .. n) or word, pv.bleeding and Color(200, 30, 30) or Color(120, 40, 40))
				end
				if pv.fracture then Stack(pv.splint and "SPLINT" or "BROKEN", pv.splint and Color(60, 110, 170) or Color(210, 120, 30)) end
				if pv.tq then Stack("TQ", Color(180, 150, 20)) end
			end
		end
		partPanels[part] = pp
	end

	body.PerformLayout = function(self, w, h)
		local top, bottom = 26, 30
		local s = math.min((w - 20) / GRID_W, (h - top - bottom) / GRID_H)
		local ox = math.floor((w - GRID_W * s) / 2)
		local oy = top
		for part, pp in pairs(partPanels) do
			local r = LAYOUT[part]
			pp:SetPos(ox + r[1] * s, oy + r[2] * s)
			pp:SetSize(r[3] * s, r[4] * s)
		end
		detail:SetPos(8, h - bottom)
		detail:SetSize(w - 16, bottom - 4)
	end

	-- ---------- live refresh ----------
	local baseThink = frame.Think
	frame.Think = function(self)
		baseThink(self)
		if not IsValid(patient) then self:Remove() return end
		if patient ~= me and IsValid(target) and target:GetPos():Distance(me:GetPos()) > EXFIL.Config.TreatReach + 60 then
			self:Remove()
			return
		end
		local mv = EXFIL.MyView()
		if not EXFIL.InRaid(me) or (mv and not mv.conscious) then self:Remove() return end
		local v = View()
		local show = hoverPart or selected
		for part, pp in pairs(partPanels) do
			if pp:IsHovered() then show = part end
		end
		if v and show then
			detail:SetText(M.NAMES[show] .. ":  " .. M.PartLine(v.parts[show], show))
		else
			detail:SetText("")
		end
		if hoverPart and not dragndrop.IsDragging() then hoverPart = nil end
	end
end
