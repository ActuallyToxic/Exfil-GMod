-- Hideout menu (F1 by default): squad and deploy, stash, trader, loadout, controls.

local frame, sheet
local cfg = EXFIL.Config

local function Send(name, fn)
	net.Start(name)
	if fn then fn() end
	net.SendToServer()
end

local function Label(parent, text, font, col)
	local l = vgui.Create("DLabel", parent)
	l:SetFont(font or "ExfilSmall")
	l:SetText(text)
	l:SetTextColor(col or color_white)
	l:SetWrap(true)
	l:SetAutoStretchVertical(true)
	l:Dock(TOP)
	l:DockMargin(8, 4, 8, 4)
	return l
end

local function Button(parent, text, onClick)
	local b = vgui.Create("DButton", parent)
	b:SetText(text)
	b:SetTall(32)
	b:Dock(TOP)
	b:DockMargin(8, 4, 8, 4)
	b.DoClick = onClick
	return b
end

local function TypeName(t)
	return ({ weapon = "Weapon", ammo = "Ammo", med = "Medical", loot = "Loot" })[t] or t
end

-- ---------- tabs ----------

local function BuildHideout(parent)
	local prof = EXFIL.Profile or {}
	local p = vgui.Create("DPanel", parent)
	p.Paint = nil

	local left = vgui.Create("DPanel", p)
	left:Dock(LEFT)
	left:SetWide(420)
	left.Paint = nil

	Label(left, "Money: $" .. (prof.money or 0), "ExfilMid", Color(255, 220, 120))
	Label(left, string.format("Raids: %d    Extracted: %d    Raider kills: %d", prof.raids or 0, prof.extracts or 0, prof.kills or 0))
	if prof.last and prof.last ~= "" then
		Label(left, "Last raid: " .. prof.last, "ExfilSmall", Color(255, 200, 150))
	end
	Label(left, "How it works", "ExfilMid")
	Label(left, "Pick your gear in Loadout. Everything you take into a raid is at risk: die and it's gone. "
		.. "Reach a green extract beam to bring it all home, plus whatever you looted. Sell loot to the trader, buy better gear, repeat.")
	Label(left, "Controls", "ExfilMid")
	local use = string.upper(input.LookupBinding("+use") or "E")
	Label(left, use .. "  pick up loot      " .. EXFIL.KeyName("inventory") .. "  inventory\n"
		.. EXFIL.KeyName("treat") .. "  treatment menu (look at a squadmate to treat them)\n"
		.. EXFIL.KeyName("hideout") .. "  this menu      " .. EXFIL.KeyName("giveup") .. " twice  give up while unconscious\n"
		.. "Change keys in the Controls tab.")

	local right = vgui.Create("DPanel", p)
	right:Dock(FILL)
	right.Paint = nil
	Label(right, "Squad", "ExfilMid")
	local list = vgui.Create("DListView", right)
	list:Dock(TOP)
	list:DockMargin(8, 4, 8, 4)
	list:SetTall(180)
	list:AddColumn("Player")
	list:AddColumn("Status"):SetFixedWidth(120)
	local meReady = false
	for _, entry in ipairs(EXFIL.Lobby or {}) do
		list:AddLine(entry.name .. (entry.host and "  (host)" or ""), entry.ready and "READY" or "not ready")
		if entry.name == LocalPlayer():Nick() then meReady = entry.ready end
	end

	local state = EXFIL.GetState()
	if state == EXFIL.STATE_LOBBY then
		Button(right, meReady and "Not ready" or "Ready (deploys when everyone is ready)", function()
			Send("exfil_ready", function() net.WriteBool(not meReady) end)
		end)
		if game.SinglePlayer() or LocalPlayer():IsListenServerHost() or LocalPlayer():IsSuperAdmin() then
			local d = Button(right, "DEPLOY SQUAD NOW", function()
				Send("exfil_deploy")
				EXFIL.CloseMenu()
			end)
			d:SetTall(44)
		end
	else
		Label(right, "A raid is in progress.", "ExfilSmall", Color(255, 180, 120))
	end
	Label(right, "Friends join through your Steam friends list (right-click > Join Game) once you start a "
		.. "Multiplayer game from GMod's main menu.", "ExfilTiny", Color(190, 190, 190))
	return p
end

local function BuildStash(parent)
	local prof = EXFIL.Profile or { stash = {} }
	local p = vgui.Create("DPanel", parent)
	p.Paint = nil

	local list = vgui.Create("DListView", p)
	list:Dock(FILL)
	list:DockMargin(8, 8, 8, 8)
	list:SetMultiSelect(false)
	list:AddColumn("Item")
	list:AddColumn("Type"):SetFixedWidth(90)
	list:AddColumn("Count"):SetFixedWidth(60)
	list:AddColumn("Sells for (each)"):SetFixedWidth(120)
	local total = 0
	for _, id in ipairs(EXFIL.SortedItemIds(function(it) return (prof.stash[it.id] or 0) > 0 end)) do
		local it = EXFIL.Items[id]
		local line = list:AddLine(it.name, TypeName(it.type), prof.stash[id], "$" .. EXFIL.SellValue(id))
		line.ItemID = id
		if it.type == "loot" then total = total + EXFIL.SellValue(id) * prof.stash[id] end
	end

	local bar = vgui.Create("DPanel", p)
	bar:Dock(BOTTOM)
	bar:SetTall(44)
	bar.Paint = nil
	local function Selected()
		local _, line = list:GetSelectedLine()
		return line and line.ItemID
	end
	local b1 = vgui.Create("DButton", bar)
	b1:Dock(LEFT) b1:SetWide(150) b1:DockMargin(8, 6, 4, 6)
	b1:SetText("Sell 1")
	b1.DoClick = function()
		local id = Selected()
		if id then Send("exfil_sell", function() net.WriteString(id) net.WriteUInt(1, 16) end) end
	end
	local b2 = vgui.Create("DButton", bar)
	b2:Dock(LEFT) b2:SetWide(150) b2:DockMargin(4, 6, 4, 6)
	b2:SetText("Sell all of these")
	b2.DoClick = function()
		local id = Selected()
		if id then Send("exfil_sell", function() net.WriteString(id) net.WriteUInt(prof.stash[id] or 0, 16) end) end
	end
	local b3 = vgui.Create("DButton", bar)
	b3:Dock(RIGHT) b3:SetWide(220) b3:DockMargin(4, 6, 8, 6)
	b3:SetText("Sell all loot (+$" .. total .. ")")
	b3:SetEnabled(total > 0)
	b3.DoClick = function() Send("exfil_sellloot") end
	return p
end

local function BuildTrader(parent)
	local prof = EXFIL.Profile or { stash = {}, money = 0 }
	local p = vgui.Create("DPanel", parent)
	p.Paint = nil

	local desc = vgui.Create("DLabel", p)
	desc:Dock(BOTTOM)
	desc:DockMargin(10, 0, 10, 0)
	desc:SetTall(40)
	desc:SetWrap(true)
	desc:SetFont("ExfilSmall")
	desc:SetText("Money: $" .. (prof.money or 0) .. "    Select an item to see what it does.")

	local bar = vgui.Create("DPanel", p)
	bar:Dock(BOTTOM)
	bar:SetTall(44)
	bar.Paint = nil

	local list = vgui.Create("DListView", p)
	list:Dock(FILL)
	list:DockMargin(8, 8, 8, 8)
	list:SetMultiSelect(false)
	list:AddColumn("Item")
	list:AddColumn("Type"):SetFixedWidth(90)
	list:AddColumn("Price"):SetFixedWidth(80)
	list:AddColumn("You own"):SetFixedWidth(70)
	for _, id in ipairs(EXFIL.SortedItemIds(function(it) return it.price ~= nil end)) do
		local it = EXFIL.Items[id]
		local line = list:AddLine(it.name, TypeName(it.type), "$" .. it.price, prof.stash[id] or 0)
		line.ItemID = id
	end
	list.OnRowSelected = function(_, _, line)
		local it = EXFIL.Items[line.ItemID]
		local extra = it.desc or ""
		if it.type == "weapon" then extra = "Slot: " .. it.slot .. ". Uses " .. EXFIL.ItemName(it.ammoItem) .. "." end
		if it.type == "ammo" then extra = it.amount .. " rounds per box." end
		desc:SetText("Money: $" .. (prof.money or 0) .. "    " .. extra)
	end

	local function Buy(n)
		local _, line = list:GetSelectedLine()
		if line then Send("exfil_buy", function() net.WriteString(line.ItemID) net.WriteUInt(n, 8) end) end
	end
	local b1 = vgui.Create("DButton", bar)
	b1:Dock(LEFT) b1:SetWide(150) b1:DockMargin(8, 6, 4, 6)
	b1:SetText("Buy 1")
	b1.DoClick = function() Buy(1) end
	local b5 = vgui.Create("DButton", bar)
	b5:Dock(LEFT) b5:SetWide(150) b5:DockMargin(4, 6, 4, 6)
	b5:SetText("Buy 5")
	b5.DoClick = function() Buy(5) end
	return p
end

local function BuildLoadout(parent)
	local prof = EXFIL.Profile or { stash = {}, loadout = {} }
	local lo = table.Copy(prof.loadout or {})
	lo.ammo = lo.ammo or {}
	lo.meds = lo.meds or {}

	local p = vgui.Create("DPanel", parent)
	p.Paint = nil
	local scroll = vgui.Create("DScrollPanel", p)
	scroll:Dock(FILL)

	Label(scroll, "Everything here comes out of your stash when you deploy, and is lost if you die.", "ExfilSmall", Color(255, 200, 150))

	local function WeaponPicker(slot, title)
		Label(scroll, title, "ExfilMid")
		local combo = vgui.Create("DComboBox", scroll)
		combo:Dock(TOP)
		combo:DockMargin(8, 2, 8, 6)
		combo:SetTall(28)
		combo:AddChoice("(none)", "", lo[slot] == nil or lo[slot] == "")
		for _, id in ipairs(EXFIL.SortedItemIds(function(it) return it.type == "weapon" and it.slot == slot and (prof.stash[it.id] or 0) > 0 end)) do
			combo:AddChoice(EXFIL.ItemName(id) .. "  (own " .. prof.stash[id] .. ")", id, lo[slot] == id)
		end
		combo.OnSelect = function(_, _, _, data) lo[slot] = data end
	end
	WeaponPicker("primary", "Primary weapon")
	WeaponPicker("secondary", "Secondary weapon")

	local function Sliders(kind, title, maxPer, store)
		Label(scroll, title, "ExfilMid")
		local any = false
		for _, id in ipairs(EXFIL.SortedItemIds(function(it) return it.type == kind and (prof.stash[it.id] or 0) > 0 end)) do
			any = true
			local s = vgui.Create("DNumSlider", scroll)
			s:Dock(TOP)
			s:DockMargin(8, 0, 8, 0)
			s:SetText(EXFIL.ItemName(id))
			s:SetMin(0)
			s:SetMax(math.min(maxPer, prof.stash[id]))
			s:SetDecimals(0)
			s:SetValue(math.min(store[id] or 0, prof.stash[id]))
			s.OnValueChanged = function(_, v) store[id] = math.Round(v) end
		end
		if not any then Label(scroll, "You don't own any. Buy some from the trader.", "ExfilSmall", Color(180, 180, 180)) end
	end
	Sliders("ammo", "Ammo boxes", cfg.MaxAmmoBoxes, lo.ammo)
	Sliders("med", "Medical supplies", cfg.MaxMedsPerType, lo.meds)

	local save = vgui.Create("DButton", p)
	save:Dock(BOTTOM)
	save:SetTall(40)
	save:DockMargin(8, 6, 8, 8)
	save:SetText("SAVE LOADOUT")
	save.DoClick = function()
		Send("exfil_loadout", function() net.WriteTable(lo) end)
	end
	return p
end

-- ---------- open / close ----------

function EXFIL.OpenMenu(tab)
	if IsValid(frame) then frame:Remove() end
	frame = vgui.Create("DFrame")
	frame:SetSize(math.min(ScrW() - 40, 1000), math.min(ScrH() - 40, 660))
	frame:Center()
	frame:SetTitle("EXFIL  -  Hideout")
	frame:SetDeleteOnClose(true)
	frame:MakePopup()

	local close = vgui.Create("DButton", frame)
	close:Dock(BOTTOM)
	close:SetTall(34)
	close:DockMargin(0, 6, 0, 0)
	close:SetText("Close  (" .. EXFIL.KeyName("hideout") .. " or Esc)")
	close.DoClick = function() EXFIL.CloseMenu() end

	sheet = vgui.Create("DPropertySheet", frame)
	sheet:Dock(FILL)
	sheet:AddSheet("Hideout", BuildHideout(sheet), "icon16/house.png")
	sheet:AddSheet("Loadout", BuildLoadout(sheet), "icon16/bomb.png")
	sheet:AddSheet("Trader", BuildTrader(sheet), "icon16/money.png")
	sheet:AddSheet("Stash", BuildStash(sheet), "icon16/box.png")
	sheet:AddSheet("Controls", EXFIL.BuildKeysPanel(sheet), "icon16/keyboard.png")
	if tab then sheet:SwitchToName(tab) end
end

function EXFIL.CloseMenu()
	if IsValid(frame) then frame:Remove() end
end

function EXFIL.MenuOpen()
	return IsValid(frame)
end

function EXFIL.ToggleMenu()
	if IsValid(frame) then
		frame:Remove()
	else
		net.Start("exfil_requestprofile")
		net.SendToServer()
		EXFIL.OpenMenu()
	end
end

-- Rebuild in place when the profile or squad changes, keeping the open tab.
-- `onlyTab` limits the rebuild to when that tab is showing (so a squadmate
-- pressing Ready doesn't wipe the loadout you're editing).
function EXFIL.RefreshMenu(onlyTab)
	if not IsValid(frame) or not IsValid(sheet) then return end
	local active = sheet:GetActiveTab()
	local name = IsValid(active) and active:GetText() or nil
	if onlyTab and name ~= onlyTab then return end
	EXFIL.OpenMenu(name)
end
