-- A weapon with its skin on a card: two small lines under it, and a line in its rarity's colour. It is a button,
-- or only a picture with `still`.
--   ItemTile.new({ name, title, line, still, flat (see WeaponView), foot (false: only the weapon), wrap (a wrap's picture,
--     to show that by itself instead of a weapon) })
--   tile.fit(width, height, foot, words, side): how high the footer is, and how big its name. `side`: the share of the
--     width, on the right, that the weapon has, over the footer too; without it the weapon is above the footer.
--   tile.set(reward): the weapon, or nothing. tile.tone(color), tile.badge(text, color), tile.pick(on), tile.dim(on)
--   tile.users(agents): who carry it, their heads in a black box in the corner
--   tile.gun(name): instead of a reward, one of the game's guns that has no skins, as it comes (GunPicture)
--   With `slot` that is written in its top left corner, and with `halo` it has a white light round it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Button = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Button"))
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local GunPicture = require(script.Parent.Parent.Menu:WaitForChild("GunPicture"))
local WeaponView = require(script.Parent.WeaponView)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local ASPECT = 2 -- of the weapon's picture, which is made as big as there is room for
local GLOW = "rbxassetid://6673021984"
local PLAIN = Color3.fromRGB(125, 129, 137) -- the line of one without a skin

local ItemTile = {}
ItemTile.Plain = PLAIN

function ItemTile.new(info: any)
	local view = WeaponView.new(ASPECT, { AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = scale(1, 1) }, info.flat)
	Parts.aspect(ASPECT).Parent = view.frame
	local light = New "ImageLabel" { -- behind the weapon, so that a dark one can be seen
		Name = "Light",
		Image = GLOW,
		ImageTransparency = 0.62,
		AnchorPoint = MIDDLE,
		Position = scale(0.5, 0.5),
		Size = scale(1.5, 1.9),
		ZIndex = 0,
	}
	local room = Kit.holder("Room", { ZIndex = 4, light, view.frame })
	local title = Kit.text(17, { Name = "Title", Text = info.title, TextTruncate = Enum.TextTruncate.AtEnd })
	local line = Kit.text(14, { Name = "Line", Text = info.line, TextColor3 = Kit.Soft, TextTruncate = Enum.TextTruncate.AtEnd })
	local wrap: ImageLabel? = nil
	if info.wrap then
		wrap = New "ImageLabel" { Name = "Wrap", Image = info.wrap, ScaleType = Enum.ScaleType.Crop, ZIndex = 2 }
	end
	local words = Kit.holder("Words", { Size = scale(1, 1), title, line })
	local foot = Kit.foot(56)
	foot.BackgroundTransparency = if wrap then 0.1 else 1
	words.Parent = foot
	local wash = Kit.wash(PLAIN, 0.38)
	local bar = New "Frame" { Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = scale(0, 1), BackgroundColor3 = PLAIN, ZIndex = 5 }
	local badge = Kit.text(14, {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = scale(1, 0),
		Size = offset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.15,
		Visible = false,
		ZIndex = 6,
		New "UIPadding" { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) },
	})
	local shade = New "Frame" { Name = "Shade", Size = scale(1, 1), BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.45, Visible = false, ZIndex = 7 }
	local heads = Kit.holder("Users", {
		AnchorPoint = Vector2.new(1, 1),
		ZIndex = 6,
		New "UIListLayout" { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 3) },
	})
	local edge, rim = Kit.rim(1.5)
	edge.ZIndex = 8
	local spec: { [any]: any } = {
		BackgroundColor3 = Parts.White,
		ClipsDescendants = true,
		Kit.black(),
		Kit.dots(0.9),
		wash,
		Kit.glow(nil, 0.45),
		if wrap then wrap else Kit.rise(0.45, 0.72),
		foot,
		bar,
		room,
		badge,
		heads,
		shade,
		edge,
	}
	local halo: any = if info.halo then Kit.halo() else nil
	if halo then
		table.insert(spec, halo)
	end
	local slot: TextLabel? = nil
	if info.slot then
		slot = Kit.text(14, { Name = "Slot", Text = info.slot, TextColor3 = Kit.Soft, ZIndex = 6 })
		table.insert(spec, slot)
	end
	foot.Visible, bar.Visible, room.Visible = info.foot ~= false, info.foot ~= false, wrap == nil
	local place: Frame, button: TextButton? = nil, nil
	if info.still then
		spec.Name = info.name or "Item"
		place = New "Frame" (spec)
	else
		place, button = Kit.pressable(info.name or "Item", spec)
		Button.animate(button)
	end
	local tile = { frame = place, button = button :: any, title = title, line = line }

	function tile.fit(width: number, height: number, high: number, size: number, side: number?)
		place.Size = offset(width, height)
		if halo then
			halo.BlurRadius = UDim.new(0, if size < 12 then 7 else 16) -- (they are closer together on a small screen)
		end
		foot.Size = UDim2.new(1, 0, 0, high)
		local thick, inset = if size < 12 then 2 else 4, if size < 12 then 7 else 12
		bar.Size = UDim2.new(1, 0, 0, thick)
		words.Position, words.Size = offset(inset, 0), UDim2.new(if side then 1 - side * 0.72 else 1, -inset * 2, 1, -thick)
		title.TextSize, line.TextSize = size, if size < 12 then math.max(size - 2, 9) else size - 1
		title.Position, title.Size = scale(0, 0.1), scale(1, 0.46)
		line.Position, line.Size = scale(0, 0.54), scale(1, 0.36)
		if slot then
			slot.Position, slot.Size, slot.TextSize = offset(inset, if size < 12 then 5 else 12), UDim2.new(1, -inset * 2, 0, if size < 12 then 11 else 18), if size < 12 then 9 else 15
		end
		badge.TextSize, badge.Size = if size < 12 then 10 else 12, offset(0, if size < 12 then 16 else 20)
		if wrap then
			wrap.Size = UDim2.new(1, 0, 1, -high)
		end
		local head = math.clamp(math.floor(height * 0.46), 20, 58)
		heads.Position, heads.Size = UDim2.new(1, -inset * 0.6, 1, -thick - inset * 0.6), UDim2.new(1, 0, 0, head)
		local taken = 0
		for _, box in heads:GetChildren() do
			if box:IsA("Frame") then
				box.Size = offset(head, head)
				taken += head + 3
			end
		end
		if high == 0 and not side then
			room.Position, room.Size = scale(-0.08, 0), scale(1.16, 1)
		elseif side then
			room.Position, room.Size = UDim2.new(1 - side, -taken, 0, 5), UDim2.new(side, -8, 1, -thick - 10)
		else
			room.Position, room.Size = offset(8, 6), UDim2.new(1, -16, 1, -high - 10)
		end
	end
	local other: any = nil
	function tile.set(reward: any)
		view.set(reward)
		if other then
			other.set(nil)
		end
	end
	function tile.gun(name: string?)
		if name and not other then
			other = GunPicture.new({ AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = scale(1, 1), Parent = room, Parts.aspect(ASPECT) })
		end
		view.set(nil)
		if other then
			other.set(name)
		end
	end
	function tile.tone(color: Color3?)
		bar.BackgroundColor3, wash.BackgroundColor3 = color or PLAIN, color or PLAIN
	end
	function tile.badge(text: string?, color: Color3?)
		badge.Visible = text ~= nil
		badge.Text, badge.TextColor3 = text or "", color or Parts.White
	end
	function tile.pick(on: boolean)
		rim.Color, rim.Transparency, rim.Thickness = if on then Parts.White else Parts.Line, if on then 0 else 0.82, if on then 3 else 1.5
	end
	function tile.users(agents: { any })
		for _, agent in agents do
			New "Frame" {
				Name = agent.Name,
				BackgroundColor3 = Parts.Black,
				BackgroundTransparency = 0.25,
				Parent = heads,
				New "ImageLabel" { Name = "Face", Image = agent.Icon, ScaleType = Enum.ScaleType.Crop, Size = scale(1, 1) },
				Kit.line(0.55),
			}
		end
	end
	function tile.dim(on: boolean)
		shade.Visible = on
	end
	return tile
end

return ItemTile
