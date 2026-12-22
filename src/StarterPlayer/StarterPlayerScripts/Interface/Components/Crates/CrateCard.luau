-- One crate, in the shop (what it costs) or among the player's own (how many, and Open).
--   CrateCard.new(crate, { owned: boolean, buy, buyRobux, open, odds }) -> { frame, count(n), allowed(bool), robux(price), refuse() }
local TweenService = game:GetService("TweenService")

local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)
local CrateView = require(script.Parent.CrateView)
local Style = require(script.Parent.Style)

local CrateCard = {}

local ROBUX = utf8.char(0xE002)
local HOVER = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function CrateCard.new(crate: any, actions: { [string]: any })
	local view = CrateView.new(crate, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 86),
		Size = UDim2.new(1, -20, 0, 160),
		ZIndex = 2,
	})
	local badge = Style.text(13, {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Style.Good,
		BackgroundTransparency = 0.1,
		TextColor3 = Parts.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 4,
		New "UIPadding" { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) },
		New "UIScale" {},
	})
	local wash = New "Frame" {
		Name = "Wash",
		Size = UDim2.new(1, 0, 0, 170),
		BackgroundColor3 = crate.Color,
		BackgroundTransparency = 0.72,
		New "UIGradient" { Rotation = 90, Transparency = Parts.fade(0, 0, 1, 1) },
	}
	local row = New "Frame" {
		Name = "Buttons",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -14),
		Size = UDim2.new(1, -28, 0, 38),
		BackgroundTransparency = 1,
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
			Padding = UDim.new(0, 8),
		},
	}
	local frame = Style.panel {
		Name = crate.Id,
		StrokeColor = crate.Color,
		wash,
		view.frame,
		badge,
		Style.text(19, {
			Name = "Title",
			Text = crate.Name,
			Position = UDim2.fromOffset(14, 172),
			Size = UDim2.new(1, -28, 0, 24),
		}),
		Style.text(13, {
			Name = "Description",
			Text = crate.Description,
			FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
			TextColor3 = Style.Soft,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(14, 198),
			Size = UDim2.new(1, -28, 0, 36),
		}),
		row,
	}

	local main: TextButton
	local robux: TextButton? = nil
	if actions.owned then
		main = Style.button("OPEN", true, { Size = UDim2.new(0, 100, 1, 0), LayoutOrder = 1, Parent = row })
		main.Activated:Connect(actions.open)
	else
		main = Style.button(`{crate.Points} SP`, true, { Size = UDim2.new(0, 90, 1, 0), LayoutOrder = 1, Parent = row })
		main.Activated:Connect(actions.buy)
		if crate.ProductId ~= 0 then
			local button = Style.button(ROBUX, false, { Size = UDim2.new(0, 70, 1, 0), LayoutOrder = 2, Parent = row })
			button.Activated:Connect(actions.buyRobux)
			robux = button
		end
	end
	local odds = Style.button("DROP ODDS", false, { Size = UDim2.new(0, 90, 1, 0), LayoutOrder = 3, TextSize = 13, Parent = row })
	odds.Activated:Connect(actions.odds)

	frame.MouseEnter:Connect(function()
		TweenService:Create(wash, HOVER, { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(view.frame, HOVER, { Size = UDim2.new(1, 0, 0, 176) }):Play()
	end)
	frame.MouseLeave:Connect(function()
		TweenService:Create(wash, HOVER, { BackgroundTransparency = 0.72 }):Play()
		TweenService:Create(view.frame, HOVER, { Size = UDim2.new(1, -20, 0, 160) }):Play()
	end)

	local card = { frame = frame }
	local shown = 0

	-- How many the player owns. The badge jumps when that goes up.
	function card.count(count: number)
		badge.Visible = count > 0
		badge.Text = if actions.owned then `x{count}` else `OWNED x{count}`
		if count > shown then
			local scale = badge:FindFirstChildOfClass("UIScale") :: UIScale
			scale.Scale = 1.5
			TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		shown = count
	end

	-- Whether they may buy crates at all.
	function card.allowed(allowed: boolean)
		if not allowed and not actions.owned then
			main.Text = "UNAVAILABLE"
			main.BackgroundTransparency = 0.6
			if robux then
				robux.Visible = false
			end
		end
	end

	function card.robux(price: number)
		if robux then
			robux.Text = `{ROBUX} {price}`
		end
	end

	-- The main button turns red for a moment: it couldn't be done.
	function card.refuse()
		main.BackgroundColor3 = Style.Bad
		TweenService:Create(main, TweenInfo.new(0.6), { BackgroundColor3 = Parts.White }):Play()
		local at = UDim2.new(0, 14, 1, -14)
		for i = 1, 6 do
			row.Position = at + UDim2.fromOffset(if i % 2 == 0 then 6 else -6, 0)
			task.wait(0.035)
		end
		row.Position = at
	end

	return card
end

return CrateCard
