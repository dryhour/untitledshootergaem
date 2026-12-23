local TweenService = game:GetService("TweenService")

local Components = script.Parent.Parent
local New = require(Components.New)
local Theme = require(script.Parent.Theme)
local Header = require(script.Parent.Header)
local TeamTable = require(script.Parent.TeamTable)

local OPEN = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local CLOSED_SCALE = 0.97
local DISPLAY_ORDER = 28
local SCREEN_SHARE = 0.85
local MAX_SCALE = 2
local DESIGN_HEIGHT = 640

local Window = {}

local function fitScale(): number
	local size = workspace.CurrentCamera.ViewportSize * SCREEN_SHARE
	return math.clamp(math.min(size.X / Theme.Width, size.Y / DESIGN_HEIGHT), 0.1, MAX_SCALE)
end

function Window.new(parent: Instance)
	local header = Header.new()
	local allies = TeamTable.new(2, "ALLIES", Theme.Ally)
	local enemies = TeamTable.new(3, "ENEMIES", Theme.Enemy)
	local margin = UDim.new(0, Theme.Margin)
	local scale: UIScale = New "UIScale" { Scale = CLOSED_SCALE }
	local panel: CanvasGroup = New "CanvasGroup" {
		Name = "Panel",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(12, 15, 20),
		BackgroundTransparency = 0.2,
		GroupTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Theme.Width, 0),
		scale,
		New "UIPadding" { PaddingLeft = margin, PaddingRight = margin, PaddingTop = margin, PaddingBottom = margin },
		New "UIListLayout" { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder },
		header,
		allies,
		enemies,
	}
	local gui: ScreenGui = New "ScreenGui" {
		Name = "Leaderboard",
		DisplayOrder = DISPLAY_ORDER,
		Enabled = false,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		panel,
	}
	gui.Parent = parent

	local tweens: { Tween } = {}
	local function animate(info: TweenInfo, transparency: number, size: number): Tween
		for _, tween in tweens do
			tween:Cancel()
		end
		tweens = {
			TweenService:Create(scale, info, { Scale = size }),
			TweenService:Create(panel, info, { GroupTransparency = transparency }),
		}
		for _, tween in tweens do
			tween:Play()
		end
		return tweens[2]
	end

	local function setOpen(open: boolean)
		local fit = fitScale()
		if open then
			if not gui.Enabled then
				scale.Scale = fit * CLOSED_SCALE
			end
			gui.Enabled = true
			animate(OPEN, 0, fit)
			return
		end
		animate(CLOSE, 1, fit * CLOSED_SCALE).Completed:Once(function(result)
			if result == Enum.PlaybackState.Completed then
				gui.Enabled = false
			end
		end)
	end

	local function set(view: any)
		header.set(view)
		allies.set(view.allies, view.localId)
		enemies.set(view.enemies, view.localId)
	end

	return { set = set, setTime = header.setTime, setOpen = setOpen }
end

return Window
