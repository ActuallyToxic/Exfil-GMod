-- Server entry point.

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
AddCSLuaFile("sh_config.lua")
AddCSLuaFile("sh_items.lua")
AddCSLuaFile("sh_sandswep.lua")
AddCSLuaFile("sh_traders.lua")
AddCSLuaFile("sh_medical.lua")
AddCSLuaFile("cl_hud.lua")
AddCSLuaFile("cl_menu.lua")
AddCSLuaFile("cl_medmenu.lua")
AddCSLuaFile("cl_inventory.lua")
AddCSLuaFile("cl_keys.lua")

include("shared.lua")
include("sv_data.lua")
include("sv_net.lua")
include("sv_economy.lua")
include("sv_medical.lua")
include("sv_raid.lua")
include("sv_selftest.lua")

local M = EXFIL.Med
local cfg = EXFIL.Config

function GM:Initialize()
	EXFIL.SetState(EXFIL.STATE_LOBBY)
end

function GM:Think()
	EXFIL.Think()
end

-- ---------- joining and spawning ----------

function GM:PlayerInitialSpawn(ply, transition)
	EXFIL.Data.Load(ply)
	ply.ExfilReady = false
	timer.Simple(1, function()
		if not IsValid(ply) then return end
		if EXFIL.GetState() == EXFIL.STATE_LOBBY then EXFIL.CheckSalvage(ply) end
		EXFIL.SendProfile(ply)
		EXFIL.BroadcastLobby()
		if EXFIL.GetState() ~= EXFIL.STATE_LOBBY then
			EXFIL.Notify(ply, "A raid is in progress. You'll join the squad at the next deploy.")
		end
	end)
end

function GM:PlayerSpawn(ply, transition)
	player_manager.SetPlayerClass(ply, "player_default")
	self.BaseClass.PlayerSpawn(self, ply, transition)
	ply:SetWalkSpeed(cfg.WalkSpeed)
	ply:SetRunSpeed(cfg.RunSpeed)
	ply:SetJumpPower(cfg.JumpPower)
	ply:SetCrouchedWalkSpeed(0.4)
	if ply.ExfilReviving then return end
	if EXFIL.InRaid(ply) and ply.ExfilMed then M.ApplyEffects(ply) end
	-- Joined mid-raid: watch until the next deploy.
	if EXFIL.GetState() ~= EXFIL.STATE_LOBBY and not EXFIL.InRaid(ply) then
		timer.Simple(0, function()
			if IsValid(ply) and not EXFIL.InRaid(ply) and EXFIL.GetState() ~= EXFIL.STATE_LOBBY then
				ply:StripWeapons()
				ply:KillSilent()
				ply:Spectate(OBS_MODE_ROAMING)
			end
		end)
	end
end

function GM:PlayerLoadout(ply)
	if ply.ExfilReviving then return true end
	if EXFIL.InRaid(ply) and ply.ExfilRaid then
		EXFIL.GiveRaidLoadout(ply)
	end
	return true
end

function GM:PlayerDeathThink(ply)
	-- No respawning during a raid: dead is dead until the squad is back in the hideout.
	if EXFIL.GetState() ~= EXFIL.STATE_LOBBY then return false end
	return self.BaseClass.PlayerDeathThink(self, ply)
end

function GM:PlayerDisconnected(ply)
	if EXFIL.InRaid(ply) then
		if IsValid(ply.ExfilRagdoll) then ply.ExfilRagdoll:Remove() end
		local prof = EXFIL.Data.Get(ply)
		prof.last = "Left during a raid. Kit lost."
		EXFIL.Data.Save(ply)
	end
	ply:SetNW2Bool("exfil_inraid", false)
	timer.Simple(0.5, function()
		EXFIL.CheckRaidEnd()
		EXFIL.BroadcastLobby()
		EXFIL.CheckAllReady()
	end)
end

function GM:CanPlayerSuicide(ply)
	return not EXFIL.InRaid(ply)
end

function GM:PlayerNoClip(ply, desired)
	return not desired or (EXFIL.GetState() == EXFIL.STATE_LOBBY and ply:IsAdmin())
end

-- Guns only come from Exfil (loadouts and loot), never from weapons lying on the map.
function GM:PlayerCanPickupWeapon(ply, wep)
	return EXFIL.InRaid(ply) and ply.ExfilGiving == true
end

function GM:PlayerCanPickupItem(ply, item)
	return EXFIL.InRaid(ply)
end

function GM:PlayerUse(ply, ent)
	local s = ply.ExfilMed
	return not (s and not s.conscious)
end

-- The hideout menu key is handled on the client (cl_keys.lua).
function GM:ShowHelp(ply) end

-- ---------- damage ----------

function GM:ScalePlayerDamage(ply, hitgroup, dmginfo)
	-- Remember where the bullet landed; the medical system does the rest.
	ply.ExfilHitGroup = hitgroup
end

function GM:ScaleNPCDamage(npc, hitgroup, dmginfo)
	if hitgroup == HITGROUP_HEAD then dmginfo:ScaleDamage(2) end
	dmginfo:ScaleDamage(cfg.NPCDamageScale)
end

local function DamageKind(dmg)
	if dmg:IsFallDamage() then return "fall" end
	if dmg:IsExplosionDamage() then return "blast" end
	if dmg:IsBulletDamage() or dmg:IsDamageType(DMG_CLUB) or dmg:IsDamageType(DMG_SLASH) then return "hit" end
	return "other"
end

function GM:EntityTakeDamage(target, dmg)
	-- Shooting an unconscious body hurts its owner.
	if target:GetClass() == "prop_ragdoll" and IsValid(target.ExfilOwner) then
		local owner = target.ExfilOwner
		if owner.ExfilMed and not owner.ExfilMed.dead and dmg:GetDamage() > 1 then
			local parts = { "torso", "torso", "l_arm", "r_arm", "l_leg", "r_leg", "head" }
			M.Hit(owner, parts[math.random(#parts)], dmg:GetDamage() * cfg.PlayerDamageScale)
		end
		return
	end

	if not target:IsPlayer() then return end
	if not EXFIL.InRaid(target) or not target.ExfilMed or target.ExfilMed.dead then
		return true   -- no damage in the hideout
	end
	local attacker = dmg:GetAttacker()
	if IsValid(attacker) and attacker:IsPlayer() and attacker ~= target and not EXFIL.FriendlyFire() then
		return true
	end

	local amount = dmg:GetDamage() * cfg.PlayerDamageScale
	local kind = DamageKind(dmg)
	if kind == "hit" then
		local part = M.HITGROUP[target.ExfilHitGroup or HITGROUP_GENERIC] or "torso"
		target.ExfilHitGroup = nil
		M.Hit(target, part, amount)
	else
		M.HitSpread(target, kind, amount)
	end
	return true   -- the medical system replaces normal health damage
end

function GM:PlayerDeath(ply, inflictor, attacker)
	self.BaseClass.PlayerDeath(self, ply, inflictor, attacker)
	if EXFIL.InRaid(ply) then
		if ply.ExfilMed then ply.ExfilMed.dead = true end
		EXFIL.OnRaidDeath(ply, "Killed")
	end
end

-- ---------- raiders ----------

function GM:OnNPCKilled(npc, attacker, inflictor)
	self.BaseClass.OnNPCKilled(self, npc, attacker, inflictor)
	if not npc.ExfilRaider then return end
	local drops = { EXFIL.RollLoot() }
	if math.random() < 0.5 then drops[#drops + 1] = EXFIL.RollLoot() end
	-- Sometimes their own gun too (they never drop the real weapon entity).
	local gun = npc.ExfilGun
	if gun and EXFIL.Items[gun] and math.random() < EXFIL.Config.RaiderGunDrop then drops[#drops + 1] = gun end
	EXFIL.DropItems(npc:GetPos() + Vector(0, 0, 20), drops)
	if IsValid(attacker) and attacker:IsPlayer() then
		local prof = EXFIL.Data.Get(attacker)
		prof.kills = (prof.kills or 0) + 1
	end
end

-- Raiders don't drop HL2 health and armour pickups (they'd bypass the medical system).
hook.Add("OnEntityCreated", "exfil_no_hl2_pickups", function(ent)
	timer.Simple(0, function()
		if not IsValid(ent) then return end
		local cls = ent:GetClass()
		if cls == "item_healthvial" or cls == "item_healthkit" or cls == "item_battery" then
			ent:Remove()
		end
	end)
end)
