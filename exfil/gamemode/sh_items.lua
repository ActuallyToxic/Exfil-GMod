-- Every item in the game.
--   type "loot"   : goes in the backpack, sold for `value`
--   type "med"    : medical supply, `time` seconds to apply, bought for `price`
--   type "ammo"   : `amount` rounds of GMod ammo type `ammo`
--   type "weapon" : a gun; `slot` is primary or secondary, `ammoItem` the box it uses
-- `weight` is how often it spawns as raid loot (0 or missing = never).

EXFIL.Items = {}

local function add(id, t)
	t.id = id
	EXFIL.Items[id] = t
end

-- Loot
add("scrap",      { name = "Scrap Metal",   type = "loot", value = 20,  weight = 28, model = "models/props_junk/garbage_metalcan001a.mdl" })
add("wires",      { name = "Copper Wire",   type = "loot", value = 35,  weight = 18, model = "models/props_lab/tpplug.mdl" })
add("circuit",    { name = "Circuit Board", type = "loot", value = 60,  weight = 9,  model = "models/props_lab/harddrive02.mdl" })
add("battery",    { name = "Power Cell",    type = "loot", value = 90,  weight = 5,  model = "models/items/car_battery01.mdl" })
add("gold_watch", { name = "Gold Watch",    type = "loot", value = 150, weight = 3,  model = "models/props_c17/clock01.mdl" })
add("intel",      { name = "Intel Drive",   type = "loot", value = 300, weight = 1,  model = "models/props_lab/harddrive01.mdl" })

-- Medical
add("bandage",      { name = "Bandage",      type = "med", price = 15,  time = 3, weight = 12, model = "models/healthvial.mdl",
	desc = "Closes one wound. Large wounds need two." })
add("tourniquet",   { name = "Tourniquet",   type = "med", price = 40,  time = 2, weight = 4,  model = "models/healthvial.mdl",
	desc = "Stops all bleeding in a limb, but hurts. Use again to take it off (you get it back)." })
add("splint",       { name = "Splint",       type = "med", price = 35,  time = 5, weight = 4,  model = "models/healthvial.mdl",
	desc = "Stabilises a fracture: walk normally again, but no sprinting." })
add("morphine",     { name = "Morphine",     type = "med", price = 50,  time = 2, weight = 4,  model = "models/healthvial.mdl",
	desc = "Blocks most pain for 3 minutes. More than 2 doses close together knocks you out." })
add("epinephrine",  { name = "Epinephrine",  type = "med", price = 70,  time = 3, weight = 2,  model = "models/healthvial.mdl",
	desc = "Wakes an unconscious patient, if they still have enough blood." })
add("blood_bag",    { name = "Blood Bag",    type = "med", price = 90,  time = 6, weight = 2,  model = "models/items/healthkit.mdl",
	desc = "Gives back 0.5 L of blood over about 8 seconds." })
add("surgical_kit", { name = "Surgical Kit", type = "med", price = 120, time = 8, weight = 1,  model = "models/items/healthkit.mdl",
	desc = "Repairs 50 damage on one body part and heals a splinted fracture." })

-- Ammo
add("ammo_pistol",   { name = "9mm Ammo (36)",    type = "ammo", ammo = "Pistol",   amount = 36, price = 40,  weight = 8, model = "models/items/boxsrounds.mdl" })
add("ammo_357",      { name = ".357 Ammo (12)",   type = "ammo", ammo = "357",      amount = 12, price = 60,  weight = 2, model = "models/items/357ammo.mdl" })
add("ammo_smg",      { name = "SMG Ammo (90)",    type = "ammo", ammo = "SMG1",     amount = 90, price = 70,  weight = 6, model = "models/items/boxmrounds.mdl" })
add("ammo_buckshot", { name = "Buckshot (16)",    type = "ammo", ammo = "Buckshot", amount = 16, price = 60,  weight = 4, model = "models/items/boxbuckshot.mdl" })
add("ammo_rifle",    { name = "Pulse Cells (60)", type = "ammo", ammo = "AR2",      amount = 60, price = 120, weight = 3, model = "models/items/combine_rifle_cartridge01.mdl" })
add("ammo_bolt",     { name = "Bolts (6)",        type = "ammo", ammo = "XBowBolt", amount = 6,  price = 90,  weight = 1, model = "models/items/crossbowrounds.mdl" })

-- Weapons (the guns built into GMod). Add Workshop guns with EXFIL.AddWeapon below.
add("weapon_pistol",   { name = "9mm Pistol",    type = "weapon", slot = "secondary", ammoItem = "ammo_pistol",   price = 150,  weight = 3, model = "models/weapons/w_pistol.mdl" })
add("weapon_357",      { name = ".357 Revolver", type = "weapon", slot = "secondary", ammoItem = "ammo_357",      price = 450,  weight = 1, model = "models/weapons/w_357.mdl" })
add("weapon_smg1",     { name = "SMG",           type = "weapon", slot = "primary",   ammoItem = "ammo_smg",      price = 600,  weight = 2, model = "models/weapons/w_smg1.mdl" })
add("weapon_shotgun",  { name = "Pump Shotgun",  type = "weapon", slot = "primary",   ammoItem = "ammo_buckshot", price = 750,  weight = 1, model = "models/weapons/w_shotgun.mdl" })
add("weapon_crossbow", { name = "Crossbow",      type = "weapon", slot = "primary",   ammoItem = "ammo_bolt",     price = 1200, weight = 1, model = "models/weapons/w_crossbow.mdl" })
add("weapon_ar2",      { name = "Pulse Rifle",   type = "weapon", slot = "primary",   ammoItem = "ammo_rifle",    price = 1400, weight = 1, model = "models/weapons/w_irifle.mdl" })

-- Add a gun from a Workshop weapon pack (ARC9, TFA, M9K...). Everyone on the server
-- needs the pack installed. Example, in sh_config.lua or a new file:
--   EXFIL.AddWeapon("arc9_eft_ak74", { name = "AK", slot = "primary", ammoItem = "ammo_rifle",
--       price = 1600, model = "models/weapons/w_rif_ak47.mdl" })
function EXFIL.AddWeapon(class, t)
	t.type = "weapon"
	t.slot = t.slot or "primary"
	t.weight = t.weight or 0
	add(class, t)
end

EXFIL.MedOrder = { "bandage", "tourniquet", "splint", "morphine", "epinephrine", "blood_bag", "surgical_kit" }
EXFIL.TypeOrder = { weapon = 1, ammo = 2, med = 3, loot = 4 }

function EXFIL.ItemName(id)
	local it = EXFIL.Items[id]
	return it and it.name or tostring(id)
end

function EXFIL.SellValue(id)
	local it = EXFIL.Items[id]
	if not it then return 0 end
	if it.value then return it.value end
	return math.floor((it.price or 0) * EXFIL.Config.SellRatio)
end

-- Items sorted for menus: weapons, ammo, meds, loot; then by price/value.
function EXFIL.SortedItemIds(filter)
	local ids = {}
	for id, it in pairs(EXFIL.Items) do
		if not filter or filter(it) then ids[#ids + 1] = id end
	end
	table.sort(ids, function(a, b)
		local ia, ib = EXFIL.Items[a], EXFIL.Items[b]
		local ta, tb = EXFIL.TypeOrder[ia.type] or 9, EXFIL.TypeOrder[ib.type] or 9
		if ta ~= tb then return ta < tb end
		local va, vb = ia.price or ia.value or 0, ib.price or ib.value or 0
		if va ~= vb then return va < vb end
		return ia.name < ib.name
	end)
	return ids
end

function EXFIL.RollLoot()
	local total = 0
	for _, it in pairs(EXFIL.Items) do
		total = total + (it.weight or 0)
	end
	local r = math.random() * total
	for id, it in pairs(EXFIL.Items) do
		r = r - (it.weight or 0)
		if r <= 0 and (it.weight or 0) > 0 then return id end
	end
	return "scrap"
end
