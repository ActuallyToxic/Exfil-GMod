-- Exfil: an original extraction shooter gamemode for Garry's Mod.
DeriveGamemode("base")

GM.Name = "Exfil"
GM.Author = "Exfil team"
GM.Email = ""
GM.Website = "https://github.com/ActuallyToxic/Exfil"
GM.TeamBased = false

EXFIL = EXFIL or {}
EXFIL.STATE_LOBBY = 0
EXFIL.STATE_RAID = 1
EXFIL.STATE_ENDING = 2

include("sh_config.lua")
include("sh_items.lua")
include("sh_sandswep.lua")
include("sh_traders.lua")
include("sh_medical.lua")

function EXFIL.GetState()
	return GetGlobal2Int("exfil_state", EXFIL.STATE_LOBBY)
end

function EXFIL.RaidTimeLeft()
	return math.max(0, GetGlobal2Float("exfil_raid_end", 0) - CurTime())
end

-- True while a player is alive inside the current raid (not extracted, not dead).
function EXFIL.InRaid(ply)
	return IsValid(ply) and ply:GetNW2Bool("exfil_inraid", false)
end

function EXFIL.Meters(units)
	return units * 0.01905
end
