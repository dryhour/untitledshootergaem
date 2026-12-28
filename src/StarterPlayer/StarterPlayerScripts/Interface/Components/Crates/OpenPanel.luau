-- Where cases are opened: the ones they have on the left, and the one picked, big, over the button that opens it.
--   OpenPanel.new(open, buy) -> { frame, fit(width, height, small), show(on), count(owned) }
--   open(crate) is run by the button, and buy() by the one that is there while they have none. `owned`: how many they have
--   of each, by id.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local Config = require(Shared:WaitForChild("CrateConfig")) :: any
local CrateView = require(script.Parent.CrateView)
local Kit = require(script.Parent.Parent:WaitForChild("Menu"):WaitForChild("Kit"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local offset, scale = UDim2.fromOffset, UDim2.fromScale
local MIDDLE = Vector2.new(0.5, 0.5)
local HEAVY = Font.new(Parts.Roboto.Family, Enum.FontWeight.Heavy)

local OpenPanel = {}

function OpenPanel.new(open: (any) -> (), buy: () -> ())
	local owned: { [string]: number } = {}
	local picked: any = nil
	local view: any = nil
	local pick: (any) -> ()

	-- the ones they have
	local spaced = New "UIListLayout" { SortOrder = Enum.SortOrder.LayoutOrder }
	local list = New "ScrollingFrame" {
		Name = "Cases",
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		spaced,
	}
	local rows: { [string]: any } = {}
	for order, crate in Config.List do
		local look = CrateView.new(crate, { AnchorPoint = Vector2.new(1, 0.5), Position = scale(1, 0.5), Size = scale(1, 1.25), ZIndex = 2 })
		Parts.aspect(1.2).Parent = look.frame
		local name = Kit.text(20, { Name = "Title", Text = crate.Name, ZIndex = 3 })
		name.FontFace = HEAVY
		local count = Kit.text(14, { Name = "Count", ZIndex = 3 })
		local edge, rim = Kit.rim(2)
		local place, button = Kit.pressable(crate.Id, {
			BackgroundColor3 = Parts.White,
			ClipsDescendants = true,
			Kit.steel(),
			Kit.wash(crate.Color, 0.5),
			look.frame,
			name,
			count,
			edge,
		})
		Button.animate(button)
		button.Activated:Connect(function()
			pick(crate)
		end)
		place.LayoutOrder = order
		place.Parent = list
		rows[crate.Id] = { place = place, name = name, count = count, rim = rim }
	end

	-- the one picked
	local glow = New "ImageLabel" { Name = "Glow", Image = "rbxassetid://6673021984", ImageTransparency = 0.3, AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = scale(1.3, 1.25), ZIndex = 0 }
	local case = Kit.holder("Case", { glow })
	local title = Kit.text(60, { Name = "Title", TextXAlignment = Enum.TextXAlignment.Center })
	title.FontFace = HEAVY
	local have = Kit.text(16, { Name = "Have", TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Center })
	local main = Kit.button("OPEN", true, 24)
	local chosen = Kit.holder("Picked", { case, title, have, main.frame })

	-- when there are none
	local words = Kit.text(22, { Name = "Words", Text = "YOU HAVE NO CASES TO OPEN", TextXAlignment = Enum.TextXAlignment.Center })
	local get = Kit.button("BUY CASES", true, 20)
	local none = Kit.holder("None", { Size = scale(1, 1), words, get.frame })
	for _, each in { main, get } do
		Button.animate(each.button)
	end
	main.button.Activated:Connect(function()
		if picked then
			open(picked)
		end
	end)
	get.button.Activated:Connect(buy)

	local frame = Kit.holder("Open", { Visible = false, list, chosen, none })
	local self = { frame = frame }

	-- The big one is only there while it can be seen.
	local function draw()
		local crate = if frame.Visible then picked else nil
		if view and view.crate ~= crate then
			view.frame:Destroy()
			view = nil
		end
		if crate and not view then
			view = { crate = crate, frame = CrateView.new(crate, { AnchorPoint = MIDDLE, Position = scale(0.5, 0.5), Size = scale(1, 1), Parent = case }).frame }
			Parts.aspect(1.2).Parent = view.frame
		end
		for id, row in rows do
			local count = owned[id] or 0
			row.place.Visible = count > 0
			row.count.Text = `YOU HAVE {count}`
			local on = picked ~= nil and picked.Id == id
			row.rim.Color, row.rim.Transparency = if on then Parts.White else Parts.Line, if on then 0 else Kit.Faint
		end
		list.Visible, chosen.Visible, none.Visible = picked ~= nil, picked ~= nil, picked == nil
		if picked then
			title.Text, glow.ImageColor3 = picked.Name, picked.Color
			have.Text = `YOU HAVE {owned[picked.Id]}`
		end
	end
	function pick(crate: any)
		picked = crate
		draw()
	end

	function self.show(on: boolean)
		frame.Visible = on
		draw()
	end

	function self.count(now: { [string]: number })
		owned = now
		if not picked or (owned[picked.Id] or 0) < 1 then
			picked = nil
			for _, crate in Config.List do
				if (owned[crate.Id] or 0) > 0 then
					picked = crate
					break
				end
			end
		end
		draw()
	end

	function self.fit(width: number, height: number, small: boolean)
		frame.Size = offset(width, height)
		local left, high = if small then 190 else 400, if small then 58 else 120
		list.Size = offset(left, height)
		spaced.Padding = UDim.new(0, if small then 6 else 12)
		for _, row in rows do
			row.place.Size = UDim2.new(1, -8, 0, high)
			row.name.Position, row.name.Size = offset(if small then 10 else 20, high * 0.24), UDim2.new(0.6, 0, 0, high * 0.3)
			row.count.Position, row.count.Size = offset(if small then 10 else 20, high * 0.56), UDim2.new(0.6, 0, 0, high * 0.2)
			row.name.TextSize, row.count.TextSize = if small then 16 else 26, if small then 10 else 14
		end
		local wide = width - left - (if small then 10 else 40)
		chosen.Position, chosen.Size = offset(width - wide, 0), offset(wide, height)
		local press, big, less = if small then 40 else 66, if small then 28 else 64, if small then 14 else 22
		local y = height - press - (if small then 4 else 30)
		main.frame.AnchorPoint = Vector2.new(0.5, 0)
		main.frame.Position, main.frame.Size = UDim2.new(0.5, 0, 0, y), offset(if small then 220 else 420, press)
		main.label.TextSize = if small then 17 else 26
		y -= less + (if small then 6 else 18)
		have.Position, have.Size, have.TextSize = offset(0, y), UDim2.new(1, 0, 0, less), if small then 12 else 16
		y -= big + 2
		title.Position, title.Size, title.TextSize = offset(0, y), UDim2.new(1, 0, 0, big), big
		case.Position, case.Size = offset(0, 0), UDim2.new(1, 0, 0, y - 4)
		words.Position, words.Size, words.TextSize = scale(0, 0.34), scale(1, 0.1), if small then 15 else 22
		get.frame.AnchorPoint, get.frame.Position = Vector2.new(0.5, 0), scale(0.5, 0.48)
		get.frame.Size, get.label.TextSize = if small then offset(150, 36) else offset(280, 54), if small then 14 else 18
	end
	return self
end

return OpenPanel
