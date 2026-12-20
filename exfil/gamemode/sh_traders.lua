-- The hideout's traders. Each one has a job in the settlement and buys what that job needs:
-- items they want pay WantRate of their value, items they accept pay AcceptRate, and the
-- rest they refuse. Kit is sold at its `price` (about value x 1.25), so no trader ever buys
-- above what another sells for. See docs/design-economy.md.
--
-- Selling many of the same item to one trader lowers their offer (saturation); it recovers
-- a little every raid. Offers here are shared so menus show the same numbers the server pays.

local cfg = EXFIL.Config

EXFIL.CategoryNames = {
	materials = "Materials", electronics = "Electronics", medical = "Medical goods",
	chemicals = "Chemicals", gunparts = "Gun parts", valuables = "Valuables", intel = "Intel",
	weapon = "Guns", ammo = "Ammo", med = "Meds",
}

EXFIL.Traders = {
	{
		id = "sarge", name = "Sarge", job = "Quartermaster",
		blurb = "Runs the armory and the patrols. Buys what keeps the guns working, takes found guns apart for parts.",
		wants = { gunparts = true, ammo = true, intel = true },
		wantItems = { radio_parts = true },
		accepts = { weapon = true },
		sells = function(it) return it.type == "weapon" or it.type == "ammo" end,
	},
	{
		id = "doc", name = "Doc Vera", job = "Medic",
		blurb = "Runs the clinic. Pays for anything that treats the wounded, and won't touch a gun.",
		wants = { medical = true, chemicals = true, med = true },
		acceptItems = { fuel = true },
		sells = function(it) return it.type == "med" end,
	},
	{
		id = "ines", name = "Ines", job = "Engineer",
		blurb = "Keeps the power and water on, and will build out the hideout. Electronics and raw materials, always.",
		wants = { materials = true, electronics = true },
		accepts = { gunparts = true },
		sells = function() return false end,
		note = "Hideout upgrades and crafting are coming. For now she buys.",
	},
	{
		id = "magpie", name = "Magpie", job = "Broker",
		blurb = "Trades with people outside the zone. Buys anything at a poor price, pays well for valuables, "
			.. "and has a few odd things for sale each raid.",
		wants = { valuables = true },
		acceptsAll = true,
		stock = true,   -- sells only what's in the profile's Magpie stock
	},
}

EXFIL.TraderByID = {}
for _, t in ipairs(EXFIL.Traders) do EXFIL.TraderByID[t.id] = t end

function EXFIL.Value(id)
	local it = EXFIL.Items[id]
	return it and it.value or 0
end

-- Price a trader sells an item for.
function EXFIL.BuyPrice(id)
	local it = EXFIL.Items[id]
	if not it then return 0 end
	return it.price or math.ceil(it.value * 1.25 / 5) * 5
end

-- Share of an item's value a trader pays, or nil if they won't buy it.
function EXFIL.TraderRate(t, id)
	local it = EXFIL.Items[id]
	if not t or not it then return nil end
	if (t.wants and t.wants[it.cat]) or (t.wantItems and t.wantItems[id]) then return cfg.WantRate end
	if (t.accepts and t.accepts[it.cat]) or (t.acceptItems and t.acceptItems[id]) or t.acceptsAll then return cfg.AcceptRate end
	return nil
end

function EXFIL.TraderSells(prof, t, id)
	local it = EXFIL.Items[id]
	if not t or not it then return false end
	if t.stock then return ((prof.magpie or {}).items or {})[id] ~= nil and prof.magpie.items[id] > 0 end
	return t.sells(it)
end

-- How many of an item this profile has sold to a trader lately (may be fractional).
function EXFIL.SoldCount(prof, tid, id)
	return ((prof.sold or {})[tid] or {})[id] or 0
end

-- What a trader pays for the next n of an item, given what's been sold to them lately.
function EXFIL.Offer(prof, tid, id, n)
	local t = EXFIL.TraderByID[tid]
	local rate = EXFIL.TraderRate(t, id)
	if not rate then return nil end
	n = n or 1
	local base, sold, total = EXFIL.Value(id) * rate, EXFIL.SoldCount(prof, tid, id), 0
	for k = 0, n - 1 do
		local mult = math.max(cfg.SaturationFloor, 1 - cfg.SaturationStep * (sold + k))
		total = total + math.floor(base * mult)
	end
	return total
end

-- The trader paying most for the next one of an item, and what they'd pay.
function EXFIL.BestOffer(prof, id)
	local best, bestT
	for _, t in ipairs(EXFIL.Traders) do
		local o = EXFIL.Offer(prof, t.id, id, 1)
		if o and (not best or o > best) then best, bestT = o, t.id end
	end
	return best or 0, bestT
end

-- What an item is worth at its best trader, ignoring saturation (for "worth $X" displays).
function EXFIL.SellValue(id)
	local best = 0
	for _, t in ipairs(EXFIL.Traders) do
		local r = EXFIL.TraderRate(t, id)
		if r then best = math.max(best, math.floor(EXFIL.Value(id) * r)) end
	end
	return best
end

-- One line describing what a trader wants, accepts and refuses.
function EXFIL.TraderTerms(t)
	local function list(set)
		local names = {}
		for cat in pairs(set or {}) do names[#names + 1] = EXFIL.CategoryNames[cat] or cat end
		table.sort(names)
		return table.concat(names, ", ")
	end
	local wants = list(t.wants)
	for id in pairs(t.wantItems or {}) do wants = wants .. ", " .. EXFIL.ItemName(id) end
	local accepts = t.acceptsAll and "everything else" or list(t.accepts)
	for id in pairs(t.acceptItems or {}) do accepts = (accepts ~= "" and accepts .. ", " or "") .. EXFIL.ItemName(id) end
	local s = "Wants: " .. wants
	if accepts ~= "" then s = s .. "    Accepts (low price): " .. accepts end
	if not t.acceptsAll then s = s .. "    Refuses everything else" end
	return s
end
