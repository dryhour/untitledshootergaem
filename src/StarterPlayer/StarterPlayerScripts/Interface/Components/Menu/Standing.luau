-- An agent on the right of the screen, behind a page: their picture, their name big behind it, and the dark that rises from
-- the bottom for the words over it. The name is in letters of their own: they grow and shrink, and the bigger they are, the
-- further they are from each other.
--   Standing.new(parent: a screen of their own, under the pages) -> { set(agent id), show(on), fit(middle, width, tall) }:
--   where its middle is, how much room there is, and how high they are, in pixels of the screen
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Agents = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Agents")) :: any
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local Kit = require(script.Parent.Kit)
local Pictures = require(script.Parent.Pictures)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local Standing = {}

local SHAPE = 480 / 640 -- of the agents' pictures
local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POINTS = 100 -- the letters' TextSize, the most there is: a UIScale makes them bigger
local LEAST, SPREAD = 0.72, 0.24 -- the smallest they get, and how far apart they are at the biggest, in their size
local BREATH = 5.5 -- seconds from big to big
local GROW = 0.9 -- and how long a new name takes to come

function Standing.new(parent: Instance)
	local name = Kit.holder("Behind", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1 })
	local letters: { { label: TextLabel, zoom: UIScale, wide: number } } = {}
	local picture = New "ImageLabel" { -- (it ends at their arms: its sides fade)
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 1),
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 2,
		New "UIGradient" { Transparency = Parts.fade(0, 1, 0.12, 0, 0.88, 0, 1, 1) },
	}
	local dark = New "Frame" {
		Name = "Dark",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Kit.Night,
		Position = scale(0, 1),
		ZIndex = 3,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 1, 0.3, 0.75, 0.7, 0.2, 1, 0.08) },
	}
	local frame = Kit.holder("Standing", { Size = scale(1, 1), ZIndex = 2, Visible = false, Parent = parent, name, picture, dark })
	local standing = { frame = frame }
	local shown = ""
	local room = Vector2.new(400, 400)

	-- The letters of the name, each as wide as it is.
	local function spell(word: string)
		for _, letter in letters do
			letter.label:Destroy()
		end
		table.clear(letters)
		for index = 1, #word do
			local zoom = New "UIScale" {}
			local label = Kit.text(POINTS, {
				Name = "Letter",
				Text = string.sub(word, index, index),
				TextTransparency = 0.42,
				TextXAlignment = Enum.TextXAlignment.Center,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = offset(POINTS * 1.4, POINTS * 1.4),
				zoom,
				New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0, 0.45, 0.1, 1, 0.75) },
				Parent = name,
			})
			label.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
			local wide = label.TextBounds.X / POINTS
			letters[index] = { label = label, zoom = zoom, wide = if wide > 0.1 then wide else 0.6 }
		end
	end

	-- `big`: 0 to 1. At 1 they are as big, and as far apart, as there is room for.
	local function sized(big: number)
		local all = 0
		for _, letter in letters do
			all += letter.wide
		end
		local most = math.min(room.X / math.max(all + SPREAD * (#letters - 1), 1), room.Y * 0.36)
		local size = most * (LEAST + (1 - LEAST) * big)
		local gap = size * SPREAD * big
		local x = -(all * size + gap * (#letters - 1)) / 2
		for _, letter in letters do
			letter.zoom.Scale = size / POINTS
			letter.label.Position = UDim2.new(0.5, x + letter.wide * size / 2, 0.5, 0)
			x += letter.wide * size + gap
		end
	end

	local moving: RBXScriptConnection? = nil
	local since = 0
	local function step(dt: number)
		since += dt
		local come = 1 - (1 - math.min(since / GROW, 1)) ^ 4
		sized(come * (0.5 + 0.5 * math.cos(math.max(since - GROW, 0) / BREATH * math.pi * 2)) - (1 - come) * 2)
	end

	function standing.set(id: string)
		if id == shown then
			return
		end
		shown = id
		spell(string.upper(Agents.All[id].Name))
		since = 0
		step(0)
		picture.Image = Pictures.Agents[id] or ""
		picture.ImageTransparency = 0.5
		TweenService:Create(picture, FADE, { ImageTransparency = 0 }):Play()
	end
	function standing.show(on: boolean)
		frame.Visible = on
		if on and not moving then
			since = 0
			moving = RunService.PreRender:Connect(step)
		elseif moving and not on then
			moving:Disconnect()
			moving = nil
		end
	end
	function standing.fit(middle: number, width: number, tall: number)
		picture.Position, picture.Size = UDim2.new(0, middle, 1, 0), offset(tall * SHAPE, tall)
		dark.Size = UDim2.new(1, 0, 0, tall * 0.62)
		name.Position, name.Size = UDim2.new(0, middle, 1, -tall * 0.8), offset(width, tall * 0.4)
		room = Vector2.new(width, tall)
		step(0)
	end
	return standing
end

return Standing
