-- A pickup lying in the world. Look at it and press E (use).
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Exfil Loot"
ENT.Spawnable = false

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "ItemID")
end

function ENT:GetItem()
	return EXFIL.Items[self:GetItemID()] or EXFIL.Items.scrap
end

if SERVER then
	function ENT:Initialize()
		local item = self:GetItem()
		self:SetModel(item.model or "models/props_junk/cardboard_box004a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetCollisionGroup(COLLISION_GROUP_WEAPON)
		self:SetUseType(SIMPLE_USE)
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end
	end

	function ENT:Use(activator)
		if IsValid(activator) and activator:IsPlayer() then
			EXFIL.PickUp(activator, self)
		end
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
	end
end
