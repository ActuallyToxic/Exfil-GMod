-- In-raid HUD: body status, blood, extracts, timer, prompts, screen effects.

local M = EXFIL.Med

surface.CreateFont("ExfilBig", { font = "Roboto", size = 42, weight = 800 })
surface.CreateFont("ExfilMid", { font = "Roboto", size = 24, weight = 700 })
surface.CreateFont("ExfilSmall", { font = "Roboto", size = 18, weight = 500 })
surface.CreateFont("ExfilTiny", { font = "Roboto", size = 14, weight = 700 })

local hide = { CHudHealth = true, CHudBattery = true, CHudDamageIndicator = true }
function GM:HUDShouldDraw(name)
	if hide[name] then return false end
	return self.BaseClass.HUDShouldDraw(self, name)
end

local function Text(str, font, x, y, col, ax, ay)
	draw.SimpleTextOutlined(str, font, x, y, col or color_white, ax or TEXT_ALIGN_LEFT, ay or TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 200))
end

-- Body diagram, bottom left. Each part coloured by damage; red outline pulses when bleeding.
local layout = {
	head = { 30, 0, 24, 24 }, torso = { 22, 28, 40, 60 },
	l_arm = { 4, 28, 16, 58 }, r_arm = { 64, 28, 16, 58 },
	l_leg = { 22, 92, 19, 72 }, r_leg = { 43, 92, 19, 72 },
}

local function DrawBody(view, x, y)
	local pulse = math.abs(math.sin(CurTime() * 5))
	for part, r in pairs(layout) do
		local pv = view.parts[part]
		local _, col = M.Severity(part, pv.dmg)
		local px, py, pw, ph = x + r[1], y + r[2], r[3], r[4]
		surface.SetDrawColor(col.r, col.g, col.b, 200)
		surface.DrawRect(px, py, pw, ph)
		if pv.bleeding then
			surface.SetDrawColor(255, 0, 0, 120 + pulse * 135)
			surface.DrawOutlinedRect(px - 2, py - 2, pw + 4, ph + 4, 2)
		end
		local tag = ""
		if pv.fracture then tag = pv.splint and "S" or "F" end
		if pv.tq then tag = tag .. "T" end
		if tag ~= "" then
			draw.SimpleText(tag, "ExfilTiny", px + pw / 2, py + ph / 2, color_black, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
end

local function DrawMedical(view)
	local x, y = 24, ScrH() - 210
	draw.RoundedBox(6, x - 10, y - 10, 320, 190, Color(0, 0, 0, 140))
	DrawBody(view, x, y)

	local tx = x + 100
	local pct = math.Clamp((view.blood - M.BLOOD_DEAD) / (M.BLOOD_MAX - M.BLOOD_DEAD), 0, 1)
	Text("BLOOD", "ExfilTiny", tx, y, Color(220, 220, 220))
	surface.SetDrawColor(60, 0, 0, 220)
	surface.DrawRect(tx, y + 18, 180, 14)
	surface.SetDrawColor(200, 20, 20, 255)
	surface.DrawRect(tx, y + 18, 180 * pct, 14)
	Text(string.format("%.1f L", view.blood), "ExfilTiny", tx + 184, y + 16)

	Text("Pain: " .. M.PainWord(view.pain), "ExfilSmall", tx, y + 40)
	local flags = {}
	local bleeding = false
	for _, pv in pairs(view.parts) do
		if pv.bleeding then bleeding = true end
	end
	if bleeding then flags[#flags + 1] = { "BLEEDING", Color(255, 60, 60) } end
	if view.morphine then flags[#flags + 1] = { "MORPHINE", Color(220, 120, 255) } end
	if view.transfusing then flags[#flags + 1] = { "TRANSFUSING", Color(255, 120, 120) } end
	for i, f in ipairs(flags) do
		Text(f[1], "ExfilSmall", tx, y + 40 + i * 22, f[2])
	end
	Text("[H] Treat", "ExfilTiny", tx, y + 150, Color(200, 200, 200))
end

local function DrawExtracts()
	local ply = LocalPlayer()
	local y = 20
	Text("EXTRACTS", "ExfilSmall", 24, y, Color(120, 255, 150))
	local eyeYaw = ply:EyeAngles().y
	for _, zone in ipairs(ents.FindByClass("exfil_extract")) do
		y = y + 22
		local delta = zone:GetPos() - ply:GetPos()
		local dist = EXFIL.Meters(delta:Length2D())
		local diff = math.AngleDifference(delta:Angle().y, eyeYaw)
		local dir
		if math.abs(diff) < 20 then dir = "ahead"
		elseif math.abs(diff) > 150 then dir = "behind"
		elseif diff > 0 then dir = math.floor(diff) .. "° left"
		else dir = math.floor(-diff) .. "° right" end
		Text(string.format("%s   %dm   %s", zone:GetZoneName(), dist, dir), "ExfilSmall", 24, y)
	end
end

local function DrawNotes()
	local y = 20
	for _, n in ipairs(EXFIL.Notes) do
		if n.until_ > CurTime() then
			local a = math.Clamp((n.until_ - CurTime()) * 255, 0, 255)
			Text(n.text, "ExfilSmall", ScrW() - 24, y, Color(255, 255, 255, a), TEXT_ALIGN_RIGHT)
			y = y + 22
		end
	end
end

local function DrawCenterBar(label, frac, y)
	local w = 360
	local x = ScrW() / 2 - w / 2
	draw.RoundedBox(4, x - 4, y - 4, w + 8, 34, Color(0, 0, 0, 170))
	surface.SetDrawColor(60, 200, 120, 255)
	surface.DrawRect(x, y + 18, w * math.Clamp(frac, 0, 1), 8)
	Text(label, "ExfilSmall", ScrW() / 2, y - 2, color_white, TEXT_ALIGN_CENTER)
end

local function LookPrompt()
	local ply = LocalPlayer()
	local tr = ply:GetEyeTrace()
	local ent = tr.Entity
	if not IsValid(ent) or tr.HitPos:DistToSqr(ply:GetShootPos()) > 140 * 140 then return end
	if ent:GetClass() == "exfil_loot" then
		return "[" .. string.upper(input.LookupBinding("+use") or "E") .. "] Take " .. ent:GetItem().name
	end
	local patient = ent
	if ent:GetClass() == "prop_ragdoll" then patient = ent:GetNW2Entity("exfil_owner") end
	if IsValid(patient) and patient:IsPlayer() and patient ~= ply then
		local v = EXFIL.MedViews[patient:EntIndex()]
		local state = (v and not v.conscious) and "  (UNCONSCIOUS)" or ""
		return "[" .. EXFIL.KeyName("treat") .. "] Treat " .. patient:Nick() .. state
	end
end

-- Names and status over squadmates.
local function DrawSquadNames()
	local me = LocalPlayer()
	for _, p in player.Iterator() do
		if p ~= me and EXFIL.InRaid(p) then
			local v = EXFIL.MedViews[p:EntIndex()]
			local body = p
			if v and not v.conscious then
				for _, rag in ipairs(ents.FindByClass("prop_ragdoll")) do
					if rag:GetNW2Entity("exfil_owner") == p then body = rag end
				end
			end
			local pos = body:GetPos() + Vector(0, 0, body == p and 80 or 20)
			if pos:DistToSqr(me:GetPos()) < 3000 * 3000 then
				local sp = pos:ToScreen()
				if sp.visible then
					local status, col = "", Color(120, 200, 255)
					if v and not v.conscious then
						status, col = "  DOWN", Color(255, 80, 80)
					elseif v then
						for _, pv in pairs(v.parts) do
							if pv.bleeding then status, col = "  bleeding", Color(255, 160, 120) end
						end
					end
					Text(p:Nick() .. status, "ExfilTiny", sp.x, sp.y, col, TEXT_ALIGN_CENTER)
				end
			end
		end
	end
end

function GM:HUDPaint()
	self.BaseClass.HUDPaint(self)
	local ply = LocalPlayer()
	local state = EXFIL.GetState()
	DrawNotes()

	if state == EXFIL.STATE_LOBBY then
		Text("HIDEOUT", "ExfilBig", ScrW() / 2, 30, Color(255, 210, 120), TEXT_ALIGN_CENTER)
		Text("Press " .. EXFIL.KeyName("hideout") .. " for your stash, the trader, your loadout and controls", "ExfilSmall", ScrW() / 2, 76, color_white, TEXT_ALIGN_CENTER)
		return
	end

	-- Raid timer.
	local left = math.ceil(EXFIL.RaidTimeLeft())
	local col = left < 60 and Color(255, 90, 90) or color_white
	Text(string.format("%02d:%02d", math.floor(left / 60), left % 60), "ExfilMid", ScrW() / 2, 14, col, TEXT_ALIGN_CENTER)

	if EXFIL.InRaid(ply) then
		local view = EXFIL.MyView()
		if view and not view.conscious then
			-- Blacked out.
			surface.SetDrawColor(0, 0, 0, 250)
			surface.DrawRect(0, 0, ScrW(), ScrH())
			Text("UNCONSCIOUS", "ExfilBig", ScrW() / 2, ScrH() / 2 - 80, Color(255, 80, 80), TEXT_ALIGN_CENTER)
			Text(string.format("Blood %.1f L", view.blood), "ExfilMid", ScrW() / 2, ScrH() / 2 - 20, color_white, TEXT_ALIGN_CENTER)
			Text("A squadmate can bandage you and wake you with epinephrine.", "ExfilSmall", ScrW() / 2, ScrH() / 2 + 20, color_white, TEXT_ALIGN_CENTER)
			Text("You may come round on your own if you stop bleeding.  Press " .. EXFIL.KeyName("giveup") .. " twice to give up.", "ExfilSmall", ScrW() / 2, ScrH() / 2 + 46, Color(200, 200, 200), TEXT_ALIGN_CENTER)
			DrawMedical(view)
			return
		end

		DrawExtracts()
		DrawSquadNames()
		if view then DrawMedical(view) end

		local inv = EXFIL.Inv or {}
		Text(string.format("Backpack %d / %d", EXFIL.PackUsed(inv.backpack), EXFIL.Config.BackpackSlots), "ExfilSmall",
			ScrW() - 24, ScrH() - 150, color_white, TEXT_ALIGN_RIGHT)

		local extractEnd = ply:GetNW2Float("exfil_extract_end", 0)
		if extractEnd > 0 then
			local remain = math.max(0, extractEnd - CurTime())
			DrawCenterBar(string.format("Extracting at %s... %.1fs", ply:GetNW2String("exfil_extract_name", ""), remain),
				1 - remain / EXFIL.Config.ExtractTime, ScrH() * 0.7)
		end

		local a = EXFIL.Action
		if a then
			local remain = math.max(0, a.finish - CurTime())
			DrawCenterBar(string.format("%s on %s (%s)...  %.1fs", EXFIL.ItemName(a.item), a.who,
				string.lower(M.NAMES[a.part] or ""), remain), 1 - remain / a.dur, ScrH() * 0.62)
			if remain <= 0 then EXFIL.Action = nil end
		end

		local prompt = LookPrompt()
		if prompt then Text(prompt, "ExfilSmall", ScrW() / 2, ScrH() / 2 + 40, color_white, TEXT_ALIGN_CENTER) end
		return
	end

	-- Out of the raid: show the result and wait for the squad.
	local res = EXFIL.Result
	if res then
		local colors = { EXTRACTED = Color(120, 255, 150), KIA = Color(255, 80, 80), MIA = Color(255, 180, 80) }
		local titles = { EXTRACTED = "EXTRACTED", KIA = "KILLED IN ACTION", MIA = "MISSING IN ACTION" }
		Text(titles[res.result] or res.result, "ExfilBig", ScrW() / 2, ScrH() * 0.22, colors[res.result] or color_white, TEXT_ALIGN_CENTER)
		local y = ScrH() * 0.22 + 56
		for i, line in ipairs(res.lines) do
			if i > 14 then break end
			Text(line, "ExfilSmall", ScrW() / 2, y, color_white, TEXT_ALIGN_CENTER)
			y = y + 22
		end
	end
	local waiting = 0
	for _, p in player.Iterator() do
		if EXFIL.InRaid(p) then waiting = waiting + 1 end
	end
	if state == EXFIL.STATE_RAID then
		Text("Spectating. Waiting for " .. waiting .. " squadmate" .. (waiting == 1 and "" or "s") .. " to finish the raid.",
			"ExfilSmall", ScrW() / 2, ScrH() - 60, Color(220, 220, 220), TEXT_ALIGN_CENTER)
	else
		Text("Raid over. Returning to the hideout...", "ExfilSmall", ScrW() / 2, ScrH() - 60, Color(220, 220, 220), TEXT_ALIGN_CENTER)
	end
end

-- Blood loss drains colour and darkens the screen; heavy pain blurs it.
function GM:RenderScreenspaceEffects()
	if not EXFIL.InRaid(LocalPlayer()) then return end
	local v = EXFIL.MyView()
	if not v or not v.conscious then return end
	local loss = math.Clamp((M.BLOOD_IMPAIRED - v.blood) / (M.BLOOD_IMPAIRED - M.BLOOD_UNCONSCIOUS), 0, 1)
	if loss > 0 then
		DrawColorModify({
			["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0,
			["$pp_colour_brightness"] = -0.15 * loss,
			["$pp_colour_contrast"] = 1 - 0.3 * loss,
			["$pp_colour_colour"] = 1 - 0.85 * loss,
			["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0,
		})
	end
	if v.pain > 0.6 then
		DrawMotionBlur(0.2, math.Clamp((v.pain - 0.6) * 0.8, 0, 0.6), 0.02)
	end
end

-- Loot glows when you're near it.
hook.Add("PreDrawHalos", "exfil_loot_halo", function()
	if not EXFIL.InRaid(LocalPlayer()) then return end
	local near = {}
	local pos = LocalPlayer():GetPos()
	for _, e in ipairs(ents.FindByClass("exfil_loot")) do
		if e:GetPos():DistToSqr(pos) < 500 * 500 then near[#near + 1] = e end
	end
	if #near > 0 then halo.Add(near, Color(255, 220, 120), 1, 1, 1, true, false) end
end)
