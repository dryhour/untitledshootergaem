-- A skin looked at up close, over everything: drag to turn it round, drag with the right button to move it, and scroll (or
-- pinch) to zoom (Turning); on a controller, the right stick and the bumpers. InspectPanel.show(parent, reward, small): `reward` is what CrateConfig.describe gives.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local Layers = require(script.Parent.Parent.Menu:WaitForChild("Layers"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Turning = require(script.Parent.Turning)
local WeaponView = require(script.Parent.WeaponView)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local InspectPanel = {}

local HEIGHT = 0.74 -- how much of the screen's height the weapon has

function InspectPanel.show(parent: GuiObject, reward: any, small: boolean?)
	local room = parent.AbsoluteSize
	local view = WeaponView.new(room.X / math.max(room.Y * HEIGHT, 1), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = scale(0.5, 0.5),
		Size = scale(1, HEIGHT),
	})
	view.set(reward)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local edge = if small then 16 else 44
	local back = New "Frame" { -- past the edges, under Roblox's own bar too
		Name = "Back",
		Position = scale(-0.25, -0.25),
		Size = scale(1.5, 1.5),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 1,
		ZIndex = 0,
	}
	local function line(name: string, text: string, color: Color3, size: number, y: number): TextLabel
		return Kit.text(size, { Name = name, Text = string.upper(text), TextColor3 = color, Position = offset(edge, y), Size = UDim2.new(1, -edge * 2, 0, size + 6), ZIndex = 2 })
	end
	local big, less = if small then 24 else 50, if small then 13 else 20
	local cover = New "TextButton" {
		Name = "Inspect",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = scale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = parent,
		back,
		view.frame,
		line("Title", reward.Name, Parts.White, big, edge),
		line("Weapon", if reward.Condition then `{reward.Weapon}  ·  {reward.Condition.Name}` else reward.Weapon, Kit.Soft, less, edge + big + 8),
		line("Rarity", reward.Rarity.Name, reward.Rarity.Color, less, edge + big + less + 16),
		Kit.text(if small then 10 else 15, {
			Name = "Hint",
			Text = if pad then "RIGHT STICK TO ROTATE  ·  BUMPERS TO ZOOM" elseif touch then "DRAG TO ROTATE  ·  PINCH TO ZOOM" else "DRAG TO ROTATE  ·  RIGHT-DRAG TO MOVE  ·  SCROLL TO ZOOM",
			TextColor3 = Kit.Soft,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, if small then -56 else -118),
			Size = UDim2.new(1, 0, 0, 20),
			ZIndex = 2,
		}),
	}
	local putBack = Turning.on(cover, view, nil, true)
	local layer = Layers.add(cover, function()
		cover:Destroy()
	end, "CLOSE")
	layer.stick = true

	local wide, high = if small then 120 else 220, if small then 34 else 60
	for i, words in { "RESET VIEW", "CLOSE" } do
		local button = Kit.button(words, i == 2, if small then 14 else 22)
		button.frame.AnchorPoint = Vector2.new(2 - i, 1)
		button.frame.Position = UDim2.new(0.5, if i == 1 then -7 else 7, 1, if small then -12 else -44)
		button.frame.Size = offset(wide, high)
		button.frame.ZIndex = 2
		button.frame.Parent = cover
		Button.animate(button.button)
		if i == 2 then
			layer.first = function()
				return button.button
			end
		end
		button.button.Activated:Connect(function()
			if i == 1 then
				putBack()
			else
				cover:Destroy()
			end
		end)
	end
	TweenService:Create(back, TweenInfo.new(0.15), { BackgroundTransparency = 0.04 }):Play()
end

return InspectPanel
