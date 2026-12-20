-- Network messages between server and clients.

for _, name in ipairs({
	"exfil_profile", "exfil_inv", "exfil_medviews", "exfil_action", "exfil_notify",
	"exfil_lobby", "exfil_result",
	"exfil_buy", "exfil_sell", "exfil_sellloot", "exfil_loadout", "exfil_ready",
	"exfil_deploy", "exfil_treat", "exfil_giveup", "exfil_requestprofile", "exfil_drop", "exfil_useitem",
}) do
	util.AddNetworkString(name)
end

local D = EXFIL.Data
local cfg = EXFIL.Config

-- ---------- server -> client ----------

function EXFIL.Notify(ply, text)
	if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() then return end
	net.Start("exfil_notify")
	net.WriteString(text)
	net.Send(ply)
end

function EXFIL.SendProfile(ply)
	if not IsValid(ply) or ply:IsBot() then return end
	if EXFIL.MagpieStock then EXFIL.MagpieStock(D.Get(ply)) end
	net.Start("exfil_profile")
	net.WriteTable(D.Get(ply))
	net.Send(ply)
end

function EXFIL.SendInventory(ply)
	if not IsValid(ply) or ply:IsBot() then return end
	local r = ply.ExfilRaid or {}
	net.Start("exfil_inv")
	net.WriteTable({ backpack = r.backpack or {}, meds = r.meds or {} })
	net.Send(ply)
end

function EXFIL.SendResult(ply, result, lines)
	if not IsValid(ply) or ply:IsBot() then return end
	net.Start("exfil_result")
	net.WriteString(result)
	net.WriteTable(lines or {})
	net.Send(ply)
end

function EXFIL.IsHost(ply)
	return game.SinglePlayer() or ply:IsListenServerHost() or ply:IsSuperAdmin()
end

function EXFIL.BroadcastLobby()
	local list = {}
	for _, p in player.Iterator() do
		list[#list + 1] = { name = p:Nick(), ready = p.ExfilReady or false, host = EXFIL.IsHost(p) }
	end
	net.Start("exfil_lobby")
	net.WriteTable(list)
	net.Broadcast()
end

-- ---------- client -> server ----------

local function InLobby(ply)
	if EXFIL.GetState() ~= EXFIL.STATE_LOBBY then
		EXFIL.Notify(ply, "You can only do that in the hideout, between raids.")
		return false
	end
	return true
end

-- Basic flood protection.
local function Throttle(ply, key, gap)
	ply.ExfilNetTimes = ply.ExfilNetTimes or {}
	local now = CurTime()
	if (ply.ExfilNetTimes[key] or 0) > now then return true end
	ply.ExfilNetTimes[key] = now + gap
	return false
end

net.Receive("exfil_requestprofile", function(_, ply)
	if Throttle(ply, "profile", 0.5) then return end
	EXFIL.SendProfile(ply)
	EXFIL.BroadcastLobby()
end)

net.Receive("exfil_buy", function(_, ply)
	local tid, id, n = net.ReadString(), net.ReadString(), math.Clamp(net.ReadUInt(8), 1, 50)
	if Throttle(ply, "trade", 0.1) or not InLobby(ply) then return end
	local ok, why = EXFIL.BuyFrom(ply, tid, id, n)
	if not ok then EXFIL.Notify(ply, why) return end
	D.Save(ply)
	EXFIL.SendProfile(ply)
end)

-- An empty trader id sells each one to whoever pays most.
net.Receive("exfil_sell", function(_, ply)
	local tid, id, n = net.ReadString(), net.ReadString(), math.Clamp(net.ReadUInt(16), 1, 10000)
	if Throttle(ply, "trade", 0.1) or not InLobby(ply) then return end
	if tid ~= "" and not EXFIL.TraderByID[tid] then return end
	local earned = EXFIL.SellTo(ply, tid ~= "" and tid or nil, id, n)
	if earned <= 0 then EXFIL.Notify(ply, "Nobody here buys that") return end
	D.Save(ply)
	EXFIL.SendProfile(ply)
end)

net.Receive("exfil_sellloot", function(_, ply)
	if Throttle(ply, "trade", 0.3) or not InLobby(ply) then return end
	local prof = D.Get(ply)
	local earned = 0
	for id, n in pairs(table.Copy(prof.stash)) do
		local it = EXFIL.Items[id]
		if it and it.type == "loot" then earned = earned + EXFIL.SellTo(ply, nil, id, n) end
	end
	D.Save(ply)
	EXFIL.Notify(ply, "Sold loot for $" .. earned .. ", each item to whoever paid most")
	EXFIL.SendProfile(ply)
end)

net.Receive("exfil_loadout", function(_, ply)
	local lo = net.ReadTable()
	if Throttle(ply, "loadout", 0.3) or not InLobby(ply) or not istable(lo) then return end
	local prof = D.Get(ply)
	local clean = { primary = "", secondary = "", ammo = {}, meds = {} }
	for _, slot in ipairs({ "primary", "secondary" }) do
		local cls = lo[slot]
		local it = isstring(cls) and EXFIL.Items[cls]
		if it and it.type == "weapon" and it.slot == slot and D.StashCount(prof, cls) > 0 then
			clean[slot] = cls
		end
	end
	if istable(lo.ammo) then
		for id, n in pairs(lo.ammo) do
			local it = EXFIL.Items[id]
			if it and it.type == "ammo" and isnumber(n) then
				local k = math.Clamp(math.floor(n), 0, math.min(cfg.MaxAmmoBoxes, D.StashCount(prof, id)))
				if k > 0 then clean.ammo[id] = k end
			end
		end
	end
	if istable(lo.meds) then
		for id, n in pairs(lo.meds) do
			local it = EXFIL.Items[id]
			if it and it.type == "med" and isnumber(n) then
				local k = math.Clamp(math.floor(n), 0, math.min(cfg.MaxMedsPerType, D.StashCount(prof, id)))
				if k > 0 then clean.meds[id] = k end
			end
		end
	end
	prof.loadout = clean
	D.Save(ply)
	EXFIL.Notify(ply, "Loadout saved")
	EXFIL.SendProfile(ply)
end)

net.Receive("exfil_ready", function(_, ply)
	local ready = net.ReadBool()
	if Throttle(ply, "ready", 0.3) or EXFIL.GetState() ~= EXFIL.STATE_LOBBY then return end
	ply.ExfilReady = ready
	EXFIL.BroadcastLobby()
	EXFIL.CheckAllReady()
end)

net.Receive("exfil_deploy", function(_, ply)
	if Throttle(ply, "deploy", 1) or not InLobby(ply) then return end
	if not EXFIL.IsHost(ply) then
		EXFIL.Notify(ply, "Only the host can deploy the squad. Press Ready instead.")
		return
	end
	EXFIL.StartRaid()
end)

net.Receive("exfil_treat", function(_, ply)
	local target, item, part = net.ReadEntity(), net.ReadString(), net.ReadString()
	if Throttle(ply, "treat", 0.3) then return end
	EXFIL.Med.StartTreatment(ply, target, item, part)
end)

net.Receive("exfil_drop", function(_, ply)
	local index = net.ReadUInt(8)
	local id = net.ReadString()
	if Throttle(ply, "drop", 0.2) then return end
	EXFIL.DropFromBackpack(ply, index, id)
end)

-- Inventory: load an ammo box, move a med to the pouch, or equip a gun from the backpack.
net.Receive("exfil_useitem", function(_, ply)
	local index = net.ReadUInt(8)
	local id = net.ReadString()
	if Throttle(ply, "useitem", 0.25) then return end
	EXFIL.UseFromBackpack(ply, index, id)
end)

net.Receive("exfil_giveup", function(_, ply)
	if Throttle(ply, "giveup", 1) then return end
	local s = ply.ExfilMed
	if EXFIL.InRaid(ply) and s and not s.conscious and not s.dead then
		EXFIL.Med.Die(ply, "Gave up")
	end
end)
