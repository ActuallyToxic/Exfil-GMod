-- Body-part medical rules shared by server and client.
-- The simulation itself runs on the server (sv_medical.lua); clients get a summary "view".

EXFIL.Med = EXFIL.Med or {}
local M = EXFIL.Med

M.PARTS = { "head", "torso", "l_arm", "r_arm", "l_leg", "r_leg" }
M.LIMB = { l_arm = true, r_arm = true, l_leg = true, r_leg = true }
M.NAMES = {
	head = "Head", torso = "Torso", l_arm = "Left Arm",
	r_arm = "Right Arm", l_leg = "Left Leg", r_leg = "Right Leg",
}
M.MAX = { head = 60, torso = 140, l_arm = 80, r_arm = 80, l_leg = 80, r_leg = 80 }

M.BLOOD_MAX = 6.0          -- litres
M.BLOOD_IMPAIRED = 5.0     -- vision fades, no sprinting
M.BLOOD_UNCONSCIOUS = 3.6  -- pass out
M.BLOOD_DEAD = 3.0         -- bleed out
M.WAKE_AFTER = 20          -- seconds before you can come round on your own
M.TRANSFUSION_RATE = 0.06  -- litres per second from a blood bag

M.HITGROUP = {
	[HITGROUP_HEAD] = "head",
	[HITGROUP_CHEST] = "torso",
	[HITGROUP_STOMACH] = "torso",
	[HITGROUP_GEAR] = "torso",
	[HITGROUP_GENERIC] = "torso",
	[HITGROUP_LEFTARM] = "l_arm",
	[HITGROUP_RIGHTARM] = "r_arm",
	[HITGROUP_LEFTLEG] = "l_leg",
	[HITGROUP_RIGHTLEG] = "r_leg",
}

-- "OK" / "Light" / "Moderate" / "Severe" and a colour for a part's damage.
function M.Severity(part, dmg)
	local f = (dmg or 0) / (M.MAX[part] or 100)
	if f <= 0 then return "OK", Color(90, 200, 90) end
	if f < 0.33 then return "Light", Color(220, 210, 80) end
	if f < 0.66 then return "Moderate", Color(240, 140, 40) end
	return "Severe", Color(220, 50, 40)
end

-- Can `item` be used on `part`, given a patient's view? Returns "" if yes, else why not.
function M.Check(view, item, part)
	if not view or not view.parts then return "Can't see their condition yet" end
	if view.dead then return "Too late" end
	local pv = view.parts[part]
	if not pv then return "Pick a body part" end
	if item == "bandage" then
		if (pv.wounds or 0) == 0 then return "No open wounds on the " .. string.lower(M.NAMES[part]) end
	elseif item == "tourniquet" then
		if not M.LIMB[part] then return "Tourniquets only go on arms and legs" end
	elseif item == "splint" then
		if not M.LIMB[part] or not pv.fracture then return "No fracture on the " .. string.lower(M.NAMES[part]) end
		if pv.splint then return "Already splinted" end
	elseif item == "epinephrine" then
		if view.conscious then return "Only works on someone who is unconscious" end
	elseif item == "surgical_kit" then
		if (pv.dmg or 0) <= 0 and not (pv.fracture and pv.splint) then return "Nothing to repair there" end
	end
	return ""
end

-- One-line status for a part, e.g. "Moderate  2 wounds  BLEEDING  FRACTURE (splinted)".
function M.PartLine(pv, part)
	if not pv then return "" end
	local sev = M.Severity(part, pv.dmg)
	local bits = { sev }
	if (pv.wounds or 0) > 0 then bits[#bits + 1] = pv.wounds .. (pv.wounds == 1 and " wound" or " wounds") end
	if pv.bleeding then bits[#bits + 1] = "BLEEDING" end
	if pv.tq then bits[#bits + 1] = "TOURNIQUET" end
	if pv.fracture then bits[#bits + 1] = pv.splint and "FRACTURE (splinted)" or "FRACTURE" end
	return table.concat(bits, "   ")
end

function M.PainWord(p)
	p = p or 0
	if p < 0.1 then return "None" end
	if p < 0.35 then return "Mild" end
	if p < 0.7 then return "Moderate" end
	return "Severe"
end
