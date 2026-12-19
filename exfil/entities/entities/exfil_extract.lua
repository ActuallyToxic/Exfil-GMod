-- Extraction zone: stand inside for a few seconds to leave the raid with your gear.
AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Exfil Extract"
ENT.Spawnable = false
ENT.RenderGroup = RENDERGROUP_TRANSLUCENT

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "ZoneName")
end

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/props_junk/PopCan01a.mdl")
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_NONE)
		self:DrawShadow(false)
		self.Inside = {}
	end

	-- Always send to clients, so the HUD can show every extract's distance.
	function ENT:UpdateTransmitState()
		return TRANSMIT_ALWAYS
	end

	function ENT:Think()
		local cfg = EXFIL.Config
		local r2 = cfg.ExtractRadius * cfg.ExtractRadius
		local now = CurTime()
		for _, ply in player.Iterator() do
			local s = ply.ExfilMed
			local inside = EXFIL.InRaid(ply) and ply:Alive() and s and s.conscious
				and ply:GetPos():DistToSqr(self:GetPos()) <= r2
				and math.abs(ply:GetPos().z - self:GetPos().z) < 160
			if inside then
				if not self.Inside[ply] then
					self.Inside[ply] = now
					ply:SetNW2Float("exfil_extract_end", now + cfg.ExtractTime)
					ply:SetNW2String("exfil_extract_name", self:GetZoneName())
				elseif now - self.Inside[ply] >= cfg.ExtractTime then
					self.Inside[ply] = nil
					EXFIL.Extract(ply)
				end
			elseif self.Inside[ply] then
				self.Inside[ply] = nil
				ply:SetNW2Float("exfil_extract_end", 0)
			end
		end
		self:NextThink(now + 0.2)
		return true
	end
end

if CLIENT then
	local beam = Color(60, 255, 120, 50)
	local ring = Color(60, 255, 120, 220)

	function ENT:Initialize()
		local r = EXFIL.Config.ExtractRadius
		self:SetRenderBounds(Vector(-r, -r, -16), Vector(r, r, 2000))
	end

	function ENT:Draw() end

	function ENT:DrawTranslucent()
		local pos = self:GetPos()
		local r = EXFIL.Config.ExtractRadius
		render.SetColorMaterial()
		render.DrawBeam(pos, pos + Vector(0, 0, 2000), 28, 0, 1, beam)
		local prev
		for i = 0, 36 do
			local a = i / 36 * math.pi * 2
			local p = pos + Vector(math.cos(a) * r, math.sin(a) * r, 4)
			if prev then render.DrawBeam(prev, p, 5, 0, 1, ring) end
			prev = p
		end
	end
end
