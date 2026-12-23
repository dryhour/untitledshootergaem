-- The two abilities and the gadget, as diamonds at the bottom of the screen: E in the middle, Q and the gadget at its
-- sides. Each has its picture, its key, and how long until it is ready again.
--   bar.Q, bar.E, bar.Gadget: box.set(state), nil hides it.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)

local scale = UDim2.fromScale
local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HELD = 1.12 -- how big one in hand is, times its normal size
local REFUSED = Color3.fromRGB(255, 120, 105)

export type State = {
	item: string, -- see ItemIcons
	name: string,
	key: string,
	ready: boolean,
	note: string?, -- under the picture: the seconds left
	held: boolean?,
	refused: boolean?, -- just pressed while it couldn't be used
}

local AbilityBar = {}

type Look = {
	position: UDim2,
	size: number,
	color: Color3,
	transparency: number,
	stroke: number,
	rotation: number,
	strokeFade: NumberSequence,
	fade: NumberSequence,
	icon: UDim2,
	iconScale: number,
	key: UDim2,
}

local function words(name: string, position: UDim2): TextLabel
	return New "TextLabel" {
		Name = name,
		Text = "",
		FontFace = Parts.Bold,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = scale(0.9248, 0.4487),
		Parts.scale(0.68),
		Parts.padding(0.1, 0.1, 0.2, 0),
		New "UIGradient" { Offset = Vector2.new(0, 0.2), Rotation = 84, Transparency = Parts.fade(0, 0, 1, 1) },
	}
end

local function box(name: string, look: Look)
	local icon = ItemIcon.new(look.icon, look.iconScale, 0)
	local key = words("Keybind", look.key)
	local note = words("Cooldown", scale(0.5, 0.8748))
	local pop = Parts.scale()
	local stroke = Parts.outline(look.stroke, { New "UIGradient" { Rotation = look.rotation, Transparency = look.strokeFade } })
	local frame: Frame = New "Frame" {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = look.position,
		Size = scale(look.size, look.size),
		Visible = false,
		New "Frame" {
			Name = "Box",
			BackgroundColor3 = look.color,
			BackgroundTransparency = look.transparency,
			Rotation = 45,
			Size = scale(1, 1),
			Parts.aspect(),
			stroke,
			New "UIGradient" { Rotation = look.rotation, Transparency = look.fade },
		},
		Parts.aspect(),
		icon,
		key,
		note,
		pop,
	}
	local item: string? = nil
	local held = false
	local function set(state: State?)
		frame.Visible = state ~= nil
		if not state then
			return
		end
		if item ~= state.item then
			item = state.item
			icon.set(state.item, state.name)
		end
		icon.fade(if state.ready then 0 else 0.65)
		key.Text = if Keybinds.device() == "Touch" then "" else Keybinds.hint(state.key) -- (there it is tapped itself)
		key.TextTransparency = if state.ready then 0 else 0.5
		note.Visible = state.note ~= nil
		note.Text = state.note or ""
		stroke.Color = if state.refused then REFUSED else Parts.White
		if held ~= (state.held == true) then
			held = state.held == true
			TweenService:Create(pop, FADE, { Scale = if held then HELD else 1 }):Play()
		end
	end
	return { frame = frame, set = set }
end

function AbilityBar.new()
	local e = box("SignatureAbility", {
		position = scale(0.5, 0.5),
		size = 0.6,
		color = Parts.Black,
		transparency = 0.85,
		stroke = 0.046,
		rotation = -318,
		strokeFade = Parts.fade(0, 0, 0.4912, 0, 0.6352, 1, 1, 1),
		fade = Parts.fade(0, 0, 0.5951, 0, 0.8518, 1, 1, 1),
		icon = scale(0.5, 0.5),
		iconScale = 1,
		key = scale(0.4935, 1.294),
		-- (the icon in the middle of the diamond, so it stays inside it)
	})
	local q = box("SideAbility", {
		position = scale(0.25, 0.825),
		size = 0.4,
		color = Color3.fromRGB(49, 49, 49),
		transparency = 0.55,
		stroke = 0.06,
		rotation = -15,
		strokeFade = Parts.fade(0, 0, 0.6352, 1, 1, 1),
		fade = Parts.fade(0, 0, 0.1948, 0, 1, 1),
		icon = scale(0.5, 0.5),
		iconScale = 1,
		key = scale(-0.022, 1.051),
	})
	local gadget = box("Gadget", {
		position = scale(0.75, 0.825),
		size = 0.4,
		color = Color3.fromRGB(50, 50, 50),
		transparency = 0.5,
		stroke = 0.06,
		rotation = 115,
		strokeFade = Parts.fade(0, 0, 0.6352, 1, 1, 1),
		fade = Parts.fade(0, 0, 0.1948, 0, 1, 1),
		icon = scale(0.5, 0.5),
		iconScale = 1,
		key = scale(0.9881, 1.0505),
	})
	local frame: Frame = New "Frame" {
		Name = "AbilityBar",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Position = scale(0.5, 0.8),
		Size = scale(0.2, 0.2),
		Visible = false,
		New "UIAspectRatioConstraint" { AspectRatio = 2, DominantAxis = Enum.DominantAxis.Height },
		e,
		gadget,
		q,
	}
	return { frame = frame, E = e, Q = q, Gadget = gadget }
end

return AbilityBar
