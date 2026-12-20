-- Treatment menu (H by default). Treats yourself, or the squadmate / unconscious body you're looking at.

local M = EXFIL.Med
local frame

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

	local patient, target = FindPatient()
	local selected = "torso"

	frame = vgui.Create("DFrame")
	frame:SetSize(760, 470)
	frame:Center()
	frame:SetTitle("Treatment")
	frame:SetDeleteOnClose(true)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)  -- keep moving with WASD while it's open

	local title = vgui.Create("DLabel", frame)
	title:Dock(TOP)
	title:SetTall(34)
	title:SetFont("ExfilMid")
	title:DockMargin(8, 0, 8, 4)

	local summary = vgui.Create("DLabel", frame)
	summary:Dock(TOP)
	summary:SetTall(24)
	summary:SetFont("ExfilSmall")
	summary:DockMargin(8, 0, 8, 6)

	local info = vgui.Create("DLabel", frame)
	info:Dock(BOTTOM)
	info:SetTall(40)
	info:SetWrap(true)
	info:SetFont("ExfilSmall")
	info:DockMargin(8, 4, 8, 4)
	info:SetText("Pick a body part on the left, then a supply on the right.  " .. EXFIL.KeyName("treat") .. " or Esc closes.")

	local close = vgui.Create("DButton", frame)
	close:Dock(BOTTOM)
	close:SetTall(30)
	close:DockMargin(8, 0, 8, 4)
	close:SetText("Close  (" .. EXFIL.KeyName("treat") .. " or Esc)")
	close.DoClick = function() frame:Remove() end

	local left = vgui.Create("DPanel", frame)
	left:Dock(LEFT)
	left:SetWide(440)
	left.Paint = nil

	local right = vgui.Create("DScrollPanel", frame)
	right:Dock(FILL)

	local partButtons = {}
	for _, part in ipairs(M.PARTS) do
		local b = vgui.Create("DButton", left)
		b:Dock(TOP)
		b:SetTall(46)
		b:DockMargin(4, 2, 4, 2)
		b:SetContentAlignment(4)
		b:SetTextInset(10, 0)
		b.DoClick = function() selected = part end
		b.Paint = function(self, w, h)
			local v = EXFIL.MedViews[patient:EntIndex()]
			local pv = v and v.parts and v.parts[part]
			local _, col = M.Severity(part, pv and pv.dmg or 0)
			draw.RoundedBox(4, 0, 0, w, h, selected == part and Color(70, 90, 120) or Color(40, 40, 45))
			draw.RoundedBox(0, 0, 0, 6, h, col)
			if pv and pv.bleeding then
				surface.SetDrawColor(255, 40, 40, 120 + math.abs(math.sin(CurTime() * 5)) * 135)
				surface.DrawOutlinedRect(0, 0, w, h, 2)
			end
		end
		partButtons[part] = b
	end

	local itemButtons = {}
	for _, id in ipairs(EXFIL.MedOrder) do
		local b = vgui.Create("DButton", right)
		b:Dock(TOP)
		b:SetTall(40)
		b:DockMargin(4, 2, 4, 2)
		b.DoClick = function()
			local v = EXFIL.MedViews[patient:EntIndex()]
			local why = M.Check(v, id, selected)
			local removing = id == "tourniquet" and v and v.parts[selected] and v.parts[selected].tq
			if why == "" and not removing and ((EXFIL.Inv.meds or {})[id] or 0) <= 0 then
				why = "You have no " .. EXFIL.ItemName(id)
			end
			if why ~= "" then
				info:SetText(why)
				surface.PlaySound("buttons/button10.wav")
				return
			end
			net.Start("exfil_treat")
			net.WriteEntity(target)
			net.WriteString(id)
			net.WriteString(selected)
			net.SendToServer()
			frame:Remove()
		end
		b.OnCursorEntered = function() info:SetText(EXFIL.Items[id].desc or "") end
		itemButtons[id] = b
	end

	-- Live refresh of all labels.
	frame.Think = function()
		if not IsValid(patient) then frame:Remove() return end
		if patient ~= me and IsValid(target) and target:GetPos():Distance(me:GetPos()) > EXFIL.Config.TreatReach + 60 then
			frame:Remove()
			return
		end
		local v = EXFIL.MedViews[patient:EntIndex()]
		title:SetText(patient == me and "Treating: yourself" or ("Treating: " .. patient:Nick()))
		if v then
			local state = v.dead and "DEAD" or (v.conscious and "conscious" or "UNCONSCIOUS")
			summary:SetText(string.format("Blood %.1f L     Pain: %s     %s%s", v.blood, M.PainWord(v.pain), state,
				v.morphine and "     on morphine" or ""))
			for part, b in pairs(partButtons) do
				b:SetText(M.NAMES[part] .. "      " .. M.PartLine(v.parts[part], part))
			end
		end
		local meds = (EXFIL.Inv and EXFIL.Inv.meds) or {}
		for id, b in pairs(itemButtons) do
			local label = string.format("%s  (%d)", EXFIL.ItemName(id), meds[id] or 0)
			if id == "tourniquet" and v and v.parts[selected] and v.parts[selected].tq then label = "Remove tourniquet" end
			b:SetText(label)
		end
	end
end
