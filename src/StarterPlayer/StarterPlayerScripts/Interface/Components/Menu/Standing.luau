-- An agent on the right of the screen, behind a page: their picture, their name big and faint behind it, and the dark that
-- rises from the bottom for the words over it. The agents' page and the career have one.
--   Standing.new(parent: a screen of their own, under the pages) -> { set(agent id), show(on), fit(middle, width, tall) }:
--   where its middle is, how much room there is, and how high they are, in pixels of the screen
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

function Standing.new(parent: Instance)
	local name = Kit.text(100, { Name = "Behind", TextTransparency = 0.93, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1 })
	name.FontFace = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)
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

	-- (as big as there is room for, so that it shows on both sides of them)
	local function sized()
		name.TextSize = math.min(room.Y * 0.24, room.X / math.max(#name.Text, 5) / 0.66, 200)
	end

	function standing.set(id: string)
		if id == shown then
			return
		end
		shown = id
		name.Text = string.upper(Agents.All[id].Name)
		sized()
		picture.Image = Pictures.Agents[id] or ""
		picture.ImageTransparency = 0.5
		TweenService:Create(picture, FADE, { ImageTransparency = 0 }):Play()
	end
	function standing.show(on: boolean)
		frame.Visible = on
	end
	function standing.fit(middle: number, width: number, tall: number)
		picture.Position, picture.Size = UDim2.new(0, middle, 1, 0), offset(tall * SHAPE, tall)
		dark.Size = UDim2.new(1, 0, 0, tall * 0.62)
		name.Position, name.Size = UDim2.new(0, middle, 1, -tall * 0.86), offset(width, tall * 0.3)
		room = Vector2.new(width, tall)
		sized()
	end
	return standing
end

return Standing
