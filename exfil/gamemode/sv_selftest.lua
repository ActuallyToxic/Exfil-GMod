-- Automated check of the raid loop and the medical system, using the first player.
-- Run from the server console:  exfil_selftest
-- Or at launch:                 +exfil_autotest 1   (runs 8 s after the first player spawns)
-- Results are printed as "EXFIL-TEST" lines. It modifies that player's saved profile,
-- so the test backs it up first and restores it afterwards.

local M = EXFIL.Med
CreateConVar("exfil_autotest", "0", FCVAR_NONE, "Run the Exfil self-test after the first player spawns")

local function Log(ok, what)
	print(string.format("EXFIL-TEST %s  %s", ok and "PASS" or "FAIL", what))
	return ok
end

local function Count(class)
	return #ents.FindByClass(class)
end

function EXFIL.SelfTest()
	local ply = player.GetAll()[1]
	if not IsValid(ply) then print("EXFIL-TEST FAIL  no player") return end
	print("EXFIL-TEST START  map " .. game.GetMap() .. ", navmesh areas: " .. #navmesh.GetAllNavAreas())
	local backup = table.Copy(EXFIL.Data.Get(ply))
	local fails = 0
	local function check(ok, what) if not Log(ok, what) then fails = fails + 1 end end

	-- Lobby
	check(EXFIL.GetState() == EXFIL.STATE_LOBBY, "starts in the hideout")
	EXFIL.Data.Get(ply).stash = table.Copy(EXFIL.Config.StartStash)
	EXFIL.Data.Get(ply).loadout = table.Copy(EXFIL.Config.StartLoadout)
	local smgBefore = EXFIL.Data.StashCount(EXFIL.Data.Get(ply), "weapon_smg1")

	-- Deploy
	EXFIL.StartRaid()
	check(EXFIL.GetState() == EXFIL.STATE_RAID, "raid started")
	check(EXFIL.InRaid(ply), "player is in the raid")
	check(Count("exfil_loot") >= EXFIL.Config.LootCount * 0.8, "loot spawned: " .. Count("exfil_loot"))
	check(Count("exfil_extract") == EXFIL.Config.ExtractCount, "extracts spawned: " .. Count("exfil_extract"))
	check(Count(EXFIL.Config.NPCClass) >= math.min(1, EXFIL.RaiderCount()), "raiders spawned: " .. Count(EXFIL.Config.NPCClass))
	check(ply:HasWeapon("weapon_smg1") and ply:HasWeapon("weapon_pistol"), "loadout weapons given")
	check(ply:GetAmmoCount("SMG1") > 0, "loadout ammo given: SMG1 reserve " .. ply:GetAmmoCount("SMG1"))
	check(EXFIL.Data.StashCount(EXFIL.Data.Get(ply), "weapon_smg1") == smgBefore - 1, "SMG left the stash on deploy")
	check((ply.ExfilRaid.meds.bandage or 0) == 4, "med pouch filled")

	-- Looting
	local loot = EXFIL.SpawnLoot("gold_watch", ply:GetPos() + Vector(40, 0, 0))
	EXFIL.PickUp(ply, loot)
	check(ply.ExfilRaid.backpack[1] == "gold_watch", "picked up loot into backpack")

	-- Pressing E: loot right in front of the crosshair is found and picked up.
	local front = EXFIL.SpawnLoot("circuit", ply:GetShootPos() + ply:GetAimVector() * 60 - Vector(0, 0, 12))
	local phys = IsValid(front) and front:GetPhysicsObject()
	if IsValid(phys) then phys:EnableMotion(false) end
	check(EXFIL.LootInView(ply) == front, "E key finds the loot under the crosshair")
	hook.GetTable().KeyPress.exfil_pickup(ply, IN_USE)
	check(table.HasValue(ply.ExfilRaid.backpack, "circuit") and front.ExfilTaken == true, "E key picks it up")

	-- Inventory screen: dropping a backpack item puts it back on the ground.
	local packBefore = #ply.ExfilRaid.backpack
	local lootBefore = Count("exfil_loot")
	check(EXFIL.DropFromBackpack(ply, packBefore), "dropped an item from the backpack")
	check(#ply.ExfilRaid.backpack == packBefore - 1 and Count("exfil_loot") == lootBefore + 1, "dropped item is on the ground")
	check(not EXFIL.DropFromBackpack(ply, 99), "dropping an empty slot does nothing")
	table.insert(ply.ExfilRaid.backpack, 1, "circuit")
	local packNow = #ply.ExfilRaid.backpack
	check(not EXFIL.DropFromBackpack(ply, 1, "not_this_item") and #ply.ExfilRaid.backpack == packNow,
		"a stale drop (slot holds a different item) does nothing")
	check(EXFIL.DropFromBackpack(ply, 1, "circuit"), "a drop naming the right item works")

	-- Medical: leg wound, bleeding, bandage
	local s = ply.ExfilMed
	M.Hit(ply, "l_leg", 26)
	check(M.BleedRate(s) > 0, "leg hit bleeds")
	check(#s.wounds.l_leg == 1 and s.wounds.l_leg[1].size == "large", "large wound recorded")
	M.Treat(ply, "bandage", "l_leg")
	check(#s.wounds.l_leg == 1 and s.wounds.l_leg[1].size == "medium", "one bandage turns a large wound medium")
	M.Treat(ply, "bandage", "l_leg")
	check(#s.wounds.l_leg == 0, "second bandage closes it")

	-- Fracture and splint
	s.fractured.r_leg = true
	M.ApplyEffects(ply)
	check(ply:GetRunSpeed() <= ply:GetWalkSpeed() + 0.1, "broken leg stops sprinting")
	check(ply:GetJumpPower() == 0, "broken leg stops jumping")
	check(M.Check(M.View(s), "splint", "r_leg") == "", "splint allowed on fracture")
	M.Treat(ply, "splint", "r_leg")
	check(s.splinted.r_leg, "leg splinted")

	-- Tourniquet stops arm bleeding
	M.Hit(ply, "r_arm", 20)
	M.Treat(ply, "tourniquet", "r_arm")
	check(M.BleedRate(s) == 0, "tourniquet stops limb bleeding")
	M.Treat(ply, "tourniquet", "r_arm")
	check(M.BleedRate(s) > 0, "removing tourniquet bleeds again")
	M.Treat(ply, "bandage", "r_arm")

	-- Blood loss knocks out, ragdoll appears, epinephrine wakes
	s.blood = M.BLOOD_UNCONSCIOUS - 0.1
	M.Tick(ply, 0.1)
	check(not s.conscious, "low blood knocks out")
	check(IsValid(ply.ExfilRagdoll), "unconscious body ragdoll exists")
	check(#ply:GetWeapons() == 0, "unconscious player holds no weapons")
	check(M.Check(M.View(s), "epinephrine", "torso") == "", "epinephrine allowed on unconscious")
	check(M.Treat(ply, "epinephrine", "torso") == "Epinephrine had no effect: they need blood first", "epinephrine fails without blood")
	M.Treat(ply, "blood_bag", "torso")
	s.transfusion = 0
	s.blood = 4.5
	M.Treat(ply, "epinephrine", "torso")
	check(s.conscious, "epinephrine wakes with enough blood")
	check(not IsValid(ply.ExfilRagdoll), "ragdoll removed on waking")
	check(ply:HasWeapon("weapon_smg1"), "weapons returned on waking")
	check(EXFIL.InRaid(ply), "still in raid after waking")

	-- Treatment through the timed action
	M.Hit(ply, "torso", 14)
	ply.ExfilRaid.meds.bandage = 2
	M.StartTreatment(ply, ply, "bandage", "torso")
	check(ply.ExfilAction ~= nil, "timed treatment started")
	ply.ExfilAction.finish = CurTime() - 1
	M.ThinkAction(ply)
	check(#s.wounds.torso == 0 and ply.ExfilRaid.meds.bandage == 1, "timed treatment applied and used a bandage")

	-- Extract with everything
	EXFIL.Extract(ply)
	local prof = EXFIL.Data.Get(ply)
	check(not EXFIL.InRaid(ply), "extracted player left the raid")
	check(EXFIL.Data.StashCount(prof, "gold_watch") >= 1, "looted watch is in the stash")
	check(EXFIL.Data.StashCount(prof, "weapon_smg1") == smgBefore, "SMG came home")
	check(EXFIL.GetState() == EXFIL.STATE_RAID, "raid waits a moment before ending")

	timer.Simple(1.5, function()
		check(EXFIL.GetState() == EXFIL.STATE_ENDING, "raid ends once nobody is left inside")
		-- Restore the profile and go back to the hideout.
		timer.Remove("exfil_tolobby")
		EXFIL.BackToLobby()
		ply.ExfilProfile = backup
		EXFIL.Data.Save(ply)
		EXFIL.SendProfile(ply)
		check(EXFIL.GetState() == EXFIL.STATE_LOBBY, "back in the hideout")
		print(string.format("EXFIL-TEST DONE  %d failure(s)", fails))
	end)
end

-- Creating garrysmod/data/exfil_runtest.txt runs the test again (used by scripted testing).
timer.Create("exfil_testwatch", 2, 0, function()
	-- garrysmod/data/exfil_reload.txt reloads the map (fresh start after code changes).
	if file.Exists("exfil_reload.txt", "DATA") then
		file.Delete("exfil_reload.txt")
		RunConsoleCommand("changelevel", game.GetMap())
		return
	end
	if file.Exists("exfil_runtest.txt", "DATA") then
		file.Delete("exfil_runtest.txt")
		local ok, err = pcall(EXFIL.SelfTest)
		if not ok then print("EXFIL-TEST FAIL  error: " .. tostring(err)) end
	end
end)

concommand.Add("exfil_selftest", function(ply)
	if IsValid(ply) and not EXFIL.IsHost(ply) then return end
	local ok, err = pcall(EXFIL.SelfTest)
	if not ok then print("EXFIL-TEST FAIL  error: " .. tostring(err)) end
end)

hook.Add("PlayerInitialSpawn", "exfil_autotest", function()
	-- Also triggered by an empty file garrysmod/data/exfil_autotest.txt (handy for scripted launches).
	local wanted = GetConVar("exfil_autotest"):GetBool() or file.Exists("exfil_autotest.txt", "DATA")
	if not wanted or EXFIL.AutoTestRan then return end
	EXFIL.AutoTestRan = true
	timer.Simple(8, function()
		local ok, err = pcall(EXFIL.SelfTest)
		if not ok then print("EXFIL-TEST FAIL  error: " .. tostring(err)) end
	end)
end)
