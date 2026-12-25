-- The picture of a gadget or an ability (Shared/ItemIcons), or its initials when it has no picture yet.
--   icon.set(item, name): which one; `name` is what the initials come from.
--   icon.fade(transparency)
-- The pictures leave different room around what is drawn (and some aren't square), so each is sized by what is drawn
-- in it: that fills FIT of the icon's square, in its middle, whichever picture it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.New)
local Parts = require(script.Parent.Parts)
local ItemIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemIcons"))

local ItemIcon = {}

local FIT = 0.56 -- how much of the icon's square what is drawn fills, across its longer side
-- by picture: how much of the picture's longer side what is drawn takes up, and how far the middle of what is drawn is
-- from the picture's middle (as parts of that side); measured from the pictures' solid parts (faint sparks, speed lines
-- and the last 3% at each side left out, or they pull the picture off to one side). One not here is taken as filling it.
local DRAWN: { [string]: { number } } = {
	["rbxassetid://116805110189510"] = { 0.686, -0.011, 0.050 }, -- Crackers
	["rbxassetid://75949520017511"] = { 0.709, -0.016, 0.042 }, -- Dropcam
	["rbxassetid://108189168274282"] = { 0.504, 0.017, -0.012 }, -- Grenade
	["rbxassetid://87086217868649"] = { 0.752, -0.008, 0.039 }, -- Flash
	["rbxassetid://94190643344077"] = { 0.824, 0.006, 0.002 }, -- Smoke
	["rbxassetid://73194724215359"] = { 0.758, -0.015, 0.047 }, -- C4
	["rbxassetid://79866017472967"] = { 0.818, 0.000, 0.110 }, -- Drone
	["rbxassetid://96526397917242"] = { 0.771, 0.003, 0.013 }, -- Soothe
	["rbxassetid://85871140671991"] = { 0.744, 0.000, 0.067 }, -- Water Wall
	["rbxassetid://85072487564499"] = { 0.828, -0.002, 0.020 }, -- Scan
	["rbxassetid://88097655286555"] = { 0.676, 0.000, 0.033 }, -- Flame Armor
	["rbxassetid://105975406626491"] = { 0.657, -0.002, 0.030 }, -- Shock
	["rbxassetid://120927259798700"] = { 0.779, -0.004, 0.017 }, -- Mud
	["rbxassetid://113668114801743"] = { 0.903, 0, 0 }, -- Rift
	["rbxassetid://135332276208445"] = { 0.938, 0, -0.002 }, -- Coffin
	["rbxassetid://76688133221631"] = { 0.93, 0, -0.002 }, -- Eye
	["rbxassetid://106863125052354"] = { 0.918, -0.002, -0.004 }, -- Experience
	["rbxassetid://108414518793482"] = { 0.678, -0.004, 0.089 }, -- Flame Wall
	["rbxassetid://134067342472271"] = { 0.789, 0.000, -0.012 }, -- Grapple
	["rbxassetid://110193785055992"] = { 0.757, -0.002, 0.077 }, -- Airstrike
	["rbxassetid://96360919963458"] = { 0.854, -0.001, 0.012 }, -- Bear Trap
	["rbxassetid://140705156720775"] = { 0.850, -0.006, 0.022 }, -- Snatch
	["rbxassetid://98089982344959"] = { 0.834, -0.002, -0.013 }, -- Smokescreen
	["rbxassetid://138436114618369"] = { 0.852, -0.004, 0.097 }, -- Mist
}

-- "Flame Wall" is FW, "Scan" is SC, "C4" is C4.
local function initials(name: string): string
	local letters = ""
	for word in string.gmatch(name, "%S+") do
		letters ..= string.sub(word, 1, 1)
	end
	return string.upper(if #letters > 1 then string.sub(letters, 1, 2) else string.sub(name, 1, 2))
end

-- `position` and `scale`: where its middle is, and how big next to what it is in. `fit` instead of FIT.
function ItemIcon.new(position: UDim2, scale: number, transparency: number, fit: number?)
	local letters: TextLabel = New "TextLabel" {
		Name = "Initials",
		FontFace = Parts.Roboto,
		TextScaled = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.6),
		TextTransparency = transparency,
		Visible = false,
	}
	local picture: ImageLabel = New "ImageLabel" {
		Name = "Picture",
		BackgroundTransparency = 1,
		ImageTransparency = transparency,
		ScaleType = Enum.ScaleType.Fit,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}
	local frame: ImageLabel = New "ImageLabel" { -- a square; the picture is in it
		Name = "Icon",
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromScale(1, 1),
		New "UIAspectRatioConstraint" { AspectRatio = 1 },
		Parts.scale(scale),
		picture,
		letters,
	}
	local function set(item: string?, name: string?)
		local image = item and ItemIcons[item]
		picture.Image = image or ""
		local drawn = image and DRAWN[image] or { 1, 0, 0 }
		local size = (fit or FIT) / drawn[1]
		picture.Size = UDim2.fromScale(size, size)
		picture.Position = UDim2.fromScale(0.5 - drawn[2] * size, 0.5 - drawn[3] * size)
		letters.Visible = item ~= nil and image == nil
		letters.Text = if letters.Visible then initials(name or item :: string) else ""
	end
	local function setFade(value: number)
		picture.ImageTransparency = value
		letters.TextTransparency = value
	end
	return { frame = frame, set = set, fade = setFade }
end

return ItemIcon
