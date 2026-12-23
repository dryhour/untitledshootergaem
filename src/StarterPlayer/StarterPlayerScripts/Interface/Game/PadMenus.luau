-- The menus on a controller: whichever is open has one of its buttons selected, so the d-pad or the stick moves
-- between them and A presses. B closes the shop and Settings, and holding the d-pad to the left opens Settings.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local MouseController = require(script.Parent.Parent.Parent:WaitForChild("Controllers"):WaitForChild("MouseController"))
local Hud = require(script.Parent.Hud)
local Settings = require(script.Parent.Settings)
local Shop = require(script.Parent.Shop)

local HOLD = 0.5 -- seconds
local EVERY = 0.2 -- between looks for something to select

local player = Players.LocalPlayer

local PadMenus = {}

local selected: Instance? = nil -- the menu we last selected something in
local freed = false -- we freed the mouse, for Settings
local nextLook = 0

-- What is open, over anything else.
local function menu(): Instance?
	if Settings.isOpen() then
		return Settings.panel()
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, name in { "ShopScreen", "AgentSelect" } do
		local screen = playerGui and playerGui:FindFirstChild(name)
		if screen and screen:IsA("ScreenGui") and screen.Enabled then
			return screen
		end
	end
	return nil
end

local function update()
	if freed and not Settings.isOpen() then
		freed = false
		MouseController:setFree(false)
	end
	if os.clock() < nextLook then
		return
	end
	nextLook = os.clock() + EVERY
	local open = if Keybinds.device() == "Pad" then menu() else nil
	local current = GuiService.SelectedObject
	if open then
		if not current or not current:IsDescendantOf(open) then
			GuiService:Select(open)
		end
		selected = open
	elseif selected then
		if current and current:IsDescendantOf(selected) then
			GuiService.SelectedObject = nil
		end
		selected = nil
	end
end

function PadMenus.start(_self)
	local context = Instance.new("InputContext")
	context.Name = "PadMenus"
	local close = Instance.new("InputAction")
	close.Name = "Close"
	Keybinds.binding(Enum.KeyCode.ButtonB, close)
	close.Parent = context
	close.Pressed:Connect(function()
		if Settings.isOpen() then
			Settings:setOpen(false)
		elseif Shop.open then
			Shop:setOpen(false)
		end
	end)
	local open = Instance.new("InputAction")
	open.Name = "Settings"
	Keybinds.binding(Enum.KeyCode.DPadLeft, open)
	open.Parent = context
	local presses = 0
	open.Pressed:Connect(function()
		presses += 1
		local this = presses
		task.delay(HOLD, function()
			if this == presses and open:GetState() and not MouseController.free and not Hud.covered then
				freed = true
				MouseController:setFree(true)
				Settings:setOpen(true)
			end
		end)
	end)
	context.Parent = script
	RunService.Heartbeat:Connect(update)
end

return PadMenus
