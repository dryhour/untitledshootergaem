-- A row with something an agent carries: its icon or the gun, what it is, its name, a line about it and what it costs.
--   row.set({ small, name, text?, price, item?, gun? }); row.fit(width, height, small)
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local GunPicture = require(script.Parent.GunPicture)
local Kit = require(script.Parent.Kit)

local offset, scale = UDim2.fromOffset, UDim2.fromScale

local KitRow = {}

local REGULAR = Font.new(Parts.Roboto.Family, Enum.FontWeight.Regular)

function KitRow.new()
	local icon = ItemIcon.new(scale(0.5, 0.5), 1, 0, 0.78)
	local gun = GunPicture.new({ Size = scale(1, 1) })
	local art = Kit.holder("Art", { icon.frame, gun.frame })
	local small = Kit.text(13, { Name = "Small", TextColor3 = Kit.Soft })
	local name = Kit.text(20, { Name = "ItemName", TextTruncate = Enum.TextTruncate.AtEnd })
	local text = Kit.text(14, { Name = "Line", TextColor3 = Color3.fromRGB(200, 203, 209), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, FontFace = REGULAR })
	local price = Kit.text(18, { Name = "Price", TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -20, 1, 0) })
	local frame: Frame = New "Frame" { Name = "Item", BackgroundColor3 = Parts.Black, BackgroundTransparency = 0.5, art, small, name, text, price }
	local row = { frame = frame }
	local worded = false

	function row.set(info: any)
		icon.frame.Visible = info.item ~= nil
		if info.item then
			icon.set(info.item, info.name)
		end
		gun.set(info.gun)
		small.Text, name.Text, text.Text = info.small, info.name, info.text or ""
		worded = info.text ~= nil
		price.Text = info.price and Kit.comma(info.price) or "FREE"
		price.TextColor3 = if info.price then Parts.White else Kit.Good
	end
	function row.fit(width: number, height: number, compact: boolean)
		frame.Size = offset(math.floor(width), math.floor(height))
		local left = if compact then 52 else 122
		art.Position, art.Size = offset(if compact then 6 else 14, 4), UDim2.new(0, left - (if compact then 12 else 28), 1, -8)
		small.TextSize, name.TextSize, text.TextSize, price.TextSize = if compact then 9 else 13, if compact then 14 else 20, if compact then 10 else 14, if compact then 13 else 18
		local lines = if worded then (if compact then 24 else 34) else 0
		local head = if compact then 11 else 16
		local big = if compact then 16 else 24
		local y = math.floor((height - head - big - lines) / 2)
		local room = if compact then 54 else 90
		small.Position, small.Size = offset(left, y), UDim2.new(1, -left - room, 0, head)
		name.Position, name.Size = offset(left, y + head), UDim2.new(1, -left - room, 0, big)
		text.Position, text.Size = offset(left, y + head + big + 1), UDim2.new(1, -left - room, 0, lines)
		price.Size = UDim2.new(1, if compact then -10 else -20, 1, 0)
	end
	return row
end

return KitRow
