-- The shop itself: the header with its timer, your team, three columns of guns, a row for the gadget and abilities,
-- and the armor beside it. It only has the places for the cards; Interface/Game/Shop puts them in.
--   window.gui is the screen, and window.shade the one behind it that darkens the game.
--   window.team, window.columns[1..3], window.items and window.armor are what the cards go in.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local New = require(script.Parent.Parent.New)
local Parts = require(script.Parent.Parent.Parts)

local scale = UDim2.fromScale
local PALE = Color3.fromRGB(233, 240, 255)
local WIDE, OPEN_TIME = 0.62, 0.28 -- how it opens: see grow()
local SHARE = 0.45 -- of the screen's width that it takes
local NARROW, SHARE_MOST = 16 / 9 - 0.1, 0.58 -- on a screen narrower for its height than this it takes more, up to SHARE_MOST
local ASPECT = 1.38
-- On a phone it takes all of the screen, with no player beside it: the header and CLOSE are up beside Roblox's own buttons, and the
-- credits and the hint are on a line under it. In pixels:
local SMALL = { Edge = 10, Top = 58, Bar = 42, BarTop = 8, Under = 28, Close = 118, Gap = 8, Armor = 0.2 }

local Window = {}

-- A see-through frame to put things in.
local function holder(name: string, spec: { [any]: any }): Frame
	spec.Name = name
	spec.BackgroundTransparency = 1
	return New "Frame" (spec)
end

local function corners(topRight: number, bottomLeft: number): UICorner
	return New "UICorner" {
		TopLeftRadius = UDim.new(0, 0),
		TopRightRadius = UDim.new(0, topRight),
		BottomLeftRadius = UDim.new(0, bottomLeft),
		BottomRightRadius = UDim.new(0, 0),
	}
end

local function edge(gradient: UIGradient): UIStroke
	return New "UIStroke" {
		BorderStrokePosition = Enum.BorderStrokePosition.Center,
		Color = Parts.White,
		Thickness = 3.7,
		gradient,
	}
end

local function column(order: number): Frame
	return holder(`Weapon{order}`, {
		LayoutOrder = order,
		Size = scale(0.33, 1),
		New "UIListLayout" { Padding = UDim.new(0.04, 0), SortOrder = Enum.SortOrder.LayoutOrder },
	})
end

-- Cards side by side, three to a row.
local function row(): UIGridLayout
	return New "UIGridLayout" {
		CellPadding = UDim2.fromOffset(10, 0),
		CellSize = UDim2.new(0.33, -10, 1, 0),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}
end

local function closeWords(): string
	local device = Keybinds.device()
	return if device == "Touch" then "TAP HERE TO CLOSE" elseif device == "Pad" then "B TO CLOSE" else `{Keybinds.label("Shop")} TO CLOSE`
end

function Window.new(name: string)
	local timer: TextLabel = New "TextLabel" {
		Name = "Timer",
		FontFace = Parts.Roboto,
		TextScaled = true,
		TextTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = scale(0, 0.5),
		Size = scale(1, 0.7),
		ZIndex = 2,
		Parts.padding(0, 0.02, 0, 0),
	}
	local header = New "Frame" {
		Name = "Header",
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0.3,
		Position = scale(0, -0.015),
		Size = scale(1, 0.1),
		ZIndex = 2,
		New "TextLabel" {
			Name = "Title",
			Text = "Armory",
			FontFace = Parts.Roboto,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = scale(1, 1),
			ZIndex = 2,
		},
		Parts.padding(0.025, 0, 0.1, 0.1),
		corners(20, 0),
		edge(New "UIGradient" { Rotation = 106, Scale = 4.5, Transparency = Parts.fade(0, 0, 0.1943, 1, 1, 1) }),
		timer,
	}

	local credits: TextLabel = Parts.shopText(20, { Name = "Credits", Position = scale(0.0082, 1.029), Size = scale(0.2955, 0.0464) })
	local nextRound: TextLabel = Parts.shopText(12, {
		Name = "MinNextRound",
		TextColor3 = PALE,
		Position = scale(0.0082, 1.0935),
		Size = scale(0.2955, 0.0286),
	})
	local message: TextLabel = Parts.shopText(11, {
		Name = "Message",
		TextColor3 = Parts.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = scale(0.0227, 0.9571),
		Size = scale(0.7841, 0.025),
	})
	-- looks like a line of text, but a click on it closes the shop too
	local close: TextButton = New "TextButton" {
		Name = "CloseHint",
		Text = closeWords(),
		FontFace = Parts.Roboto,
		TextSize = 11,
		TextColor3 = PALE,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		Position = scale(1.1067, 1.029), -- under the armor
		Size = scale(0.1477, 0.025),
	}

	local team = holder("Players", {
		Size = scale(1, 0.961),
		New "UIGridLayout" {
			CellPadding = UDim2.fromOffset(0, 20),
			CellSize = UDim2.new(1, 0, 0.25, -40),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	})
	local columns = { column(1), column(2), column(3) }
	local items = holder("Gadgets", { LayoutOrder = 2, Size = scale(1, 0.251), row() })
	local armor = holder("Armor", {
		Position = UDim2.new(1, 20, 0, 0),
		Size = scale(0.23, 1),
		New "UIGridLayout" {
			CellPadding = UDim2.fromOffset(0, 10),
			CellSize = UDim2.new(1, 0, 0.5, -10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	})

	local texture = Parts.dots(scale(0.015, 0.023), 0.5, New "UIGradient" {
		Rotation = 56,
		Scale = 1.7,
		Transparency = Parts.fade(0, 0, 0.4993, 1, 1, 0),
		Type = Enum.GradientType.Elliptical,
	})
	texture.Image = "rbxassetid://79037645246152"
	texture.ZIndex = 0
	corners(0, 20).Parent = texture

	-- the shade behind it is a screen of its own, so that it reaches the edges while the shop keeps clear of the topbar
	local shade: ScreenGui = New "ScreenGui" {
		Name = name .. "Shade",
		DisplayOrder = 24,
		ResetOnSpawn = false,
		Enabled = false,
		ScreenInsets = Enum.ScreenInsets.None,
		New "Frame" {
			Name = "Background",
			BackgroundColor3 = Parts.Black,
			BackgroundTransparency = 0.5,
			Size = scale(1, 1),
			New "UIBlur" { Strength = Enum.UIBlurStrength.Medium },
			New "UIGradient" { Transparency = Parts.fade(0, 0, 1, 1) },
		},
	}
	local gui: ScreenGui = New "ScreenGui" {
		Name = name,
		DisplayOrder = 25,
		ResetOnSpawn = false,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Global,
		holder("Main", {
			Size = scale(1, 1),
			Parts.padding(0.025, 0, 0, 0),
			New "Frame" {
				Name = "Panel",
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Parts.Black,
				BackgroundTransparency = 0.6,
				Position = scale(0, 0.5),
				Size = scale(0.45, 0.733),
				ZIndex = -1,
				Parts.aspect(1.38),
				corners(0, 20),
				edge(New "UIGradient" { Rotation = -31, Transparency = Parts.fade(0, 0, 0.1778, 1, 1, 1) }),
				texture,
				header,
				credits,
				nextRound,
				message,
				close,
				holder("Team", {
					Position = scale(0.0227, 0.0571),
					Size = scale(0.2273, 0.8822),
					New "UIListLayout" { Padding = UDim.new(0.025, 0), SortOrder = Enum.SortOrder.LayoutOrder },
					Parts.shopText(12, {
						Name = "Title",
						Text = "YOUR TEAM",
						TextScaled = true,
						Size = scale(1, 0.0391),
						New "Frame" { -- the short line under it
							Name = "Underline",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.new(0, 0, 1, 2),
							Size = UDim2.new(0.3, 0, 0, 2),
						},
					}),
					team,
				}),
				holder("Catalog", {
					Position = scale(0.273, 0),
					Size = scale(0.705, 1),
					New "UIListLayout" {
						VerticalFlex = Enum.UIFlexAlignment.SpaceEvenly,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
					},
					holder("Weapons", { LayoutOrder = 1, Size = scale(1, 0.602), row(), columns[1], columns[2], columns[3] }),
					items,
				}),
				armor,
			},
		}),
	}
	Keybinds.onChanged(function()
		close.Text = closeWords()
	end)
	-- It opens sideways out of the screen's edge, as wide as `wideAt` of the screen, by when all of it is uncovered.
	local main = gui:FindFirstChild("Main") :: Frame
	local canvas = New "UIScale" { Parent = main }
	local panel = main:FindFirstChild("Panel") :: Frame
	local full, wideAt = panel.Size, WIDE
	local slit = holder("Slit", { Size = scale(1, 1) }) :: Frame
	panel.Parent = slit
	slit.Parent = main
	local growing: RBXScriptConnection? = nil
	local function grow()
		if growing then
			growing:Disconnect()
		end
		local began = os.clock()
		local function step()
			local t = (os.clock() - began) / OPEN_TIME
			if t < 1 and gui.Enabled then
				local wide = math.max(wideAt * TweenService:GetValue(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), 0.001)
				slit.ClipsDescendants = true
				slit.Size = scale(wide, 1)
				panel.Size = UDim2.new(full.X.Scale / wide, full.X.Offset, full.Y.Scale, full.Y.Offset) -- what is in it keeps its size
				return
			end
			slit.ClipsDescendants = false
			slit.Size = scale(1, 1)
			panel.Size = full
			if growing then
				growing:Disconnect()
				growing = nil
			end
		end
		growing = RunService.PreRender:Connect(step)
		step()
	end

	local catalog = panel:FindFirstChild("Catalog") :: Frame
	local weapons = catalog:FindFirstChild("Weapons") :: Frame
	local side = panel:FindFirstChild("Team") :: Frame
	local aspect = panel:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
	local inset = main:FindFirstChildOfClass("UIPadding") :: UIPadding
	local teamGrid = team:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
	local function arrange()
		local small = Parts.compact()
		local screen = workspace.CurrentCamera.ViewportSize
		gui.ScreenInsets = if small then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets
		-- on a big screen all of it is bigger, so that its words and gaps keep up with it
		local big = if small then 1 else Parts.pixels()
		canvas.Scale = big
		main.Size = scale(1 / big, 1 / big)
		inset.PaddingLeft = UDim.new(if small then 0 else 0.025, 0)

		local width = screen.X - SMALL.Edge * 2 -- (these are for a phone)
		local w = math.floor((width - SMALL.Gap) / (1 + SMALL.Armor))
		local h = screen.Y - SMALL.Top - SMALL.Under
		if small then
			full, wideAt = UDim2.fromOffset(w, h), 1
			panel.Position = UDim2.fromOffset(SMALL.Edge, SMALL.Top + h / 2)
			aspect.AspectRatio = w / h
		else
			local share = math.clamp(SHARE + (NARROW - screen.X / screen.Y) * 0.5, SHARE, SHARE_MOST)
			full, wideAt = scale(share, 0.733), math.max(WIDE, share * 1.23 + 0.06)
			panel.Position = scale(0, 0.5)
			aspect.AspectRatio = ASPECT
		end
		if not growing then
			panel.Size = full
		end

		local up = SMALL.BarTop - SMALL.Top -- to the header, from the top of the panel
		local from = Parts.topLeft() + SMALL.Gap - SMALL.Edge -- right of the buttons there
		header.Position = if small then UDim2.fromOffset(from, up + SMALL.Bar) else scale(0, -0.015)
		header.Size = if small then UDim2.fromOffset(width - from - SMALL.Close - SMALL.Gap, SMALL.Bar) else scale(1, 0.1)
		close.Position = if small then UDim2.fromOffset(width - SMALL.Close, up) else scale(1.1067, 1.029)
		close.Size = if small then UDim2.fromOffset(SMALL.Close, SMALL.Bar) else scale(0.1477, 0.025)
		close.BackgroundTransparency = if small then 0.3 else 1
		close.BackgroundColor3 = Parts.Black
		close.TextXAlignment = if small then Enum.TextXAlignment.Center else Enum.TextXAlignment.Right

		credits.TextSize = if small then 18 else 20
		credits.Position = if small then UDim2.fromOffset(4, h + 3) else scale(0.0082, 1.029)
		credits.Size = if small then UDim2.fromOffset(w * 0.31, 22) else scale(0.2955, 0.0464)
		nextRound.Position = if small then UDim2.fromOffset(w * 0.32, h + 3) else scale(0.0082, 1.0935)
		nextRound.Size = if small then UDim2.fromOffset(w * 0.33, 22) else scale(0.2955, 0.0286)
		message.Position = if small then UDim2.fromOffset(w * 0.65, h + 3) else scale(0.0227, 0.9571)
		message.Size = if small then UDim2.fromOffset(width - w * 0.65, 22) else scale(0.7841, 0.025)
		message.TextSize = if small then 9 else 11 -- (all of it has to fit)
		message.TextXAlignment = if small then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left

		side.Position = scale(0.0227, if small then 0.02 else 0.0571)
		side.Size = scale(0.2273, if small then 0.95 else 0.8822);
		(side:FindFirstChild("Title") :: GuiObject).Size = scale(1, if small then 0.05 else 0.0391)
		teamGrid.CellPadding = UDim2.fromOffset(0, if small then 5 else 20)
		teamGrid.CellSize = UDim2.new(1, 0, 0.2, if small then -5 else -22) -- (five of them, with the gaps between)
		weapons.Size = scale(1, if small then 0.7 else 0.602)
		items.Size = scale(1, if small then 0.25 else 0.251)
		for _, list in columns do
			(list:FindFirstChildOfClass("UIListLayout") :: UIListLayout).Padding = UDim.new(if small then 0.03 else 0.04, 0)
		end
		armor.Position = UDim2.new(1, if small then SMALL.Gap else 20, 0, 0)
		armor.Size = scale(if small then SMALL.Armor else 0.23, 1)
	end
	Parts.onScreen(gui, arrange)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
	return {
		gui = gui,
		grow = grow,
		shade = shade,
		timer = timer,
		credits = credits,
		nextRound = nextRound,
		message = message,
		close = close,
		team = team,
		columns = columns,
		items = items,
		armor = armor,
	}
end

return Window
