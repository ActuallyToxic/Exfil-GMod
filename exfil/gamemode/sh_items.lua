-- Every item in the game.
--   `value` is what the item is worth to the settlement (V). Traders sell kit for `price`
--   (about V x 1.25) and buy at a share of V; see sh_traders.lua.
--   type "loot"   : goes in the backpack; `cat` says which trader wants it
--   type "med"    : medical supply, `time` seconds to apply
--   type "ammo"   : `amount` rounds of GMod ammo type `ammo`
--   type "weapon" : a gun; `slot` is primary or secondary, `ammoItem` the box it uses
-- `weight` is how often it spawns as raid loot (0 or missing = never).

EXFIL.Items = {}

local function add(id, t)
	t.id = id
	t.cat = t.cat or t.type
	if t.price and not t.value then t.value = math.Round(t.price / 1.25) end
	EXFIL.Items[id] = t
end

-- Loot. Each category has a trader who wants it (sh_traders.lua); most are also
-- materials for hideout upgrades later.
local function loot(id, name, cat, value, weight, model, desc)
	add(id, { name = name, type = "loot", cat = cat, value = value, weight = weight, model = model, desc = desc })
end
-- Materials: Ines keeps the generators and workshops running.
loot("scrap",        "Scrap Metal",     "materials",   40,  22,  "models/props_junk/garbage_metalcan001a.mdl", "Raw metal for repairs and building.")
loot("bolts",        "Bolts & Screws",  "materials",   30,  18,  "models/props_junk/garbage_metalcan002a.mdl", "Fasteners. Every build needs a handful.")
loot("duct_tape",    "Duct Tape",       "materials",   50,  12,  "models/props_junk/PopCan01a.mdl", "Holds the settlement together.")
loot("fuel",         "Fuel Canister",   "materials",   160, 4,   "models/props_junk/gascan001a.mdl", "Runs the generators.")
-- Electronics
loot("wires",        "Copper Wire",     "electronics", 70,  14,  "models/props_lab/tpplug.mdl", "Wiring for power and radios.")
loot("circuit",      "Circuit Board",   "electronics", 120, 8,   "models/props_lab/harddrive02.mdl", "Salvaged electronics.")
loot("battery",      "Power Cell",      "electronics", 180, 5,   "models/items/car_battery01.mdl", "Stores power for the workshop.")
loot("radio_parts",  "Radio Parts",     "electronics", 240, 3,   "models/props_lab/reciever01a.mdl", "Wanted by Ines and Sarge alike.")
-- Medical goods and chemicals: Doc Vera runs the clinic.
loot("painkillers",  "Painkillers",     "medical",     60,  9,   "models/props_lab/jar01b.mdl", "Loose pills. Doc turns them into proper doses.")
loot("antiseptic",   "Antiseptic",      "medical",     80,  7,   "models/props_junk/garbage_glassbottle001a.mdl", "Keeps wounds clean.")
loot("med_tools",    "Medical Tools",   "medical",     220, 3,   "models/props_c17/BriefCase001a.mdl", "Surgical instruments.")
loot("reagents",     "Lab Reagents",    "chemicals",   320, 1.5, "models/props_lab/jar01a.mdl", "Chemicals the clinic can't make itself.")
-- Gun parts: Sarge keeps the armory working.
loot("gun_oil",      "Gun Oil",         "gunparts",    60,  8,   "models/props_junk/garbage_plasticbottle001a.mdl", "Keeps the armory's guns running.")
loot("springs",      "Spring Set",      "gunparts",    100, 5,   "models/props_c17/TrapPropeller_Lever.mdl", "Replacement springs for weapons.")
loot("weapon_parts", "Weapon Parts",    "gunparts",    280, 2,   "models/props_c17/tools_wrench01a.mdl", "Bolts, barrels and triggers.")
-- Valuables: only Magpie pays well, and they earn no standing.
loot("gold_watch",   "Gold Watch",      "valuables",   300, 2.5, "models/props_c17/clock01.mdl", "Worth something outside the zone.")
loot("figurine",     "Silver Figurine", "valuables",   400, 1.5, "models/props_lab/huladoll.mdl", "Worth something outside the zone.")
-- Intel
loot("intel",        "Intel Drive",     "intel",       600, 1,   "models/props_lab/harddrive01.mdl", "Raider plans and maps. Sarge pays well.")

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
add("weapon_pistol",   { name = "9mm Pistol",    type = "weapon", slot = "secondary", ammoItem = "ammo_pistol",   price = 150,  weight = 2, model = "models/weapons/w_pistol.mdl" })
add("weapon_357",      { name = ".357 Revolver", type = "weapon", slot = "secondary", ammoItem = "ammo_357",      price = 450,  weight = 0.5, model = "models/weapons/w_357.mdl" })
add("weapon_smg1",     { name = "SMG",           type = "weapon", slot = "primary",   ammoItem = "ammo_smg",      price = 600,  weight = 1.5, model = "models/weapons/w_smg1.mdl" })
add("weapon_shotgun",  { name = "Pump Shotgun",  type = "weapon", slot = "primary",   ammoItem = "ammo_buckshot", price = 750,  weight = 0.6, model = "models/weapons/w_shotgun.mdl" })
add("weapon_crossbow", { name = "Crossbow",      type = "weapon", slot = "primary",   ammoItem = "ammo_bolt",     price = 1200, weight = 0.4, model = "models/weapons/w_crossbow.mdl" })
add("weapon_ar2",      { name = "Pulse Rifle",   type = "weapon", slot = "primary",   ammoItem = "ammo_rifle",    price = 1400, weight = 0.4, model = "models/weapons/w_irifle.mdl" })

-- Add a gun from a Workshop weapon pack (ARC9, TFA, M9K...). Everyone on the server
-- needs the pack installed. Example, in sh_config.lua or a new file:
--   EXFIL.AddWeapon("arc9_eft_ak74", { name = "AK", slot = "primary", ammoItem = "ammo_rifle",
--       price = 1600, model = "models/weapons/w_rif_ak47.mdl" })
function EXFIL.AddWeapon(class, t)
	t.type = "weapon"
	t.cat = "weapon"
	if t.price and not t.value then t.value = math.Round(t.price / 1.25) end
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

-- Backpack slots an item takes: long guns 3, everything else 1.
function EXFIL.ItemSlots(id)
	local it = EXFIL.Items[id]
	if it and it.type == "weapon" and it.slot == "primary" then return 3 end
	return 1
end

function EXFIL.PackUsed(pack)
	local n = 0
	for _, id in ipairs(pack or {}) do n = n + EXFIL.ItemSlots(id) end
	return n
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
		local va, vb = ia.value or 0, ib.value or 0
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
