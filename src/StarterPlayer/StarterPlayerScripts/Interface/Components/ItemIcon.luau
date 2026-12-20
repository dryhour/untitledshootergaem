-- The picture of a gadget or an ability (Shared/ItemIcons), or its initials when it has no picture yet.
--   icon.set(item, name): which one; `name` is what the initials come from.
--   icon.fade(transparency)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local New = require(script.Parent.New)
local Parts = require(script.Parent.Parts)
local ItemIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemIcons"))

local ItemIcon = {}

-- "Flame Wall" is FW, "Scan" is SC, "C4" is C4.
local function initials(name: string): string
	local letters = ""
	for word in string.gmatch(name, "%S+") do
		letters ..= string.sub(word, 1, 1)
	end
	return string.upper(if #letters > 1 then string.sub(letters, 1, 2) else string.sub(name, 1, 2))
end

-- `position` and `scale`: where its middle is, and how big next to what it is in.
function ItemIcon.new(position: UDim2, scale: number, transparency: number)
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
	local frame: ImageLabel = New "ImageLabel" {
		Name = "Icon",
		ImageTransparency = transparency,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromScale(1, 1),
		Parts.padding(0.1, 0.1, 0.2, 0),
		Parts.scale(scale),
		letters,
	}
	local function set(item: string?, name: string?)
		local image = item and ItemIcons[item]
		frame.Image = image or ""
		letters.Visible = item ~= nil and image == nil
		letters.Text = if letters.Visible then initials(name or item :: string) else ""
	end
	local function setFade(value: number)
		frame.ImageTransparency = value
		letters.TextTransparency = value
	end
	return { frame = frame, set = set, fade = setFade }
end

return ItemIcon
