-- Tunables. Change these to rebalance the game.
EXFIL.Config = {
	-- Raid
	RaidMinutesCvar = "exfil_raid_minutes",   -- set in the New Game menu (default 15)
	RaidersCvar = "exfil_raiders",            -- set in the New Game menu (default 10)
	FriendlyFireCvar = "exfil_friendly_fire",
	LootCount = 70,
	ExtractCount = 3,
	ExtractTime = 8,            -- seconds standing in the zone
	ExtractRadius = 140,        -- units (about 2.7 m)
	MinExtractDistance = 2500,  -- units from the insertion point
	MinRaiderDistance = 1800,   -- raiders spawn at least this far from the squad
	EndScreenTime = 10,         -- seconds of results before going back to the hideout
	AllReadyCountdown = 5,

	-- Raiders (any NPC class works; these are built into GMod)
	NPCClass = "npc_combine_s",
	NPCWeapons = { "weapon_smg1", "weapon_smg1", "weapon_ar2", "weapon_shotgun" },
	NPCGrenades = 0,
	NPCDamageScale = 1.5,       -- damage players deal to raiders

	-- Players
	WalkSpeed = 170,
	RunSpeed = 290,
	JumpPower = 200,
	BackpackSlots = 16,
	PlayerDamageScale = 2.5,    -- converts GMod bullet damage into medical damage
	TreatReach = 140,           -- units from a patient to treat them
	MaxAmmoBoxes = 10,          -- per ammo type in a loadout
	MaxMedsPerType = 8,         -- per medical item in a loadout

	-- Economy
	StartMoney = 750,
	SellRatio = 0.5,            -- trader buys gear back at half price
	StartStash = {
		weapon_pistol = 1, weapon_smg1 = 1,
		ammo_pistol = 4, ammo_smg = 2,
		bandage = 6, tourniquet = 2, splint = 1, morphine = 2, epinephrine = 1,
	},
	StartLoadout = {
		primary = "weapon_smg1",
		secondary = "weapon_pistol",
		ammo = { ammo_pistol = 2, ammo_smg = 2 },
		meds = { bandage = 4, tourniquet = 1, splint = 1, morphine = 1, epinephrine = 1 },
	},
}

function EXFIL.RaidSeconds()
	local cv = GetConVar(EXFIL.Config.RaidMinutesCvar)
	local minutes = cv and cv:GetFloat() or 15
	if minutes <= 0 then minutes = 15 end
	return minutes * 60
end

function EXFIL.RaiderCount()
	local cv = GetConVar(EXFIL.Config.RaidersCvar)
	return math.Clamp(cv and cv:GetInt() or 10, 0, 60)
end

function EXFIL.FriendlyFire()
	local cv = GetConVar(EXFIL.Config.FriendlyFireCvar)
	return cv == nil or cv:GetBool()
end
