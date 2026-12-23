-- V frees the mouse so the cursor can move and click (the gun won't fire meanwhile);
-- V again locks it back to the centre.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local MouseHint = require(script.Parent.Parent:WaitForChild("Interface"):WaitForChild("Game"):WaitForChild("MouseHint"))

local MouseController = { free = false }

local listeners: { (boolean) -> () } = {}

function MouseController.init(self)
	local context = Instance.new("InputContext")
	context.Name = "MouseContext"
	local action = Instance.new("InputAction")
	action.Name = "FreeMouse"
	action.Parent = context
	Keybinds.binding("FreeMouse", action)
	context.Parent = script
	action.Pressed:Connect(function()
		self:setFree(not self.free)
	end)
end

function MouseController.setFree(self, free: boolean)
	if self.free == free then
		return
	end
	self.free = free
	MouseHint.set(free)
	for _, listener in listeners do
		task.spawn(listener, free)
	end
end

-- Calls `listener(free)` whenever the mouse is unlocked or locked again.
function MouseController.onChanged(_self, listener: (boolean) -> ())
	table.insert(listeners, listener)
end

return MouseController
