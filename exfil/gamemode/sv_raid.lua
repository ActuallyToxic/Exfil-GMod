-- Raid flow: hideout (lobby) -> raid -> results -> hideout.

local D = EXFIL.Data
local M = EXFIL.Med
local cfg = EXFIL.Config

EXFIL.Raid = EXFIL.Raid or {}
local R = EXFIL.Raid

function EXFIL.SetState(state)
	SetGlobal2Int("exfil_state", state)
end

-- ---------- finding places on any map ----------

local function GoodGround(pos)
	local tr = util.TraceLine({ start = pos + Vector(0, 0, 64), endpos = pos - Vector(0, 0, 256), mask = MASK_SOLID_BRUSHONLY })
	if not tr.Hit or tr.HitSky or tr.HitNormal.z < 0.7 then return nil end
	if bit.band(util.PointContents(tr.HitPos + Vector(0, 0, 8)), CONTENTS_WATER) ~= 0 then return nil end
	-- Room for a person to stand.
	local hull = util.TraceHull({ start = tr.HitPos + Vector(0, 0, 4), endpos = tr.HitPos + Vector(0, 0, 4),
		mins = Vector(-16, -16, 0), maxs = Vector(16, 16, 70), mask = MASK_PLAYERSOLID })
	if hull.StartSolid then return nil end
	return tr.HitPos
end

local function SpawnPoints()
	local list = {}
	for _, cls in ipairs({ "info_player_start", "info_player_deathmatch", "info_player_combine",
			"info_player_rebel", "info_player_counterterrorist", "info_player_terrorist", "gmod_player_start" }) do
		for _, e in ipairs(ents.FindByClass(cls)) do list[#list + 1] = e:GetPos() end
	end
	return list
end

-- A random standing spot. Uses the map's navmesh when it has one; otherwise searches
-- around the spawn points.
function EXFIL.RandomPoint(awayFrom, minDist)
	local areas = navmesh.GetAllNavAreas()
	for _ = 1, 60 do
		local pos
		if #areas > 0 then
			local a = areas[math.random(#areas)]
			if a:GetSizeX() >= 32 and a:GetSizeY() >= 32 and not a:IsUnderwater() then
				pos = GoodGround(a:GetRandomPoint())
			end
		else
			local spawns = SpawnPoints()
			if #spawns > 0 then
				local base = spawns[math.random(#spawns)]
				local spread = 3000
				pos = GoodGround(base + Vector(math.Rand(-spread, spread), math.Rand(-spread, spread), math.Rand(0, 300)))
				if pos and not util.IsInWorld(pos + Vector(0, 0, 32)) then pos = nil end
			end
		end
		if pos and (not awayFrom or pos:Distance(awayFrom) >= (minDist or 0)) then return pos end
	end
	-- Give up on distance before giving up entirely.
	if awayFrom then return EXFIL.RandomPoint() end
	local spawns = SpawnPoints()
	return spawns[1] or Vector(0, 0, 0)
end

-- ---------- spawning ----------

function EXFIL.SpawnLoot(id, pos)
	local ent = ents.Create("exfil_loot")
	if not IsValid(ent) then return end
	ent:SetItemID(id)
	ent:SetPos(pos + Vector(0, 0, 12))
	ent:SetAngles(Angle(0, math.random(0, 359), 0))
	ent:Spawn()
	return ent
end

function EXFIL.DropItems(pos, ids)
	for i, id in ipairs(ids) do
		if i > 30 then break end
		local ent = EXFIL.SpawnLoot(id, pos + Vector(math.Rand(-30, 30), math.Rand(-30, 30), 8 + i * 2))
		if IsValid(ent) then
			local phys = ent:GetPhysicsObject()
			if IsValid(phys) then phys:SetVelocity(VectorRand() * 80 + Vector(0, 0, 100)) end
		end
	end
end

local function SpawnRaider(pos)
	local npc = ents.Create(cfg.NPCClass)
	if not IsValid(npc) then return end
	npc:SetPos(pos + Vector(0, 0, 8))
	npc:SetAngles(Angle(0, math.random(0, 359), 0))
	local gun = cfg.NPCWeapons[math.random(#cfg.NPCWeapons)]
	npc:SetKeyValue("additionalequipment", gun)
	npc:SetKeyValue("spawnflags", tostring(SF_NPC_NO_WEAPON_DROP))   -- they drop an Exfil item instead
	npc:SetKeyValue("NumGrenades", tostring(cfg.NPCGrenades))
	npc:Spawn()
	npc:Activate()
	npc:SetCurrentWeaponProficiency(WEAPON_PROFICIENCY_AVERAGE)
	npc.ExfilRaider = true
	npc.ExfilGun = gun
	return npc
end

local function ClearMap()
	game.CleanUpMap(false)
	-- Remove the map's own NPCs, guns and pickups so only Exfil's spawns exist.
	local doomed = {}
	for _, e in ents.Iterator() do
		if IsValid(e) and not e:IsPlayer() then
			local cls = e:GetClass()
			if e:IsNPC() or string.StartWith(cls, "item_") or (e:IsWeapon() and not IsValid(e:GetOwner())) then
				doomed[#doomed + 1] = e
			end
		end
	end
	for _, e in ipairs(doomed) do
		if IsValid(e) then e:Remove() end
	end
end

-- ---------- raid start ----------

function EXFIL.StartRaid()
	if EXFIL.GetState() ~= EXFIL.STATE_LOBBY then return end
	local squad = player.GetAll()
	if #squad == 0 then return end
	timer.Remove("exfil_countdown")

	ClearMap()
	R.insertion = EXFIL.RandomPoint()
	R.extracts = {}
	local names = { "North Gate", "Old Bridge", "Service Tunnel", "Radio Tower", "Rail Yard", "Dry Canal" }
	table.Shuffle(names)
	for i = 1, cfg.ExtractCount do
		local pos = EXFIL.RandomPoint(R.insertion, cfg.MinExtractDistance)
		local zone = ents.Create("exfil_extract")
		zone:SetPos(pos)
		zone:SetZoneName(names[i] or ("Extract " .. i))
		zone:Spawn()
		R.extracts[#R.extracts + 1] = zone
	end
	for _ = 1, cfg.LootCount do
		EXFIL.SpawnLoot(EXFIL.RollLoot(), EXFIL.RandomPoint())
	end
	for _ = 1, EXFIL.RaiderCount() do
		SpawnRaider(EXFIL.RandomPoint(R.insertion, cfg.MinRaiderDistance))
	end

	SetGlobal2Float("exfil_raid_end", CurTime() + EXFIL.RaidSeconds())
	EXFIL.SetState(EXFIL.STATE_RAID)
	for i, ply in ipairs(squad) do
		EXFIL.Deploy(ply, i)
	end
	PrintMessage(HUD_PRINTTALK, "[Exfil] Raid started. Find loot and reach an extract.")
end

-- Moves a player's loadout out of their stash and into the raid.
function EXFIL.Deploy(ply, index)
	local prof = D.Get(ply)
	local lo = prof.loadout or {}
	local raid = { weapons = {}, ammo = {}, meds = {}, backpack = {} }
	for _, slot in ipairs({ "primary", "secondary" }) do
		local cls = lo[slot]
		if cls and cls ~= "" and D.StashCount(prof, cls) > 0 then
			D.StashAdd(prof, cls, -1)
			raid.weapons[#raid.weapons + 1] = cls
		end
	end
	for id, n in pairs(lo.ammo or {}) do
		local k = math.min(n, D.StashCount(prof, id))
		if k > 0 then D.StashAdd(prof, id, -k) raid.ammo[id] = k end
	end
	for id, n in pairs(lo.meds or {}) do
		local k = math.min(n, D.StashCount(prof, id))
		if k > 0 then D.StashAdd(prof, id, -k) raid.meds[id] = k end
	end
	EXFIL.RecoverSaturation(prof)
	prof.raids = (prof.raids or 0) + 1
	D.Save(ply)   -- saved now, so quitting mid-raid can't duplicate gear

	ply.ExfilRaid = raid
	ply.ExfilMed = M.New()
	ply.ExfilAction = nil
	ply.ExfilDeathHandled = nil
	ply.ExfilReady = false
	ply:SetNW2Bool("exfil_inraid", true)
	ply:SetNW2Float("exfil_extract_end", 0)
	ply:UnSpectate()
	ply:Spawn()

	-- Squad lands together, spread in a small circle.
	local ang = (index - 1) * 60
	local offset = Vector(math.cos(math.rad(ang)), math.sin(math.rad(ang)), 0) * (index > 1 and 70 or 0)
	local pos = GoodGround(R.insertion + offset) or R.insertion
	ply:SetPos(pos + Vector(0, 0, 4))
	ply:SetEyeAngles(Angle(0, math.random(0, 359), 0))

	EXFIL.SendProfile(ply)
	EXFIL.SendInventory(ply)
	EXFIL.Notify(ply, "Deployed. Your kit is at risk: die and it's gone.")
end

-- ---------- guns ----------
-- Sandstorm SWEPs keep spare magazines on the gun itself: a new one starts with free full
-- mags, and it moves the owner's reserve ammo of its type into its mags whenever it can.
-- These helpers make those guns follow Exfil's rule that every round comes from a box.

-- Spare rounds a gun holds outside its loaded magazine (0 for normal guns).
function EXFIL.SpareRounds(wep)
	return (IsValid(wep) and wep.IsSandSwep and wep.GetSpareRounds) and wep:GetSpareRounds() or 0
end

-- Player:Give, allowed past PlayerCanPickupWeapon (which blocks guns lying on the map).
local function Give(ply, cls, noAmmo)
	ply.ExfilGiving = true
	local wep = ply:Give(cls, noAmmo)
	ply.ExfilGiving = nil
	return wep
end

-- Gives a gun with no free ammo; the player's reserve ammo is left as it was.
function EXFIL.GiveGun(ply, cls)
	local sw = weapons.Get(cls)
	if not (sw and sw.IsSandSwep) then return Give(ply, cls, true) end
	-- Hold back reserve ammo so the gun can't swallow it while it still has its free mags.
	local ammo = sw.Primary and sw.Primary.Ammo
	local had = ammo and ply:GetAmmoCount(ammo) or 0
	if had > 0 then ply:SetAmmo(0, ammo) end
	local wep = Give(ply, cls, true)
	if had > 0 then ply:SetAmmo(had, ammo) end
	if IsValid(wep) and wep.SetMags then
		wep:SetMags({})
		wep:SetClip1(0)
	end
	return wep
end

-- Fills an empty gun's magazine from the player's reserve ammo.
function EXFIL.LoadGun(ply, wep)
	if not IsValid(wep) then return end
	if wep.IsSandSwep and wep.SetMags then
		wep:AbsorbReserveAmmo()   -- reserve ammo becomes spare mags
		local mags = table.Copy(wep:GetMags())
		if #mags == 0 then return end
		if wep:PoolsAmmo() then
			local load = math.min(wep:GetMagSize(), mags[1])
			wep:SetClip1(load)
			wep:SetMags({ mags[1] - load })
		else
			wep:SetClip1(table.remove(mags, 1))
			wep:SetMags(mags)
		end
		return
	end
	local maxClip = wep:GetMaxClip1()
	local ammoType = wep:GetPrimaryAmmoType()
	if maxClip > 0 and ammoType >= 0 then
		local load = math.min(maxClip, ply:GetAmmoCount(ammoType))
		wep:SetClip1(load)
		ply:RemoveAmmo(load, ammoType)
	end
end

-- Called from PlayerLoadout while in a raid.
function EXFIL.GiveRaidLoadout(ply)
	local raid = ply.ExfilRaid
	ply:StripWeapons()
	ply:StripAmmo()
	Give(ply, "weapon_crowbar")
	local guns, first = {}, nil
	for _, cls in ipairs(raid.weapons) do
		local wep = EXFIL.GiveGun(ply, cls)
		if IsValid(wep) then
			guns[#guns + 1] = wep
			first = first or cls
		end
	end
	for id, n in pairs(raid.ammo) do
		local it = EXFIL.Items[id]
		ply:GiveAmmo(it.amount * n, it.ammo, true)
	end
	raid.ammo = {}   -- now held as normal GMod ammo
	for _, wep in ipairs(guns) do EXFIL.LoadGun(ply, wep) end
	if first then ply:SelectWeapon(first) end
	M.ApplyEffects(ply)
end

-- ---------- looting ----------

-- The loot a player is looking at: what's under the crosshair, or failing that the
-- closest loot near where they're aiming (small items are easy to miss).
function EXFIL.LootInView(ply)
	local start = ply:GetShootPos()
	local tr = util.TraceLine({
		start = start, endpos = start + ply:GetAimVector() * 140,
		filter = ply, mask = MASK_SHOT,
	})
	if IsValid(tr.Entity) and tr.Entity:GetClass() == "exfil_loot" then return tr.Entity end
	local best, bestDist
	for _, ent in ipairs(ents.FindInSphere(tr.HitPos, 40)) do
		if ent:GetClass() == "exfil_loot" then
			local d = ent:GetPos():DistToSqr(tr.HitPos)
			if not bestDist or d < bestDist then best, bestDist = ent, d end
		end
	end
	return best
end

-- Pressing E picks up loot directly, without relying on GMod's own "use" detection.
hook.Add("KeyPress", "exfil_pickup", function(ply, key)
	if key ~= IN_USE or not EXFIL.InRaid(ply) then return end
	local loot = EXFIL.LootInView(ply)
	if IsValid(loot) then EXFIL.PickUp(ply, loot) end
end)

-- The gun the player holds in a loadout slot (primary/secondary), if any.
function EXFIL.HeldGun(ply, slot)
	for _, w in ipairs(ply:GetWeapons()) do
		local it = EXFIL.Items[w:GetClass()]
		if it and it.type == "weapon" and it.slot == slot then return w end
	end
end

-- Where a picked-up item goes: "hands", "pouch", "backpack", or nil if there's no room.
local function Destination(ply, id)
	local it = EXFIL.Items[id]
	local raid = ply.ExfilRaid
	if it.type == "weapon" and not IsValid(EXFIL.HeldGun(ply, it.slot)) and not ply:HasWeapon(id) then
		return "hands"
	end
	if it.type == "med" and (raid.meds[id] or 0) < cfg.MaxMedsPerType then return "pouch" end
	if EXFIL.PackUsed(raid.backpack) + EXFIL.ItemSlots(id) <= cfg.BackpackSlots then return "backpack" end
end

function EXFIL.PickUp(ply, ent)
	if not IsValid(ent) or ent.ExfilTaken then return end
	if not EXFIL.InRaid(ply) or not ply.ExfilRaid then return end
	local s = ply.ExfilMed
	if not s or not s.conscious then return end
	local id = ent:GetItemID()
	local it = EXFIL.Items[id]
	if not it then ent:Remove() return end
	local raid = ply.ExfilRaid

	local where = Destination(ply, id)
	if not where then
		local need = EXFIL.ItemSlots(id)
		EXFIL.Notify(ply, "No room: " .. it.name .. " needs " .. need .. " backpack slot" .. (need > 1 and "s" or "")
			.. " (" .. EXFIL.PackUsed(raid.backpack) .. " / " .. cfg.BackpackSlots .. " used)")
		return
	end
	if where == "hands" then
		EXFIL.LoadGun(ply, EXFIL.GiveGun(ply, id))
	elseif where == "pouch" then
		raid.meds[id] = (raid.meds[id] or 0) + 1
	else
		raid.backpack[#raid.backpack + 1] = id
	end
	ent.ExfilTaken = true
	ent:EmitSound("items/itempickup.wav", 60)
	ent:Remove()
	EXFIL.Notify(ply, "Picked up " .. it.name .. (where == "backpack" and " (backpack)" or ""))
	EXFIL.SendInventory(ply)
end

-- Uses a backpack item: an ammo box goes into reserve ammo, a med goes into the pouch,
-- and a gun is swapped with the one held in that slot (which goes into the backpack).
function EXFIL.UseFromBackpack(ply, index, expected)
	if not EXFIL.InRaid(ply) or not ply.ExfilRaid then return false end
	local s = ply.ExfilMed
	if not s or not s.conscious then return false end
	local raid = ply.ExfilRaid
	local id = raid.backpack[index]
	if not id or (expected and id ~= expected) then return false end
	local it = EXFIL.Items[id]
	if it.type == "ammo" then
		table.remove(raid.backpack, index)
		ply:GiveAmmo(it.amount, it.ammo)
		EXFIL.Notify(ply, "Loaded " .. it.amount .. " rounds into your reserve")
	elseif it.type == "med" then
		if (raid.meds[id] or 0) >= cfg.MaxMedsPerType then
			EXFIL.Notify(ply, "Your med pouch is full of " .. it.name .. "s")
			return false
		end
		table.remove(raid.backpack, index)
		raid.meds[id] = (raid.meds[id] or 0) + 1
		EXFIL.Notify(ply, it.name .. " moved to your med pouch")
	elseif it.type == "weapon" then
		if ply:HasWeapon(id) then
			EXFIL.Notify(ply, "You're already holding a " .. it.name)
			return false
		end
		local held = EXFIL.HeldGun(ply, it.slot)
		if IsValid(held) then
			-- Unload the old gun's magazine and spare mags into reserve, then stow it.
			local rounds = math.max(held:Clip1(), 0) + EXFIL.SpareRounds(held)
			local ammoType = held:GetPrimaryAmmoType()
			if rounds > 0 and ammoType >= 0 then ply:GiveAmmo(rounds, game.GetAmmoName(ammoType), true) end
			raid.backpack[index] = held:GetClass()   -- same slot type, so it takes the same space
			ply:StripWeapon(held:GetClass())
		else
			table.remove(raid.backpack, index)
		end
		local wep = EXFIL.GiveGun(ply, id)
		EXFIL.LoadGun(ply, wep)
		if IsValid(wep) then ply:SelectWeapon(id) end
		EXFIL.Notify(ply, "Equipped " .. it.name)
	else
		return false
	end
	EXFIL.SendInventory(ply)
	return true
end

-- Drops one backpack item on the ground in front of the player.
-- If expected is given, the slot must still hold that item (the client's view may be stale).
function EXFIL.DropFromBackpack(ply, index, expected)
	if not EXFIL.InRaid(ply) or not ply.ExfilRaid then return false end
	local s = ply.ExfilMed
	if not s or not s.conscious then return false end
	local pack = ply.ExfilRaid.backpack
	local id = pack[index]
	if not id then return false end
	if expected and id ~= expected then return false end
	table.remove(pack, index)
	local fwd = ply:GetAimVector()
	fwd.z = 0
	fwd:Normalize()
	local start = ply:GetPos() + Vector(0, 0, 40)
	local tr = util.TraceLine({ start = start, endpos = start + fwd * 50, filter = ply, mask = MASK_SOLID })
	local ent = EXFIL.SpawnLoot(id, tr.HitPos - fwd * 10)
	if IsValid(ent) then
		local phys = ent:GetPhysicsObject()
		if IsValid(phys) then phys:SetVelocity(fwd * 60) end
	end
	EXFIL.Notify(ply, "Dropped " .. EXFIL.ItemName(id))
	EXFIL.SendInventory(ply)
	return true
end

-- Everything a player is carrying, as item ids.
local function CarriedItems(ply)
	local items = {}
	local raid = ply.ExfilRaid or { meds = {}, backpack = {} }
	local saved = ply.ExfilSaved
	local weapons, ammo = {}, {}
	if saved then
		for _, w in ipairs(saved.weapons) do weapons[#weapons + 1] = { class = w.class, clip = w.clip, spare = w.spare } end
		ammo = table.Copy(saved.ammo)
	else
		for _, w in ipairs(ply:GetWeapons()) do
			weapons[#weapons + 1] = { class = w:GetClass(), clip = w:Clip1(), spare = EXFIL.SpareRounds(w) }
		end
		for _, it in pairs(EXFIL.Items) do
			if it.type == "ammo" then ammo[it.ammo] = ply:GetAmmoCount(it.ammo) end
		end
	end
	for _, w in ipairs(weapons) do
		local it = EXFIL.Items[w.class]
		if it and it.type == "weapon" then
			items[#items + 1] = w.class
			-- Unload the magazine (and any spare mags the gun holds) back into reserve ammo.
			local rounds = math.max(w.clip or 0, 0) + (w.spare or 0)
			if it.ammoItem and rounds > 0 then
				local ammoName = EXFIL.Items[it.ammoItem].ammo
				ammo[ammoName] = (ammo[ammoName] or 0) + rounds
			end
		end
	end
	for id, it in pairs(EXFIL.Items) do
		if it.type == "ammo" then
			local boxes = math.floor((ammo[it.ammo] or 0) / it.amount + 0.5)
			for _ = 1, boxes do items[#items + 1] = id end
		end
	end
	for id, n in pairs(raid.meds or {}) do
		for _ = 1, n do items[#items + 1] = id end
	end
	for _, id in ipairs(raid.backpack or {}) do items[#items + 1] = id end
	return items
end

-- ---------- leaving the raid ----------

local function FinishPlayer(ply, result, lines)
	ply:SetNW2Bool("exfil_inraid", false)
	ply:SetNW2Float("exfil_extract_end", 0)
	ply.ExfilAction = nil
	ply.ExfilRaid = nil
	ply.ExfilSaved = nil
	if ply:Alive() then
		ply:StripWeapons()
		ply:KillSilent()
	end
	ply:Spectate(OBS_MODE_ROAMING)
	EXFIL.SendResult(ply, result, lines)
	EXFIL.SendProfile(ply)
	timer.Simple(0.5, EXFIL.CheckRaidEnd)
end

function EXFIL.Extract(ply)
	if not EXFIL.InRaid(ply) or not ply.ExfilMed or not ply.ExfilMed.conscious then return end
	local prof = D.Get(ply)
	local counts, value = {}, 0
	for _, id in ipairs(CarriedItems(ply)) do
		D.StashAdd(prof, id, 1)
		counts[id] = (counts[id] or 0) + 1
		value = value + EXFIL.SellValue(id)
	end
	local lines = {}
	for _, id in ipairs(EXFIL.SortedItemIds(function(it) return counts[it.id] end)) do
		lines[#lines + 1] = counts[id] .. "x " .. EXFIL.ItemName(id)
	end
	prof.extracts = (prof.extracts or 0) + 1
	prof.last = "Extracted with gear worth $" .. value .. "."
	D.Save(ply)
	PrintMessage(HUD_PRINTTALK, "[Exfil] " .. ply:Nick() .. " extracted.")
	FinishPlayer(ply, "EXTRACTED", lines)
end

-- Death inside a raid: everything carried drops where the body is.
function EXFIL.OnRaidDeath(ply, cause)
	if ply.ExfilDeathHandled or not EXFIL.InRaid(ply) then return end
	ply.ExfilDeathHandled = true
	local rag = ply.ExfilRagdoll
	local pos = IsValid(rag) and rag:GetPos() or ply:GetPos()
	EXFIL.DropItems(pos + Vector(0, 0, 16), CarriedItems(ply))
	if IsValid(rag) then
		rag.ExfilOwner = nil
		rag:SetNW2Entity("exfil_owner", NULL)
		rag:SetColor(Color(120, 90, 90))
	end
	ply.ExfilRagdoll = nil

	local prof = D.Get(ply)
	prof.last = "Killed in action (" .. cause .. "). Kit lost."
	D.Save(ply)
	PrintMessage(HUD_PRINTTALK, "[Exfil] " .. ply:Nick() .. " died: " .. cause)

	if ply:Alive() and not IsValid(rag) and ply:GetObserverMode() == OBS_MODE_NONE then
		ply:Kill()
	end
	FinishPlayer(ply, "KIA", { "Cause of death: " .. cause })
end

local function MissingInAction(ply)
	local prof = D.Get(ply)
	prof.last = "Missing in action: the raid timer ran out. Kit lost."
	D.Save(ply)
	if IsValid(ply.ExfilRagdoll) then ply.ExfilRagdoll:Remove() end
	ply.ExfilRagdoll = nil
	FinishPlayer(ply, "MIA", { "The raid timer ran out before you extracted." })
end

function EXFIL.CheckRaidEnd()
	if EXFIL.GetState() ~= EXFIL.STATE_RAID then return end
	for _, ply in player.Iterator() do
		if EXFIL.InRaid(ply) then return end
	end
	EXFIL.EndRaid()
end

function EXFIL.EndRaid()
	if EXFIL.GetState() ~= EXFIL.STATE_RAID then return end
	EXFIL.SetState(EXFIL.STATE_ENDING)
	PrintMessage(HUD_PRINTTALK, "[Exfil] Raid over. Back to the hideout in " .. cfg.EndScreenTime .. " seconds.")
	timer.Create("exfil_tolobby", cfg.EndScreenTime, 1, EXFIL.BackToLobby)
end

function EXFIL.BackToLobby()
	ClearMap()
	EXFIL.SetState(EXFIL.STATE_LOBBY)
	for _, ply in player.Iterator() do
		ply.ExfilRaid = nil
		ply.ExfilMed = nil
		ply.ExfilAction = nil
		ply.ExfilSaved = nil
		ply.ExfilRagdoll = nil
		ply.ExfilReady = false
		ply:SetNW2Bool("exfil_inraid", false)
		ply:UnSpectate()
		ply:Spawn()
		EXFIL.CheckSalvage(ply)
		EXFIL.SendProfile(ply)
	end
	EXFIL.BroadcastLobby()
end

function EXFIL.CheckAllReady()
	if EXFIL.GetState() ~= EXFIL.STATE_LOBBY then return end
	local any = false
	for _, ply in player.Iterator() do
		if not ply:IsBot() then
			if not ply.ExfilReady then
				timer.Remove("exfil_countdown")
				return
			end
			any = true
		end
	end
	if any and not timer.Exists("exfil_countdown") then
		PrintMessage(HUD_PRINTTALK, "[Exfil] Everyone is ready. Deploying in " .. cfg.AllReadyCountdown .. " seconds.")
		timer.Create("exfil_countdown", cfg.AllReadyCountdown, 1, EXFIL.StartRaid)
	end
end

-- ---------- per-tick ----------

local nextMed, nextViews, nextWander = 0, 0, 0

function EXFIL.Think()
	local now = CurTime()
	local state = EXFIL.GetState()
	if state ~= EXFIL.STATE_RAID then return end

	if now >= nextMed then
		local dt = 0.1 + (now - nextMed)
		nextMed = now + 0.1
		for _, ply in player.Iterator() do
			if EXFIL.InRaid(ply) and ply.ExfilMed then
				M.Tick(ply, math.min(dt, 0.5))
				if EXFIL.InRaid(ply) then M.ThinkAction(ply) end
			end
		end
	end

	if now >= nextViews then
		nextViews = now + 0.25
		local views = {}
		for _, ply in player.Iterator() do
			if ply.ExfilMed then views[ply:EntIndex()] = M.View(ply.ExfilMed) end
		end
		net.Start("exfil_medviews")
		net.WriteTable(views)
		net.Broadcast()
	end

	-- Idle raiders patrol instead of standing still.
	if now >= nextWander then
		nextWander = now + 6
		for _, npc in ipairs(ents.FindByClass(cfg.NPCClass)) do
			if npc.ExfilRaider and not IsValid(npc:GetEnemy()) and math.random() < 0.5 then
				npc:SetSchedule(SCHED_IDLE_WANDER)
			end
		end
	end

	if EXFIL.RaidTimeLeft() <= 0 then
		for _, ply in player.Iterator() do
			if EXFIL.InRaid(ply) then MissingInAction(ply) end
		end
		EXFIL.CheckRaidEnd()
	end
end
