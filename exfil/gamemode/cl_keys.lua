-- Rebindable keys. Each action's key is saved in a client convar (exfil_key_<id>),
-- so it sticks between sessions. Change them in the hideout menu's Controls tab
-- or with the exfil_keys console command.

EXFIL.Binds = {
	{ id = "hideout",   name = "Hideout menu",                   default = KEY_F1 },
	{ id = "inventory", name = "Inventory",                      default = KEY_I },
	{ id = "treat",     name = "Treatment menu",                 default = KEY_H },
	{ id = "giveup",    name = "Give up (twice, while unconscious)", default = KEY_G },
}

local cvars = {}
for _, b in ipairs(EXFIL.Binds) do
	cvars[b.id] = CreateClientConVar("exfil_key_" .. b.id, tostring(b.default), true, false, "Exfil key for: " .. b.name)
end

function EXFIL.GetKey(id)
	local cv = cvars[id]
	return cv and cv:GetInt() or KEY_NONE
end

function EXFIL.KeyName(id)
	local key = EXFIL.GetKey(id)
	if not key or key <= KEY_NONE then return "unbound" end
	local name = input.GetKeyName(key)
	return name and string.upper(name) or "unbound"
end

-- Binds `key` to `id`. If another Exfil action already uses that key, the two swap.
-- Returns the action that was swapped, if any.
function EXFIL.SetKey(id, key)
	local old = EXFIL.GetKey(id)
	local swapped
	if key > KEY_NONE then
		for _, b in ipairs(EXFIL.Binds) do
			if b.id ~= id and EXFIL.GetKey(b.id) == key then
				RunConsoleCommand("exfil_key_" .. b.id, tostring(old))
				swapped = b
			end
		end
	end
	RunConsoleCommand("exfil_key_" .. id, tostring(key))
	return swapped
end

function EXFIL.ResetKeys()
	for _, b in ipairs(EXFIL.Binds) do
		RunConsoleCommand("exfil_key_" .. b.id, tostring(b.default))
	end
end

-- ---------- actions ----------

local giveUpArmed = 0
local actions = {
	hideout = function()
		EXFIL.ToggleMenu()
	end,
	inventory = function()
		EXFIL.ToggleInventory()
	end,
	treat = function()
		EXFIL.CloseInventory()
		EXFIL.ToggleMedMenu()
	end,
	giveup = function()
		local v = EXFIL.MyView()
		if not (EXFIL.InRaid(LocalPlayer()) and v and not v.conscious and not v.dead) then return end
		if CurTime() < giveUpArmed then
			net.Start("exfil_giveup")
			net.SendToServer()
		else
			giveUpArmed = CurTime() + 3
			EXFIL.AddNote("Press " .. EXFIL.KeyName("giveup") .. " again to give up.")
		end
	end,
}

local chatting = false
hook.Add("StartChat", "exfil_keys_chat", function() chatting = true end)
hook.Add("FinishChat", "exfil_keys_chat", function() chatting = false end)

local function Typing()
	if chatting then return true end
	local f = vgui.GetKeyboardFocus()
	return IsValid(f) and f:GetClassName() == "TextEntry"
end

-- The hideout key is read in the Think hook below; swallow GMod's F1 bind so nothing else reacts to it.
hook.Add("PlayerBindPress", "exfil_binds", function(ply, bind, pressed)
	if bind == "gm_showhelp" then return true end
end)

-- Esc closes an open Exfil window instead of opening GMod's pause menu.
hook.Add("OnPauseMenuShow", "exfil_esc_closes_menus", function()
	if EXFIL.CapturingKey then
		if EXFIL.CancelKeyCapture then EXFIL.CancelKeyCapture() end
		return false
	end
	if EXFIL.MenuOpen() or EXFIL.MedMenuOpen() or EXFIL.InventoryOpen() or EXFIL.KeysOpen() then
		EXFIL.CloseMenu()
		EXFIL.CloseMedMenu()
		EXFIL.CloseInventory()
		EXFIL.CloseKeys()
		return false
	end
end)

local keyWas = {}
hook.Add("Think", "exfil_keys", function()
	local quiet = EXFIL.CapturingKey or CurTime() < (EXFIL.KeyQuietUntil or 0)
		or gui.IsGameUIVisible() or gui.IsConsoleVisible() or Typing()
	for _, b in ipairs(EXFIL.Binds) do
		local key = EXFIL.GetKey(b.id)
		if key > KEY_NONE then
			local down = input.IsKeyDown(key)
			if down and not keyWas[key] and not quiet then actions[b.id]() end
			keyWas[key] = down
		end
	end
end)

-- ---------- rebind screen ----------

-- Builds the list of actions with a button to rebind each. Used by the Controls tab
-- and the standalone window.
function EXFIL.BuildKeysPanel(parent)
	local p = vgui.Create("DPanel", parent)
	p.Paint = nil

	local head = vgui.Create("DLabel", p)
	head:Dock(TOP)
	head:DockMargin(8, 8, 8, 4)
	head:SetFont("ExfilSmall")
	head:SetWrap(true)
	head:SetAutoStretchVertical(true)
	head:SetText("Click a key, then press the new key. Click it again to cancel. "
		.. "If another Exfil action already uses that key, the two swap.")

	local status = vgui.Create("DLabel", p)
	status:Dock(BOTTOM)
	status:DockMargin(8, 4, 8, 8)
	status:SetTall(24)
	status:SetFont("ExfilSmall")
	status:SetText("")

	local bar = vgui.Create("DPanel", p)
	bar:Dock(BOTTOM)
	bar:SetTall(44)
	bar.Paint = nil
	local reset = vgui.Create("DButton", bar)
	reset:Dock(LEFT)
	reset:SetWide(200)
	reset:DockMargin(8, 6, 4, 6)
	reset:SetText("Reset all to defaults")

	local list = vgui.Create("DScrollPanel", p)
	list:Dock(FILL)
	list:DockMargin(0, 4, 0, 0)

	local keyButtons = {}
	local capturing

	local function StopCapture()
		if IsValid(capturing) then capturing:SetKeyboardInputEnabled(false) end
		if capturing then EXFIL.KeyQuietUntil = CurTime() + 0.3 end
		capturing = nil
		EXFIL.CapturingKey = nil
	end

	local function Row(text, height)
		local row = vgui.Create("DPanel", list)
		row:Dock(TOP)
		row:SetTall(height or 40)
		row:DockMargin(8, 2, 8, 2)
		row.Paint = function(_, w, h) draw.RoundedBox(4, 0, 0, w, h, Color(40, 40, 45)) end
		local name = vgui.Create("DLabel", row)
		name:Dock(LEFT)
		name:SetWide(300)
		name:DockMargin(12, 0, 0, 0)
		name:SetFont("ExfilSmall")
		name:SetTextColor(color_white)
		name:SetText(text)
		return row
	end

	for _, b in ipairs(EXFIL.Binds) do
		local row = Row(b.name)

		local clear = vgui.Create("DButton", row)
		clear:Dock(RIGHT)
		clear:SetWide(70)
		clear:DockMargin(4, 5, 6, 5)
		clear:SetText("Clear")
		clear.DoClick = function()
			StopCapture()
			EXFIL.SetKey(b.id, KEY_NONE)
			status:SetText(b.name .. " is now unbound.")
		end

		local key = vgui.Create("DButton", row)
		key:Dock(RIGHT)
		key:SetWide(160)
		key:DockMargin(4, 5, 0, 5)
		key:SetFont("ExfilSmall")
		key.Think = function(self)
			if capturing == self then
				self:SetText("press a key...")
			else
				self:SetText(EXFIL.KeyName(b.id))
			end
		end
		key.DoClick = function(self)
			if capturing == self then
				StopCapture()
				status:SetText("")
				return
			end
			StopCapture()
			capturing = self
			EXFIL.CapturingKey = b.id
			self:SetKeyboardInputEnabled(true)
			self:RequestFocus()
			status:SetText("Press the new key for " .. b.name .. ".")
		end
		key.OnKeyCodePressed = function(self, code)
			if capturing ~= self then return end
			StopCapture()
			if code == KEY_ESCAPE then
				status:SetText("")
				return
			end
			local swapped = EXFIL.SetKey(b.id, code)
			local name = string.upper(input.GetKeyName(code) or "?")
			local msg = b.name .. " is now " .. name .. "."
			if swapped then msg = msg .. " " .. swapped.name .. " took its old key." end
			local gmod = input.LookupKeyBinding(code)
			if gmod and gmod ~= "" and gmod ~= "gm_showhelp" then
				msg = msg .. "  (GMod also uses " .. name .. " for \"" .. gmod .. "\".)"
			end
			status:SetText(msg)
		end
		key.OnFocusChanged = function(self, gained)
			if not gained and capturing == self then StopCapture() end
		end
		keyButtons[b.id] = key
	end

	-- Pick-up follows GMod's own Use key.
	local useRow = Row("Pick up loot (GMod's Use key)")
	local useKey = vgui.Create("DLabel", useRow)
	useKey:Dock(RIGHT)
	useKey:SetWide(240)
	useKey:SetFont("ExfilSmall")
	useKey:SetTextColor(Color(190, 190, 190))
	useKey.Think = function(self)
		self:SetText(string.upper(input.LookupBinding("+use") or "unbound") .. "   (change in GMod's options)")
	end

	reset.DoClick = function()
		StopCapture()
		EXFIL.ResetKeys()
		status:SetText("All keys reset to defaults.")
	end

	EXFIL.CancelKeyCapture = function()
		StopCapture()
		if IsValid(status) then status:SetText("") end
	end
	p.OnRemove = StopCapture
	return p
end

local keysFrame
function EXFIL.OpenKeys()
	if IsValid(keysFrame) then keysFrame:Remove() end
	keysFrame = vgui.Create("DFrame")
	keysFrame:SetSize(math.min(ScrW() - 40, 640), 420)
	keysFrame:Center()
	keysFrame:SetTitle("EXFIL  -  Controls")
	keysFrame:SetDeleteOnClose(true)
	keysFrame:MakePopup()

	local close = vgui.Create("DButton", keysFrame)
	close:Dock(BOTTOM)
	close:SetTall(30)
	close:DockMargin(0, 4, 0, 0)
	close:SetText("Close  (Esc)")
	close.DoClick = function() keysFrame:Remove() end

	EXFIL.BuildKeysPanel(keysFrame):Dock(FILL)
end

function EXFIL.CloseKeys()
	if IsValid(keysFrame) then keysFrame:Remove() end
end

function EXFIL.KeysOpen()
	return IsValid(keysFrame)
end

concommand.Add("exfil_keys", function() EXFIL.OpenKeys() end)
