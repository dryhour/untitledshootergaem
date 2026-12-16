-- V frees the mouse so the cursor can move and click (the gun won't fire meanwhile);
-- V again locks it back to the centre.
local Players = game:GetService("Players")

local MouseController = { free = false }

local listeners: { (boolean) -> () } = {}
local modal: TextButton
local hint: TextLabel

function MouseController.init(self)
	local context = Instance.new("InputContext")
	context.Name = "MouseContext"
	local action = Instance.new("InputAction")
	action.Name = "FreeMouse"
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.Name = "KeyboardBinding"
	binding.KeyCode = Enum.KeyCode.V
	binding.Parent = action
	context.Parent = script
	action.Pressed:Connect(function()
		self:setFree(not self.free)
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name = "MouseHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- While a Modal button is visible, Roblox lets the cursor move even in first person.
	modal = Instance.new("TextButton")
	modal.Name = "Unlock"
	modal.Modal = true
	modal.Visible = false
	modal.Text = ""
	modal.BackgroundTransparency = 1
	modal.Size = UDim2.fromOffset(1, 1)
	modal.Parent = gui

	hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.Visible = false
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.new(0.5, 0, 0, 78) -- under the match's top bar (TopBarController)
	hint.Size = UDim2.fromOffset(300, 28)
	hint.BackgroundColor3 = Color3.new(0, 0, 0)
	hint.BackgroundTransparency = 0.45
	hint.Font = Enum.Font.GothamBold
	hint.TextSize = 14
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.Text = "MOUSE UNLOCKED  ·  V TO LOCK"
	hint.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = hint
end

function MouseController.setFree(self, free: boolean)
	if self.free == free then
		return
	end
	self.free = free
	modal.Visible = free
	hint.Visible = free
	for _, listener in listeners do
		task.spawn(listener, free)
	end
end

-- Calls `listener(free)` whenever the mouse is unlocked or locked again.
function MouseController.onChanged(_self, listener: (boolean) -> ())
	table.insert(listeners, listener)
end

return MouseController
