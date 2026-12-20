-- Sandstorm SWEPs (Workshop collection 3833232548): registers its guns as Exfil items
-- and makes joining players download the packs. Does nothing if the packs aren't installed.

EXFIL.SandstormWorkshop = {
	"3831160644",   -- Sandstorm SWEP Base
	"3831162983",   -- Assault Rifles
	"3833220510",   -- Pistols
	"3837683632",   -- Shotguns
	"3845562767",   -- LMGs
	"3853119187",   -- SMGs
}

-- class, name, slot, ammo box, price, loot weight, world model
local GUNS = {
	{ "weapon_sand_ak74", "AK-74",             "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_ak74.mdl" },
	{ "weapon_sand_akalpha", "AK Alpha",          "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_sand_akalpha.mdl" },
	{ "weapon_sand_akm", "AKM",               "primary",   "ammo_smg",       1700, 0.1, "models/weapons/sandswep/w_sand_akm.mdl" },
	{ "weapon_sand_aks74u", "AKS-74U",           "primary",   "ammo_smg",       1200, 0.1, "models/weapons/sandswep/w_sand_aks74u.mdl" },
	{ "weapon_sand_ar7090", "Beretta AR70/90",   "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_sand_ar7090.mdl" },
	{ "weapon_sand_asval", "AS VAL",            "primary",   "ammo_smg",       1200, 0.1, "models/weapons/sandswep/w_sand_asval.mdl" },
	{ "weapon_sand_auga3", "AUG A3",            "primary",   "ammo_smg",       1500, 0.1, "models/weapons/sandswep/w_sand_auga3.mdl" },
	{ "weapon_sand_f2000", "F2000",             "primary",   "ammo_smg",       1500, 0.1, "models/weapons/sandswep/w_sand_f2000.mdl" },
	{ "weapon_sand_famas", "FAMAS F1",          "primary",   "ammo_smg",       1350, 0.1, "models/weapons/sandswep/w_sand_famas.mdl" },
	{ "weapon_sand_g36k", "G36K",              "primary",   "ammo_smg",       1500, 0.1, "models/weapons/sandswep/w_sand_g36k.mdl" },
	{ "weapon_sand_galil", "Galil",             "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_sand_galil.mdl" },
	{ "weapon_sand_galil_sar", "Galil SAR",         "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_sand_galil_sar.mdl" },
	{ "weapon_sand_honeybadger", "Honey Badger",      "primary",   "ammo_smg",       1200, 0.1, "models/weapons/sandswep/w_sand_honeybadger.mdl" },
	{ "weapon_sand_l85a2", "L85A2",             "primary",   "ammo_smg",       1450, 0.1, "models/weapons/sandswep/w_sand_l85a2.mdl" },
	{ "weapon_sand_m16a2", "M16A2",             "primary",   "ammo_smg",       1800, 0.1, "models/weapons/sandswep/w_sand_m16a2.mdl" },
	{ "weapon_sand_m16a4", "M16A4",             "primary",   "ammo_smg",       1800, 0.1, "models/weapons/sandswep/w_sand_m16a4.mdl" },
	{ "weapon_sand_m4a1", "M4A1",              "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_m4a1.mdl" },
	{ "weapon_sand_mcx", "MCX SPEAR LT",      "primary",   "ammo_smg",       1450, 0.1, "models/weapons/sandswep/w_sand_mcx.mdl" },
	{ "weapon_sand_mk18", "MK18 Mod 1",        "primary",   "ammo_smg",       1600, 0.1, "models/weapons/sandswep/w_sand_mk18.mdl" },
	{ "weapon_sand_qbz03", "QBZ-03",            "primary",   "ammo_smg",       1500, 0.1, "models/weapons/sandswep/w_sand_qbz03.mdl" },
	{ "weapon_sand_qbz97", "QBZ-97",            "primary",   "ammo_smg",       1450, 0.1, "models/weapons/sandswep/w_sand_qbz97.mdl" },
	{ "weapon_sand_qts11", "QTS-11",            "primary",   "ammo_smg",       1350, 0.1, "models/weapons/sandswep/w_sand_qts11.mdl" },
	{ "weapon_sand_sg552", "SG 552",            "primary",   "ammo_smg",       1500, 0.1, "models/weapons/sandswep/w_sand_sg552.mdl" },
	{ "weapon_sand_vhs2", "VHS-2",             "primary",   "ammo_smg",       1350, 0.1, "models/weapons/sandswep/w_sand_vhs2.mdl" },
	{ "weapon_sand_browning", "Browning Hi-Power", "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_browning.mdl" },
	{ "weapon_sand_deagle", "Desert Eagle",      "secondary", "ammo_pistol",     600, 0.25, "models/weapons/sandswep/w_sand_deagle.mdl" },
	{ "weapon_sand_glock17", "Glock 17",          "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_glock17.mdl" },
	{ "weapon_sand_l106a1", "L106A1",            "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_l106a1.mdl" },
	{ "weapon_sand_m1911", "M1911",             "secondary", "ammo_pistol",     350, 0.25, "models/weapons/sandswep/w_sand_m1911.mdl" },
	{ "weapon_sand_m45a1", "M45A1",             "secondary", "ammo_pistol",     350, 0.25, "models/weapons/sandswep/w_sand_m45a1.mdl" },
	{ "weapon_sand_m9", "M9",                "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_beretta.mdl" },
	{ "weapon_sand_makarov", "Makarov",           "secondary", "ammo_pistol",     200, 0.25, "models/weapons/sandswep/w_sand_makarov.mdl" },
	{ "weapon_sand_mr73", "MR73",              "secondary", "ammo_357",        550, 0.25, "models/weapons/sandswep/w_sand_mr73.mdl" },
	{ "weapon_sand_pf940", "PF940",             "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_pf940.mdl" },
	{ "weapon_sand_tariq", "Tariq",             "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_tariq.mdl" },
	{ "weapon_sand_tk33", "TK-33",             "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_tk33.mdl" },
	{ "weapon_sand_vanta9", "Vanta 9",           "secondary", "ammo_pistol",     250, 0.25, "models/weapons/sandswep/w_sand_vanta9.mdl" },
	{ "weapon_sand_welrod", "Welrod",            "secondary", "ammo_pistol",     400, 0.25, "models/weapons/sandswep/w_sand_welrod.mdl" },
	{ "weapon_sand_ks23", "KS-23",             "primary",   "ammo_buckshot",   900, 0.15, "models/weapons/sandswep/w_sand_ks23.mdl" },
	{ "weapon_sand_ksg", "KSG",               "primary",   "ammo_buckshot",   750, 0.15, "models/weapons/sandswep/w_sand_ksg.mdl" },
	{ "weapon_sand_m26", "M26 MASS",          "primary",   "ammo_buckshot",   750, 0.15, "models/weapons/sandswep/w_sand_m26.mdl" },
	{ "weapon_sand_m870", "M870",              "primary",   "ammo_buckshot",   750, 0.15, "models/weapons/sandswep/w_sand_m870.mdl" },
	{ "weapon_sand_saiga12", "S12K",              "primary",   "ammo_buckshot",  1100, 0.15, "models/weapons/sandswep/w_sand_saiga12.mdl" },
	{ "weapon_sand_toz194", "TOZ-194",           "primary",   "ammo_buckshot",   750, 0.15, "models/weapons/sandswep/w_sand_toz194.mdl" },
	{ "weapon_sand_usas12", "USAS-12",           "primary",   "ammo_buckshot",  1100, 0.15, "models/weapons/sandswep/w_sand_usas12.mdl" },
	{ "weapon_sand_hk21", "HK21E",             "primary",   "ammo_rifle",     3200, 0.05, "models/weapons/sandswep/w_sand_hk21.mdl" },
	{ "weapon_sand_m240", "M240B",             "primary",   "ammo_rifle",     3200, 0.05, "models/weapons/sandswep/w_m240.mdl" },
	{ "weapon_sand_m249", "M249",              "primary",   "ammo_smg",       2400, 0.05, "models/weapons/w_mach_m249para.mdl" },
	{ "weapon_sand_m250", "XM250",             "primary",   "ammo_rifle",     3400, 0.05, "models/weapons/sandswep/w_sand_m250.mdl" },
	{ "weapon_sand_m60", "M60",               "primary",   "ammo_rifle",     3200, 0.05, "models/weapons/w_mach_m249para.mdl" },
	{ "weapon_sand_mg3", "MG3",               "primary",   "ammo_rifle",     3200, 0.05, "models/weapons/sandswep/w_sand_mg3.mdl" },
	{ "weapon_sand_pkm", "PKM",               "primary",   "ammo_rifle",     3400, 0.05, "models/weapons/sandswep/w_sand_pkm.mdl" },
	{ "weapon_sand_rpk", "RPK",               "primary",   "ammo_smg",       2500, 0.05, "models/weapons/w_rif_ak47.mdl" },
	{ "weapon_sand_greasegun", "M3A1 Grease Gun",   "primary",   "ammo_pistol",     800, 0.2, "models/weapons/sandswep/w_sand_greasegun.mdl" },
	{ "weapon_sand_mp40", "MP40",              "primary",   "ammo_pistol",     750, 0.2, "models/weapons/sandswep/w_sand_mp40.mdl" },
	{ "weapon_sand_mp5a2", "MP5A2",             "primary",   "ammo_pistol",     750, 0.2, "models/weapons/sandswep/w_sand_mp5a2.mdl" },
	{ "weapon_sand_mp5a5", "MP5A5",             "primary",   "ammo_pistol",     750, 0.2, "models/weapons/sandswep/w_sand_mp5a5.mdl" },
	{ "weapon_sand_mp5k", "MP5K",              "primary",   "ammo_pistol",     700, 0.2, "models/weapons/sandswep/w_sand_mp5k.mdl" },
	{ "weapon_sand_mp7", "MP7A1",             "primary",   "ammo_pistol",     600, 0.2, "models/weapons/sandswep/w_sand_mp7.mdl" },
	{ "weapon_sand_p90", "P90",               "primary",   "ammo_pistol",     600, 0.2, "models/weapons/sandswep/w_sand_p90.mdl" },
	{ "weapon_sand_sterling", "Sterling L2A3",     "primary",   "ammo_pistol",     750, 0.2, "models/weapons/sandswep/w_sand_sterling.mdl" },
	{ "weapon_sand_um45", "UMP45",             "primary",   "ammo_pistol",     850, 0.2, "models/weapons/sandswep/w_sand_um45.mdl" },
	{ "weapon_sand_uzi", "Uzi",               "primary",   "ammo_pistol",     750, 0.2, "models/weapons/sandswep/w_sand_uzi.mdl" },
	{ "weapon_sand_vector", "Vector",            "primary",   "ammo_pistol",     800, 0.2, "models/weapons/sandswep/w_sand_vector.mdl" },
}

local function Installed(class)
	return file.Exists("weapons/" .. class .. ".lua", "LUA")
end

EXFIL.SandstormLoaded = Installed("weapon_sand_base")
if not EXFIL.SandstormLoaded then return end

local count = 0
for _, g in ipairs(GUNS) do
	if Installed(g[1]) then
		EXFIL.AddWeapon(g[1], { name = g[2], slot = g[3], ammoItem = g[4], price = g[5], weight = g[6] * 0.6, model = g[7] })
		count = count + 1
	end
end
EXFIL.SandstormGuns = count

if SERVER then
	for _, id in ipairs(EXFIL.SandstormWorkshop) do
		resource.AddWorkshop(id)
	end
end
