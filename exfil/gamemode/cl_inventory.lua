-- Inventory screen. In a raid: your guns, ammo, meds and backpack, with drop.
-- In the hideout the same key opens the stash.

local frame
local cfg = EXFIL.Config

local SLOT = 74
local GAP = 6
local COLS = 4

local typeColors = {
	weapon = Color(200, 120, 60), ammo = Color(200, 180, 60),
	med = Color(80, 170, 90), loot = Color(80, 140, 200),
}

local function Header(parent, text)
	local l = vgui.Create("DLabel", parent)
	l:Dock(TOP)
	l:DockMargin(8, 8, 8, 2)
	l:SetFont("ExfilMid")
	l:SetTextColor(color_white)
	l:SetText(text)
	l:SizeToContentsY()
	return l
end

local function Line(parent, text, col, onClick, tip)
	local b = vgui.Create("DButton", parent)
	b:Dock(TOP)
	b:DockMargin(8, 1, 8, 1)
	b:SetTall(28)
	b:SetFont("ExfilSmall")
	b:SetContentAlignment(4)
	b:SetTextInset(10, 0)
	b:SetTextColor(color_white)
	b:SetText(text)
	if tip then b:SetTooltip(tip) end
	b:SetCursor(onClick and "hand" or "arrow")
	b.DoClick = onClick or function() end
	b.Paint = function(self, w, h)
		local bg = (onClick and self:IsHovered()) and Color(60, 70, 90) or Color(38, 38, 43)
		draw.RoundedBox(4, 0, 0, w, h, bg)
		draw.RoundedBox(0, 0, 0, 4, h, col)
	end
	return b
end

local function Empty(parent, text)
	local l = vgui.Create("DLabel", parent)
	l:Dock(TOP)
	l:DockMargin(18, 2, 8, 2)
	l:SetFont("ExfilSmall")
	l:SetTextColor(Color(160, 160, 160))
	l:SetText(text)
	l:SizeToContentsY()
end

-- A string that changes whenever anything the screen shows changes.
local function Signature()
	local me = LocalPlayer()
	local parts = {}
	for _, w in ipairs(me:GetWeapons()) do
		parts[#parts + 1] = w:GetClass() .. ":" .. w:Clip1()
	end
	local active = me:GetActiveWeapon()
	parts[#parts + 1] = IsValid(active) and active:GetClass() or ""
	for _, it in pairs(EXFIL.Items) do
		if it.type == "ammo" then parts[#parts + 1] = me:GetAmmoCount(it.ammo) end
	end
	local inv = EXFIL.Inv or {}
	for _, id in ipairs(EXFIL.MedOrder) do parts[#parts + 1] = (inv.meds or {})[id] or 0 end
	for _, id in ipairs(inv.backpack or {}) do parts[#parts + 1] = id end
	return table.concat(parts, ",")
end

local function BuildLeft(parent)
	local me = LocalPlayer()
	local active = me:GetActiveWeapon()

	Header(parent, "Weapons")
	local any = false
	for _, w in ipairs(me:GetWeapons()) do
		local cls = w:GetClass()
		local it = EXFIL.Items[cls]
		local name = it and it.name or language.GetPhrase(w:GetPrintName() or cls)
		local text = name
		if w:GetMaxClip1() > 0 then
			text = string.format("%s    %d / %d", name, w:Clip1(), me:GetAmmoCount(w:GetPrimaryAmmoType()))
		end
		if IsValid(active) and active == w then text = text .. "    (in hand)" end
		local tip = it and "Kept if you extract." or "Not kept: only Exfil gear comes home."
		Line(parent, text, typeColors.weapon, function()
			input.SelectWeapon(w)
		end, tip .. "  Click to equip.")
		any = true
	end
	if not any then Empty(parent, "No weapons.") end

	Header(parent, "Ammo")
	any = false
	for _, id in ipairs(EXFIL.SortedItemIds(function(it) return it.type == "ammo" end)) do
		local it = EXFIL.Items[id]
		local rounds = me:GetAmmoCount(it.ammo)
		if rounds > 0 then
			local boxes = math.floor(rounds / it.amount + 0.5)
			Line(parent, string.format("%s    %d rounds  (about %d box%s)", it.name, rounds, boxes, boxes == 1 and "" or "es"),
				typeColors.ammo, nil, "Spare rounds, not counting what's loaded. Brought home as full boxes.")
			any = true
		end
	end
	if not any then Empty(parent, "No spare ammo.") end

	Header(parent, "Medical")
	any = false
	local meds = (EXFIL.Inv or {}).meds or {}
	for _, id in ipairs(EXFIL.MedOrder) do
		local n = meds[id] or 0
		if n > 0 then
			Line(parent, string.format("%s    x%d", EXFIL.ItemName(id), n), typeColors.med, function()
				EXFIL.CloseInventory()
				EXFIL.ToggleMedMenu()
			end, (EXFIL.Items[id].desc or "") .. "  Click to open the treatment menu.")
			any = true
		end
	end
	if not any then Empty(parent, "No medical supplies.") end
end

-- Sends the item id too, so a click on a slot the screen hasn't redrawn yet
-- can't drop a different item that has moved into it.
local function Drop(index)
	local id = ((EXFIL.Inv or {}).backpack or {})[index]
	if not id then return end
	net.Start("exfil_drop")
	net.WriteUInt(index, 8)
	net.WriteString(id)
	net.SendToServer()
end

local function UseItem(index)
	local id = ((EXFIL.Inv or {}).backpack or {})[index]
	if not id then return end
	net.Start("exfil_useitem")
	net.WriteUInt(index, 8)
	net.WriteString(id)
	net.SendToServer()
end

local useLabel = { ammo = "Load into reserve ammo", med = "Move to med pouch", weapon = "Equip (swaps with the gun you hold)" }

local function BuildBackpack(parent, info)
	local inv = EXFIL.Inv or {}
	local pack = inv.backpack or {}
	local total = 0
	for _, id in ipairs(pack) do total = total + EXFIL.SellValue(id) end

	Header(parent, string.format("Backpack  %d / %d slots", EXFIL.PackUsed(pack), cfg.BackpackSlots))

	local grid = vgui.Create("DPanel", parent)
	grid:Dock(TOP)
	grid:DockMargin(8, 4, 8, 4)
	local rows = math.ceil(cfg.BackpackSlots / COLS)
	grid:SetTall(rows * (SLOT + GAP))
	grid.Paint = nil

	-- Lay items out in order; a long gun fills 3 cells in a row.
	local cells = {}
	for index, id in ipairs(pack) do
		for part = 1, EXFIL.ItemSlots(id) do cells[#cells + 1] = { index = index, id = id, part = part } end
	end

	for i = 1, cfg.BackpackSlots do
		local cell = cells[i]
		local id = cell and cell.id
		local it = id and EXFIL.Items[id]
		local slot = vgui.Create("DButton", grid)
		slot:SetSize(SLOT, SLOT)
		slot:SetPos(((i - 1) % COLS) * (SLOT + GAP), math.floor((i - 1) / COLS) * (SLOT + GAP))
		slot:SetText("")
		slot:SetCursor(it and "hand" or "arrow")
		slot.Paint = function(self, w, h)
			local hover = it and self:IsHovered()
			draw.RoundedBox(4, 0, 0, w, h, hover and Color(60, 70, 90) or Color(32, 32, 36))
			if not it then
				surface.SetDrawColor(60, 60, 66)
				surface.DrawOutlinedRect(0, 0, w, h, 1)
				return
			end
			local col = typeColors[it.type] or color_white
			draw.RoundedBox(0, 0, h - 4, w, 4, col)
			if cell.part > 1 then return end   -- the rest of a long gun: just its colour bar
			draw.DrawText(string.Replace(it.name, " ", "\n"), "ExfilTiny", w / 2, 8, color_white, TEXT_ALIGN_CENTER)
			draw.SimpleText("$" .. EXFIL.SellValue(id), "ExfilTiny", w / 2, h - 8, Color(255, 220, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
		end
		if it then
			local index = cell.index
			slot.OnCursorEntered = function()
				local use = useLabel[it.type]
				info:SetText(string.format("%s  -  worth $%d.   %sRight-click to drop.", it.name, EXFIL.SellValue(id),
					use and ("Click to " .. string.lower(string.sub(use, 1, 1)) .. string.sub(use, 2) .. ".  ") or ""))
			end
			slot.DoClick = function()
				local menu = DermaMenu()
				if useLabel[it.type] then
					menu:AddOption(useLabel[it.type], function() UseItem(index) end):SetIcon("icon16/accept.png")
				end
				menu:AddOption("Drop " .. it.name, function() Drop(index) end):SetIcon("icon16/arrow_down.png")
				menu:Open()
			end
			slot.DoRightClick = function() Drop(index) end
		end
	end

	local sum = vgui.Create("DLabel", parent)
	sum:Dock(TOP)
	sum:DockMargin(8, 6, 8, 2)
	sum:SetFont("ExfilSmall")
	sum:SetTextColor(Color(255, 220, 120))
	sum:SetText("Backpack worth about $" .. total .. " at the traders")
	sum:SizeToContentsY()
end

local function Build()
	if not IsValid(frame) then return end
	frame.Body:Clear()

	local right = vgui.Create("DPanel", frame.Body)
	right:Dock(RIGHT)
	right:SetWide(COLS * (SLOT + GAP) + 24)
	right.Paint = nil
	BuildBackpack(right, frame.Info)

	local left = vgui.Create("DScrollPanel", frame.Body)
	left:Dock(FILL)
	BuildLeft(left)
end

function EXFIL.CloseInventory()
	if IsValid(frame) then frame:Remove() end
end

function EXFIL.InventoryOpen()
	return IsValid(frame)
end

function EXFIL.OpenInventory()
	EXFIL.CloseInventory()
	local me = LocalPlayer()
	local v = EXFIL.MyView()
	if not EXFIL.InRaid(me) or not me:Alive() or (v and not v.conscious) then return end
	EXFIL.CloseMedMenu()

	frame = vgui.Create("DFrame")
	frame:SetSize(math.min(ScrW() - 40, 820), math.min(ScrH() - 40, 560))
	frame:Center()
	frame:SetTitle("Inventory   (" .. EXFIL.KeyName("inventory") .. " to close)")
	frame:SetDeleteOnClose(true)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)  -- keep moving with WASD while it's open

	local warn = vgui.Create("DLabel", frame)
	warn:Dock(TOP)
	warn:DockMargin(8, 0, 8, 2)
	warn:SetFont("ExfilSmall")
	warn:SetTextColor(Color(255, 200, 150))
	warn:SetText("Everything here is lost if you die. Reach an extract to bring it home.")
	warn:SizeToContentsY()

	local info = vgui.Create("DLabel", frame)
	info:Dock(BOTTOM)
	info:DockMargin(8, 4, 8, 4)
	info:SetTall(24)
	info:SetFont("ExfilSmall")
	info:SetText("Hover an item for details.")
	frame.Info = info

	local close = vgui.Create("DButton", frame)
	close:Dock(BOTTOM)
	close:SetTall(30)
	close:DockMargin(8, 0, 8, 4)
	close:SetText("Close  (" .. EXFIL.KeyName("inventory") .. " or Esc)")
	close.DoClick = function() frame:Remove() end

	frame.Body = vgui.Create("DPanel", frame)
	frame.Body:Dock(FILL)
	frame.Body.Paint = nil

	local sig = Signature()
	Build()

	local nextCheck = 0
	local baseThink = frame.Think
	frame.Think = function(self)
		baseThink(self)
		local view = EXFIL.MyView()
		if not EXFIL.InRaid(me) or not me:Alive() or (view and not view.conscious) then
			self:Remove()
			return
		end
		if CurTime() < nextCheck then return end
		nextCheck = CurTime() + 0.25
		local now = Signature()
		if now ~= sig then
			sig = now
			Build()
		end
	end
end

function EXFIL.ToggleInventory()
	if IsValid(frame) then
		frame:Remove()
		return
	end
	if EXFIL.InRaid(LocalPlayer()) then
		EXFIL.OpenInventory()
	else
		net.Start("exfil_requestprofile")
		net.SendToServer()
		EXFIL.OpenMenu("Stash")
	end
end
