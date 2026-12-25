local TweenService = game:GetService("TweenService")

local Components = script.Parent.Parent
local New = require(Components.New)
local Parts = require(Components.Parts)
local Theme = require(script.Parent.Theme)
local Header = require(script.Parent.Header)
local TeamTable = require(script.Parent.TeamTable)

-- It opens as every popup does (Components/Pop): sideways out of its middle. Quicker, as it is held open.
local OPEN = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local DISPLAY_ORDER = 28
local MOST = Vector2.new(0.5, 0.6) -- of the screen, at most (its height never goes over two thirds)
local SCREEN = 1080 -- it is drawn at its own size on a screen this high, however few are in it
local MOST_SMALL = 0.94 -- of the height, on a phone, where it is over everything
local SETTINGS = 108 -- pixels a phone's Settings button takes at the right, which it stays clear of
local GAP = 10 -- between the header and the teams

local Window = {}

-- With this many rows in it.
local function fitScale(rows: number): number
	local size = workspace.CurrentCamera.ViewportSize
	local height = Theme.Margin * 2 + Header.Height + (GAP + TeamTable.Heading) * 2 + rows * (Theme.RowHeight + Theme.RowGap)
	if Parts.compact() then
		return math.max(math.min((size.X - SETTINGS * 2) / Theme.Width, size.Y * MOST_SMALL / height, 1), 0.1)
	end
	return math.max(math.min(size.X * MOST.X / Theme.Width, size.Y * MOST.Y / height, size.Y / SCREEN), 0.1)
end

function Window.new(parent: Instance)
	local header = Header.new()
	local allies = TeamTable.new(2, "ALLIES", Theme.Ally)
	local enemies = TeamTable.new(3, "ENEMIES", Theme.Enemy)
	local margin = UDim.new(0, Theme.Margin)
	local scale: UIScale = New "UIScale" { Scale = 1 }
	local panel: CanvasGroup = New "CanvasGroup" {
		Name = "Panel",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(12, 15, 20),
		BackgroundTransparency = 0.2,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Theme.Width, 0),
		scale,
		New "UIPadding" { PaddingLeft = margin, PaddingRight = margin, PaddingTop = margin, PaddingBottom = margin },
		New "UIListLayout" { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder },
		header,
		allies,
		enemies,
	}
	-- what it is uncovered by, from the middle out
	local slit: Frame = New "Frame" {
		Name = "Slit",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0, 1),
		panel,
	}
	local gui: ScreenGui = New "ScreenGui" {
		Name = "Leaderboard",
		DisplayOrder = DISPLAY_ORDER,
		Enabled = false,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		slit,
	}
	gui.Parent = parent

	local tween: Tween? = nil
	local isOpen, rows = false, 0
	local function slide(info: TweenInfo, width: number): Tween
		if tween then
			tween:Cancel()
		end
		local new = TweenService:Create(slit, info, { Size = UDim2.new(0, width, 1, 0) })
		tween = new
		new:Play()
		return new
	end

	-- Its size for who is in it and the screen, and open that wide.
	local function fit()
		scale.Scale = fitScale(rows)
		slide(OPEN, math.ceil(Theme.Width * scale.Scale))
	end

	local function setOpen(open: boolean)
		isOpen = open
		if open then
			gui.Enabled = true
			fit()
			return
		end
		slide(CLOSE, 0).Completed:Once(function(result)
			if result == Enum.PlaybackState.Completed then
				gui.Enabled = false
			end
		end)
	end

	local function set(view: any)
		header.set(view)
		allies.set(view.allies, view.localId)
		enemies.set(view.enemies, view.localId)
		local count = #view.allies + #view.enemies
		if count ~= rows then
			rows = count
			if isOpen then
				fit() -- someone came or went
			end
		end
	end

	return { set = set, setTime = header.setTime, setOpen = setOpen }
end

return Window
