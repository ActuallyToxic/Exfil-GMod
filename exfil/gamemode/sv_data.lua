-- Player profiles (money, stash, loadout, stats), saved in the server's sv.db.
-- On a listen server that's the host's GMod install, so the host keeps everyone's progress.

EXFIL.Data = EXFIL.Data or {}
local D = EXFIL.Data

sql.Query("CREATE TABLE IF NOT EXISTS exfil_profiles (steamid TEXT PRIMARY KEY, data TEXT)")

local function DefaultProfile()
	local cfg = EXFIL.Config
	return {
		money = cfg.StartMoney,
		stash = table.Copy(cfg.StartStash),
		loadout = table.Copy(cfg.StartLoadout),
		raids = 0,
		extracts = 0,
		kills = 0,
		last = "",
	}
end

local function Key(ply)
	if ply:IsBot() then return "bot_" .. ply:Nick() end
	return ply:SteamID64() or "local"
end

function D.Load(ply)
	local row = sql.QueryRow("SELECT data FROM exfil_profiles WHERE steamid = " .. sql.SQLStr(Key(ply)))
	local prof
	if row and row.data then prof = util.JSONToTable(row.data) end
	if not istable(prof) then prof = DefaultProfile() end
	local def = DefaultProfile()
	for k, v in pairs(def) do
		if prof[k] == nil then prof[k] = v end
	end
	prof.loadout.ammo = prof.loadout.ammo or {}
	prof.loadout.meds = prof.loadout.meds or {}
	ply.ExfilProfile = prof
	return prof
end

function D.Get(ply)
	return ply.ExfilProfile or D.Load(ply)
end

function D.Save(ply)
	if not IsValid(ply) or not ply.ExfilProfile then return end
	local json = util.TableToJSON(ply.ExfilProfile)
	sql.Query("REPLACE INTO exfil_profiles (steamid, data) VALUES (" .. sql.SQLStr(Key(ply)) .. ", " .. sql.SQLStr(json) .. ")")
end

function D.StashAdd(prof, id, n)
	if not EXFIL.Items[id] then return end
	local v = (prof.stash[id] or 0) + n
	if v <= 0 then prof.stash[id] = nil else prof.stash[id] = v end
end

function D.StashCount(prof, id)
	return prof.stash[id] or 0
end
