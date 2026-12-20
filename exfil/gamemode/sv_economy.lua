-- Buying from and selling to the traders (sh_traders.lua has the rules and prices),
-- Magpie's rotating stock, saturation recovery and the free salvage kit.

local D = EXFIL.Data
local cfg = EXFIL.Config

local function Sold(prof, tid)
	prof.sold = prof.sold or {}
	prof.sold[tid] = prof.sold[tid] or {}
	return prof.sold[tid]
end

-- Magpie restocks once per raid: a few random guns, ammo and meds, one of each.
function EXFIL.MagpieStock(prof)
	if prof.magpie and prof.magpie.raid == prof.raids then return prof.magpie.items end
	local pool = {}
	for id, it in pairs(EXFIL.Items) do
		if it.type == "weapon" or it.type == "ammo" or it.type == "med" then pool[#pool + 1] = id end
	end
	table.sort(pool)   -- pairs order isn't stable; keep the shuffle the only randomness
	table.Shuffle(pool)
	local items = {}
	for i = 1, math.min(cfg.MagpieStock, #pool) do items[pool[i]] = 1 end
	prof.magpie = { raid = prof.raids, items = items }
	return items
end

-- Returns true on success, or false and a reason.
function EXFIL.BuyFrom(ply, tid, id, n)
	local prof = D.Get(ply)
	local t = EXFIL.TraderByID[tid]
	if not t or not EXFIL.Items[id] then return false, "Unknown trader or item" end
	if t.stock then
		EXFIL.MagpieStock(prof)
		n = math.min(n, prof.magpie.items[id] or 0)
	end
	if n <= 0 or not EXFIL.TraderSells(prof, t, id) then return false, t.name .. " doesn't sell that" end
	local cost = EXFIL.BuyPrice(id) * n
	if prof.money < cost then return false, "Not enough money" end
	prof.money = prof.money - cost
	D.StashAdd(prof, id, n)
	if t.stock then prof.magpie.items[id] = prof.magpie.items[id] - n end
	return true
end

-- Sells n of an item to a trader; tid nil sells each one to whoever pays most.
-- Returns the money earned (0 if nobody would buy).
function EXFIL.SellTo(ply, tid, id, n)
	local prof = D.Get(ply)
	n = math.min(n, D.StashCount(prof, id))
	local earned = 0
	for _ = 1, n do
		local who = tid
		local offer
		if who then offer = EXFIL.Offer(prof, who, id, 1) else offer, who = EXFIL.BestOffer(prof, id) end
		if not offer or not who then break end
		D.StashAdd(prof, id, -1)
		prof.money = prof.money + offer
		local sold = Sold(prof, who)
		sold[id] = (sold[id] or 0) + 1
		earned = earned + offer
	end
	return earned
end

-- Every raid, traders forget a quarter of what you sold them.
function EXFIL.RecoverSaturation(prof)
	for tid, items in pairs(prof.sold or {}) do
		for id, n in pairs(items) do
			n = n * (1 - cfg.SaturationRecover)
			items[id] = n >= 0.05 and n or nil
		end
		if next(items) == nil then prof.sold[tid] = nil end
	end
end

-- Total worth of a profile: money plus everything in the stash at its best price.
function EXFIL.ProfileWorth(prof)
	local worth = prof.money or 0
	for id, n in pairs(prof.stash or {}) do worth = worth + EXFIL.SellValue(id) * n end
	return worth
end

-- Broke players get a free salvage kit from Magpie, once per raid, so a bad run never
-- locks anyone out of the game.
function EXFIL.CheckSalvage(ply)
	if not IsValid(ply) or ply:IsBot() then return false end
	local prof = D.Get(ply)
	if EXFIL.ProfileWorth(prof) >= cfg.SalvageWorth then return false end
	if prof.salvageRaid == prof.raids then return false end
	prof.salvageRaid = prof.raids
	local lo = { ammo = {}, meds = {} }
	for id, n in pairs(cfg.SalvageKit) do
		D.StashAdd(prof, id, n)
		local it = EXFIL.Items[id]
		if it.type == "weapon" then lo[it.slot] = id
		elseif it.type == "ammo" then lo.ammo[id] = n
		elseif it.type == "med" then lo.meds[id] = n end
	end
	prof.loadout = lo
	D.Save(ply)
	EXFIL.Notify(ply, "Magpie left you a salvage kit (pistol, ammo, bandages). It's in your loadout.")
	return true
end
