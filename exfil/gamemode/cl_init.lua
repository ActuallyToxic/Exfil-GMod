-- Client entry point.

include("shared.lua")
include("cl_hud.lua")
include("cl_menu.lua")
include("cl_medmenu.lua")

EXFIL.Profile = EXFIL.Profile or nil
EXFIL.Inv = EXFIL.Inv or { backpack = {}, meds = {} }
EXFIL.MedViews = EXFIL.MedViews or {}
EXFIL.Lobby = EXFIL.Lobby or {}
EXFIL.Notes = EXFIL.Notes or {}

function EXFIL.AddNote(text)
	table.insert(EXFIL.Notes, 1, { text = text, until_ = CurTime() + 6 })
	while #EXFIL.Notes > 6 do table.remove(EXFIL.Notes) end
end

function EXFIL.MyView()
	return EXFIL.MedViews[LocalPlayer():EntIndex()]
end

net.Receive("exfil_profile", function()
	EXFIL.Profile = net.ReadTable()
	if not EXFIL.OpenedOnce and EXFIL.GetState() == EXFIL.STATE_LOBBY then
		EXFIL.OpenedOnce = true
		EXFIL.OpenMenu()
		return
	end
	EXFIL.RefreshMenu()
end)

net.Receive("exfil_inv", function()
	EXFIL.Inv = net.ReadTable()
end)

net.Receive("exfil_medviews", function()
	EXFIL.MedViews = net.ReadTable()
end)

net.Receive("exfil_notify", function()
	local text = net.ReadString()
	EXFIL.AddNote(text)
end)

net.Receive("exfil_lobby", function()
	EXFIL.Lobby = net.ReadTable()
	EXFIL.RefreshMenu("Hideout")
end)

net.Receive("exfil_action", function()
	local item, part, dur, who = net.ReadString(), net.ReadString(), net.ReadFloat(), net.ReadString()
	if dur <= 0 then
		EXFIL.Action = nil
	else
		EXFIL.Action = { item = item, part = part, dur = dur, finish = CurTime() + dur, who = who }
	end
end)

net.Receive("exfil_result", function()
	local result = net.ReadString()
	local lines = net.ReadTable()
	EXFIL.Result = { result = result, lines = lines, at = CurTime() }
	EXFIL.Action = nil
end)

-- Ask for our profile once we're fully in.
hook.Add("InitPostEntity", "exfil_request_profile", function()
	net.Start("exfil_requestprofile")
	net.SendToServer()
end)

-- Open the hideout menu automatically whenever the squad is back in the hideout.
local lastState
hook.Add("Think", "exfil_state_watch", function()
	local state = EXFIL.GetState()
	if state ~= lastState then
		if state == EXFIL.STATE_LOBBY and lastState ~= nil then
			EXFIL.Result = nil
			timer.Simple(0.5, function() EXFIL.OpenMenu() end)
		elseif state == EXFIL.STATE_RAID then
			EXFIL.CloseMenu()
			EXFIL.Result = nil
		end
		lastState = state
	end
end)

-- Keys: F1 hideout menu, H treatment menu, G (twice) give up while unconscious.
hook.Add("PlayerBindPress", "exfil_binds", function(ply, bind, pressed)
	if not pressed then return end
	if bind == "gm_showhelp" then
		EXFIL.ToggleMenu()
		return true
	end
end)

local keyWas = {}
local giveUpArmed = 0
hook.Add("Think", "exfil_keys", function()
	if gui.IsGameUIVisible() or vgui.GetKeyboardFocus() or gui.IsConsoleVisible() then return end
	local function pressed(key)
		local down = input.IsKeyDown(key)
		local was = keyWas[key]
		keyWas[key] = down
		return down and not was
	end
	if pressed(KEY_H) then EXFIL.ToggleMedMenu() end
	if pressed(KEY_G) then
		local v = EXFIL.MyView()
		if EXFIL.InRaid(LocalPlayer()) and v and not v.conscious and not v.dead then
			if CurTime() < giveUpArmed then
				net.Start("exfil_giveup")
				net.SendToServer()
			else
				giveUpArmed = CurTime() + 3
				EXFIL.AddNote("Press G again to give up.")
			end
		end
	end
end)
