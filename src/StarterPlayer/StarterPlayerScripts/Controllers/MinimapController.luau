-- Passes what MinimapService says our side can see on to the Minimap screen, and what CoverController
-- breaks, so the map shows it. M opens the map big in the middle of the screen (and frees the mouse, to ping on
-- it with Z or a click: PingController), and M again closes it. While it is open nothing else can be done: every
-- other InputContext of ours (moving, guns, abilities, the shop...) is turned off until it closes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Minimap = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("Minimap"))
local CoverController = require(script.Parent.CoverController)
local MouseController = require(script.Parent.MouseController)

local TAP = 0.3 -- seconds: View on a controller opens the map when tapped; held, it shows the leaderboard (Leaderboard)
local KEEP = { MapContext = true, PingContext = true } -- the open map's own: M to close it, Z and clicks to ping

local player = Players.LocalPlayer
local paused: { InputContext } = {}

-- Turns off every other InputContext we have (under the player: our scripts' and the movement one; and on the
-- character), remembering which, so they come back on as they were.
local function pauseInput()
	local found = player:GetDescendants()
	local character = player.Character
	if character then
		for _, item in character:GetDescendants() do
			table.insert(found, item)
		end
	end
	for _, item in found do
		if item:IsA("InputContext") and item.Enabled and not KEEP[item.Name] then
			item.Enabled = false
			table.insert(paused, item)
		end
	end
end

local function resumeInput()
	for _, context in paused do
		if context.Parent then
			context.Enabled = true
		end
	end
	table.clear(paused)
end

local MinimapController = {}

-- Called by MinimapService.
function MinimapController.seen(_self, allies: { any }, enemies: { any }, bomb: Vector3?, abilities: { any }?, deaths: { any }?)
	Minimap.set(allies, enemies, bomb, abilities or {}, deaths or {})
end

function MinimapController.init(self)
	Networker.client.new("MinimapService", self)
	CoverController:onChanged(Minimap.cover)
end

function MinimapController.start(_self)
	local context = Instance.new("InputContext")
	context.Name = "MapContext"
	local action = Instance.new("InputAction")
	action.Name = "Map"
	Keybinds.binding("Map", action)
	action.Parent = context
	local function toggle()
		if Minimap.isOpen() then
			Minimap.setOpen(false)
		elseif Minimap.canOpen() then
			Minimap.setOpen(true)
		end
	end
	action.Pressed:Connect(toggle)
	local pad = Instance.new("InputAction")
	pad.Name = "MapTap"
	Keybinds.binding(Keybinds.Pad.Map, pad)
	pad.Parent = context
	local since = 0
	pad.Pressed:Connect(function()
		since = os.clock()
	end)
	pad.Released:Connect(function()
		if os.clock() - since < TAP then
			toggle()
		end
	end)
	context.Parent = script
	-- the mouse is freed while it is open, and goes back to how it was when it closes
	local wasFree = false
	Minimap.onOpenChanged(function(open)
		if open then
			wasFree = MouseController.free
			MouseController:setFree(true)
			pauseInput()
		else
			resumeInput()
			MouseController:setFree(wasFree)
		end
	end)
end

return MinimapController
