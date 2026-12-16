-- Scroll wheel switches between tools, in hotbar order, wrapping around at the ends. The hotbar is off
-- while dead.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local MouseController = require(script.Parent.MouseController)

local player = Players.LocalPlayer

local context = Instance.new("InputContext")
context.Name = "ToolContext"
local scrollAction = Instance.new("InputAction")
scrollAction.Name = "Scroll"
scrollAction.Type = Enum.InputActionType.Direction1D
local wheel = Instance.new("InputBinding")
wheel.Name = "WheelBinding"
wheel.KeyCode = Enum.KeyCode.MouseWheel
wheel.Parent = scrollAction
scrollAction.Parent = context
context.Parent = script

local ToolController = {}

-- Tools in the order we got them, like the hotbar. (The backpack's own order changes as tools
-- are taken out and put back.)
local order: { Tool } = {}

local function track(item: Instance)
	if item:IsA("Tool") and not table.find(order, item) then
		table.insert(order, item)
	end
end

local function watch(container: Instance)
	for _, item in container:GetChildren() do
		track(item)
	end
	container.ChildAdded:Connect(track)
end

local function ownTools(): { Tool }
	local backpack, character = player:FindFirstChildOfClass("Backpack"), player.Character
	for i = #order, 1, -1 do
		local parent = order[i].Parent
		if not parent or (parent ~= backpack and parent ~= character) then
			table.remove(order, i) -- dropped, or gone with the last life
		end
	end
	return order
end

-- Equips the tool `step` places along from the one in hand.
function ToolController.cycle(_self, step: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local tools = ownTools()
	if #tools == 0 then
		return
	end
	local held = character:FindFirstChildOfClass("Tool")
	local index = held and table.find(tools, held)
	local nextIndex = if index then (index - 1 + step) % #tools + 1 elseif step > 0 then 1 else #tools
	if tools[nextIndex] ~= held then
		humanoid:EquipTool(tools[nextIndex])
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or player.Character ~= character then
		return
	end
	local function refresh()
		if player.Character == character then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, humanoid.Health > 0)
		end
	end
	humanoid.HealthChanged:Connect(refresh)
	refresh()
end

function ToolController.start(self)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	scrollAction.StateChanged:Connect(function(amount: number)
		if amount ~= 0 and not MouseController.free then
			self:cycle(if amount < 0 then 1 else -1) -- down is the next tool, up the previous one
		end
	end)

	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child) -- a new one comes with every life
		end
	end)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
end

return ToolController
