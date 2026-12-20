-- Server-side medical simulation.
--
-- Six body parts take damage and wounds. Wounds bleed until bandaged, or until a
-- tourniquet goes on that limb. Losing blood fades your vision, then knocks you out
-- (you become a ragdoll squadmates can treat), then kills you. Limb hits can break
-- bones; pain and broken arms ruin your aim, broken legs slow you down.

local M = EXFIL.Med
local cfg = EXFIL.Config

-- ---------- state ----------

function M.New()
	local s = {
		blood = M.BLOOD_MAX, pain = 0, morphine = 0, mload = 0, transfusion = 0,
		conscious = true, dead = false, cause = "", uncon = 0,
		damage = {}, wounds = {}, fractured = {}, splinted = {}, tq = {},
	}
	for _, p in ipairs(M.PARTS) do
		s.damage[p] = 0
		s.wounds[p] = {}
	end
	for p in pairs(M.LIMB) do
		s.fractured[p] = false
		s.splinted[p] = false
		s.tq[p] = false
	end
	return s
end

function M.BleedRate(s)
	local total = 0
	for _, p in ipairs(M.PARTS) do
		if not (M.LIMB[p] and s.tq[p]) then
			for _, w in ipairs(s.wounds[p]) do
				total = total + w.bleed
			end
		end
	end
	return total
end

function M.Pain(s)
	return s.pain * (s.morphine > 0 and 0.25 or 1)
end

local function SpeedMult(s)
	local m = 1
	for _, l in ipairs({ "l_leg", "r_leg" }) do
		if s.fractured[l] and not s.splinted[l] then
			m = math.min(m, 0.45)
		elseif s.fractured[l] then
			m = math.min(m, 0.8)
		elseif s.damage[l] >= 40 then
			m = math.min(m, 0.75)
		end
	end
	if s.blood < M.BLOOD_IMPAIRED then m = m * 0.85 end
	return m
end

local function CanSprint(s)
	if s.fractured.l_leg or s.fractured.r_leg then return false end
	return s.blood >= M.BLOOD_IMPAIRED and M.Pain(s) < 0.7
end

local function AimSway(s)
	local v = M.Pain(s) * 0.5
	for _, a in ipairs({ "l_arm", "r_arm" }) do
		if s.fractured[a] and not s.splinted[a] then
			v = v + 0.6
		elseif s.damage[a] >= 40 then
			v = v + 0.25
		end
	end
	return v
end

-- Summary sent to every client (HUD, treatment menu, squad names).
function M.View(s)
	local parts = {}
	for _, p in ipairs(M.PARTS) do
		local blocked = M.LIMB[p] and s.tq[p]
		parts[p] = {
			dmg = math.Round(s.damage[p], 1),
			wounds = #s.wounds[p],
			bleeding = #s.wounds[p] > 0 and not blocked,
			fracture = s.fractured[p] or false,
			splint = s.splinted[p] or false,
			tq = s.tq[p] or false,
		}
	end
	return {
		blood = math.Round(s.blood, 2),
		pain = math.Round(M.Pain(s), 2),
		morphine = s.morphine > 0,
		transfusing = s.transfusion > 0,
		conscious = s.conscious,
		dead = s.dead,
		uncon = math.floor(s.uncon),
		parts = parts,
	}
end

-- Movement and health bar follow the medical state.
function M.ApplyEffects(ply)
	local s = ply.ExfilMed
	if not s or not ply:Alive() then return end
	local mult = SpeedMult(s)
	local walk = cfg.WalkSpeed * mult
	if ply.ExfilAction then walk = walk * 0.4 end
	ply:SetWalkSpeed(walk)
	ply:SetSlowWalkSpeed(walk * 0.5)
	ply:SetRunSpeed(CanSprint(s) and not ply.ExfilAction and cfg.RunSpeed * mult or walk)
	ply:SetJumpPower((s.fractured.l_leg or s.fractured.r_leg) and 0 or cfg.JumpPower)
	local hp = (s.blood - M.BLOOD_DEAD) / (M.BLOOD_MAX - M.BLOOD_DEAD) * 100
	ply:SetHealth(math.Clamp(math.Round(hp), 1, 100))
end

-- ---------- damage ----------

function M.Hit(ply, part, amount)
	local s = ply.ExfilMed
	if not s or s.dead or not M.NAMES[part] or amount <= 0 then return end
	s.damage[part] = s.damage[part] + amount

	local size, bleed = "minor", 0.006
	if amount >= 25 then
		size, bleed = "large", 0.03
	elseif amount >= 12 then
		size, bleed = "medium", 0.015
	end
	if part == "torso" then bleed = bleed * 1.3 elseif part == "head" then bleed = bleed * 1.5 end
	table.insert(s.wounds[part], { size = size, bleed = bleed })
	s.pain = math.min(s.pain + amount / 70, 1.5)

	if M.LIMB[part] and amount >= 10 and not s.fractured[part] and math.random() < 0.3 then
		s.fractured[part] = true
		s.splinted[part] = false
		EXFIL.Notify(ply, "Your " .. string.lower(M.NAMES[part]) .. " is broken!")
	end

	if ply.ExfilAction then M.CancelAction(ply, "Interrupted: you were hit") end

	if part == "head" and (amount >= 35 or s.damage.head >= M.MAX.head) then
		M.Die(ply, "Head wound")
		return
	end
	if s.damage.torso >= M.MAX.torso * 1.5 then
		M.Die(ply, "Torso trauma")
		return
	end
	if s.conscious and (s.damage.torso >= M.MAX.torso or (amount >= 30 and math.random() < 0.3)) then
		M.KnockOut(ply)
	end

	-- Pain flinch.
	ply:ViewPunch(Angle(math.Rand(-1, 1) * amount * 0.15, math.Rand(-1, 1) * amount * 0.15, 0))
	M.ApplyEffects(ply)
end

-- Damage that isn't a single bullet: falls hit the legs, blasts spread over the body.
function M.HitSpread(ply, kind, amount)
	if kind == "fall" then
		M.Hit(ply, "l_leg", amount * 0.5)
		M.Hit(ply, "r_leg", amount * 0.5)
	elseif kind == "blast" then
		M.Hit(ply, "torso", amount * 0.4)
		for p in pairs(M.LIMB) do
			if math.random() < 0.6 then M.Hit(ply, p, amount * 0.15) end
		end
	else
		M.Hit(ply, "torso", amount)
	end
end

-- ---------- over time ----------

function M.Tick(ply, dt)
	local s = ply.ExfilMed
	if not s or s.dead then return end
	s.blood = s.blood - M.BleedRate(s) * dt
	if s.transfusion > 0 then
		local add = math.min(s.transfusion, M.TRANSFUSION_RATE * dt)
		s.transfusion = s.transfusion - add
		s.blood = math.min(s.blood + add, M.BLOOD_MAX)
	end
	s.morphine = math.max(s.morphine - dt, 0)
	s.mload = math.max(s.mload - dt / 240, 0)

	-- Pain fades slowly, but an unsplinted fracture or a tourniquet keeps it up.
	local floorPain = 0
	for p in pairs(M.LIMB) do
		if s.fractured[p] and not s.splinted[p] then floorPain = math.max(floorPain, 0.45) end
		if s.tq[p] then floorPain = math.max(floorPain, 0.35) end
	end
	s.pain = math.max(s.pain - dt * 0.008, floorPain)

	if s.blood <= M.BLOOD_DEAD then
		M.Die(ply, "Blood loss")
		return
	end
	if s.conscious and s.blood <= M.BLOOD_UNCONSCIOUS then
		M.KnockOut(ply)
	elseif not s.conscious then
		s.uncon = s.uncon + dt
		if s.uncon >= M.WAKE_AFTER and s.blood > M.BLOOD_UNCONSCIOUS + 0.3
				and M.BleedRate(s) == 0 and M.Pain(s) < 0.9 then
			M.Wake(ply)
		end
	else
		-- Shaky aim from pain and arm injuries.
		local sway = AimSway(s)
		if sway > 0.05 and math.random() < dt * 4 then
			ply:ViewPunch(Angle(math.Rand(-1, 1) * sway * 1.5, math.Rand(-1, 1) * sway * 1.5, 0))
		end
	end
	M.ApplyEffects(ply)
end

-- ---------- unconscious / waking / death ----------

local function SaveGear(ply)
	local saved = { weapons = {}, ammo = {} }
	local active = ply:GetActiveWeapon()
	saved.active = IsValid(active) and active:GetClass() or nil
	for _, w in ipairs(ply:GetWeapons()) do
		table.insert(saved.weapons, { class = w:GetClass(), clip = w:Clip1() })
	end
	for _, it in pairs(EXFIL.Items) do
		if it.type == "ammo" then
			local n = ply:GetAmmoCount(it.ammo)
			if n > 0 then saved.ammo[it.ammo] = n end
		end
	end
	-- Spare mags held by a gun (Sandstorm SWEPs) are kept as reserve ammo while down.
	for _, w in ipairs(ply:GetWeapons()) do
		local spare = EXFIL.SpareRounds(w)
		local name = spare > 0 and game.GetAmmoName(w:GetPrimaryAmmoType())
		if name then saved.ammo[name] = (saved.ammo[name] or 0) + spare end
	end
	return saved
end

function M.KnockOut(ply)
	local s = ply.ExfilMed
	if not s or not s.conscious or s.dead then return end
	s.conscious = false
	s.uncon = 0
	if ply.ExfilAction then M.CancelAction(ply) end

	local rag = ents.Create("prop_ragdoll")
	if IsValid(rag) then
		rag:SetModel(ply:GetModel())
		rag:SetPos(ply:GetPos())
		rag:SetAngles(Angle(0, ply:EyeAngles().y, 0))
		rag:SetSkin(ply:GetSkin())
		rag:Spawn()
		rag:Activate()
		local vel = ply:GetVelocity()
		for i = 0, rag:GetPhysicsObjectCount() - 1 do
			local phys = rag:GetPhysicsObjectNum(i)
			local pos, ang = ply:GetBonePosition(rag:TranslatePhysBoneToBone(i))
			if IsValid(phys) and pos then
				phys:SetPos(pos)
				phys:SetAngles(ang)
				phys:SetVelocity(vel)
			end
		end
		rag:SetCollisionGroup(COLLISION_GROUP_WEAPON)
		rag:SetNW2Entity("exfil_owner", ply)
		rag.ExfilOwner = ply
		ply.ExfilRagdoll = rag
	end

	ply.ExfilSaved = SaveGear(ply)
	ply:StripWeapons()
	ply:StripAmmo()
	if IsValid(rag) then
		ply:Spectate(OBS_MODE_CHASE)
		ply:SpectateEntity(rag)
	end
	EXFIL.Notify(ply, "You passed out. A squadmate can treat you; epinephrine wakes you up.")
end

function M.Wake(ply)
	local s = ply.ExfilMed
	if not s or s.conscious or s.dead then return end
	s.conscious = true
	local rag = ply.ExfilRagdoll
	local pos = IsValid(rag) and rag:GetPos() or ply:GetPos()

	ply.ExfilReviving = true
	ply:UnSpectate()
	ply:Spawn()
	ply.ExfilReviving = nil

	-- Stand up where the body was, on the floor.
	local tr = util.TraceHull({
		start = pos + Vector(0, 0, 40), endpos = pos - Vector(0, 0, 100),
		mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 72), filter = { ply, rag },
	})
	ply:SetPos(tr.HitPos)

	local saved = ply.ExfilSaved or { weapons = {}, ammo = {} }
	ply:StripWeapons()
	ply:StripAmmo()
	for _, w in ipairs(saved.weapons) do
		local wep = EXFIL.GiveGun(ply, w.class)
		if IsValid(wep) and w.clip and w.clip >= 0 then wep:SetClip1(w.clip) end
	end
	for ammoType, n in pairs(saved.ammo) do
		ply:SetAmmo(n, ammoType)
	end
	if saved.active then ply:SelectWeapon(saved.active) end
	ply.ExfilSaved = nil

	if IsValid(rag) then rag:Remove() end
	ply.ExfilRagdoll = nil
	M.ApplyEffects(ply)
	EXFIL.Notify(ply, "You came to.")
end

function M.Die(ply, cause)
	local s = ply.ExfilMed
	if not s or s.dead then return end
	s.dead = true
	s.conscious = false
	s.cause = cause
	if ply.ExfilAction then M.CancelAction(ply) end
	EXFIL.OnRaidDeath(ply, cause)
end

-- ---------- treatment ----------

-- Applies a treatment that has passed M.Check. Returns a message.
function M.Treat(patient, item, part)
	local s = patient.ExfilMed
	if not s or s.dead then return "Too late" end
	local where = string.lower(M.NAMES[part] or part)
	local msg = ""
	if item == "bandage" then
		local list = s.wounds[part]
		if #list == 0 then return "Nothing to bandage" end
		local worst = 1
		for i, w in ipairs(list) do
			if w.bleed > list[worst].bleed then worst = i end
		end
		if list[worst].size == "large" then
			list[worst] = { size = "medium", bleed = list[worst].bleed * 0.5 }
			msg = "Bandaged the " .. where .. ", but the wound needs another bandage"
		else
			table.remove(list, worst)
			msg = "Bandaged the " .. where
		end
	elseif item == "tourniquet" then
		s.tq[part] = not s.tq[part]
		msg = (s.tq[part] and "Tourniquet on the " or "Tourniquet off the ") .. where
	elseif item == "splint" then
		s.splinted[part] = true
		msg = "Splinted the " .. where
	elseif item == "morphine" then
		s.morphine = 180
		s.mload = s.mload + 1
		msg = "Morphine is kicking in"
		if s.mload > 2.5 then
			msg = "Morphine overdose!"
			M.KnockOut(patient)
		end
	elseif item == "epinephrine" then
		if not s.conscious and s.blood > M.BLOOD_UNCONSCIOUS then
			M.Wake(patient)
			msg = "Epinephrine worked"
		else
			msg = "Epinephrine had no effect: they need blood first"
		end
	elseif item == "blood_bag" then
		s.transfusion = s.transfusion + 0.5
		msg = "Blood transfusion started"
	elseif item == "surgical_kit" then
		s.damage[part] = math.max(s.damage[part] - 50, 0)
		if M.LIMB[part] and s.fractured[part] and s.splinted[part] then
			s.fractured[part] = false
			s.splinted[part] = false
		end
		msg = "Repaired the " .. where
	else
		return "Unknown treatment"
	end
	M.ApplyEffects(patient)
	return msg
end

local function SendAction(ply, item, part, duration, who)
	net.Start("exfil_action")
	net.WriteString(item or "")
	net.WriteString(part or "")
	net.WriteFloat(duration or 0)
	net.WriteString(who or "")
	net.Send(ply)
end

function M.CancelAction(ply, why)
	if not ply.ExfilAction then return end
	ply.ExfilAction = nil
	SendAction(ply, "", "", 0, "")
	if why then EXFIL.Notify(ply, why) end
	M.ApplyEffects(ply)
end

-- `target` is the entity the medic is looking at: a player or an unconscious body.
function M.StartTreatment(medic, target, item, part)
	if not EXFIL.InRaid(medic) or not medic:Alive() then return end
	local ms = medic.ExfilMed
	if not ms or not ms.conscious or medic.ExfilAction then return end
	local def = EXFIL.Items[item]
	if not def or def.type ~= "med" or not M.NAMES[part] then return end

	local patient = target
	if IsValid(target) and target:GetClass() == "prop_ragdoll" then patient = target.ExfilOwner end
	if not IsValid(patient) or not patient:IsPlayer() or not patient.ExfilMed then return end
	if patient ~= medic and medic:GetPos():Distance(target:GetPos()) > cfg.TreatReach + 40 then
		EXFIL.Notify(medic, "Get closer to treat them")
		return
	end

	local removing = item == "tourniquet" and patient.ExfilMed.tq[part]
	local meds = medic.ExfilRaid.meds
	if not removing and (meds[item] or 0) <= 0 then
		EXFIL.Notify(medic, "You have no " .. def.name)
		return
	end
	local why = M.Check(M.View(patient.ExfilMed), item, part)
	if why ~= "" then
		EXFIL.Notify(medic, why)
		return
	end

	local duration = def.time * (removing and 0.6 or 1)
	medic.ExfilAction = {
		item = item, part = part, patient = patient, at = target,
		finish = CurTime() + duration, removing = removing,
	}
	SendAction(medic, item, part, duration, patient == medic and "yourself" or patient:Nick())
	M.ApplyEffects(medic)
end

function M.ThinkAction(medic)
	local a = medic.ExfilAction
	if not a then return end
	if not IsValid(a.patient) or not IsValid(a.at) or not a.patient.ExfilMed or a.patient.ExfilMed.dead then
		M.CancelAction(medic, "Treatment stopped")
		return
	end
	if a.patient ~= medic and medic:GetPos():Distance(a.at:GetPos()) > cfg.TreatReach + 60 then
		M.CancelAction(medic, "Treatment stopped: you moved away")
		return
	end
	if CurTime() < a.finish then return end

	medic.ExfilAction = nil
	local meds = medic.ExfilRaid.meds
	if a.removing then
		meds[a.item] = (meds[a.item] or 0) + 1
	else
		meds[a.item] = math.max((meds[a.item] or 0) - 1, 0)
	end
	local msg = M.Treat(a.patient, a.item, a.part)
	EXFIL.Notify(medic, msg)
	if a.patient ~= medic then
		EXFIL.Notify(a.patient, medic:Nick() .. " used " .. EXFIL.ItemName(a.item) .. " on your " .. string.lower(M.NAMES[a.part]))
	end
	EXFIL.SendInventory(medic)
	M.ApplyEffects(medic)
end
