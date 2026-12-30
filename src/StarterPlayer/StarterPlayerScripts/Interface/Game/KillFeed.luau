-- The kill feed at the top right, under the Settings button: killer, weapon, victim, newest at the bottom.
-- Rows about you are outlined. It keeps to the room between the Settings button, the top bar and the loadout: no wider
-- than the gap beside the top bar, and when the rows reach the loadout the oldest goes. On a phone the buttons are there, so
-- it is on the left, under the health bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatReport = require(script.Parent.CombatReport)
local Hud = require(script.Parent.Hud)
local MultiKill = require(script.Parent.MultiKill)
local RoundResult = require(script.Parent.RoundResult)
local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds"))
local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local MAX_ROWS = 5
local ACE = 5 -- kills in a round: the banner at its end is about whoever on our team did it (RoundResult)
local THUMBSTICK = 0.75 -- how far down a phone's screen the thumbstick begins
local LIFETIME, FADE = 6, 0.5 -- seconds a row stays, then fades out over
local BACKGROUND = 0.4 -- transparency
local SMALL = 0.75 -- how big the rows are on a phone
local GAP = 6 -- pixels under the Settings button, and kept clear of the top bar and the loadout

local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(190, 190, 190)
local YOU = Color3.fromRGB(255, 220, 90)
local RED = Color3.fromRGB(255, 80, 80)

type Kill = { victim: string, victimId: number?, killer: string?, killerId: number?, by: number?, team: string?, weapon: string?, head: boolean, streak: number? }

local player = Players.LocalPlayer
local list: Frame
local rows: { Frame } = {}
local count = 0

local KillFeed = {
	watching = nil :: (() -> number?)?, -- the UserId of whoever we look out of, a bot's too (SpectateController)
}

local function remove(row: Frame)
	local i = table.find(rows, row)
	if i then
		table.remove(rows, i)
		row:Destroy()
	end
end

local function fade(row: Frame)
	local info = TweenInfo.new(FADE)
	TweenService:Create(row, info, { BackgroundTransparency = 1 }):Play()
	for _, item in row:GetDescendants() do
		if item:IsA("TextLabel") then
			TweenService:Create(item, info, { TextTransparency = 1 }):Play()
		elseif item:IsA("UIStroke") then
			TweenService:Create(item, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(FADE, remove, row)
end

local function build(kill: Kill): Frame
	local phone = Parts.compact()
	local big = if phone then SMALL else Parts.pixels()
	local row = Instance.new("Frame")
	row.Name = "Kill"
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, math.round(28 * big))
	row.BackgroundColor3 = Color3.new(0, 0, 0)
	row.BackgroundTransparency = BACKGROUND
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	local widest = Instance.new("UISizeConstraint")
	widest.MaxSize = Vector2.new(math.max(list.AbsoluteSize.X, 1), math.huge)
	widest.Parent = row
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10 * big)
	padding.PaddingRight = UDim.new(0, 10 * big)
	padding.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8 * big)
	layout.Parent = row

	local order = 0
	-- `name`: a player's name, which gets shorter (ending in "...") when the row is too wide for the room it has
	-- `shrink`: this gets shorter in the names' place
	local function add(text: string, color: Color3, size: number, name: boolean?, shrink: boolean?)
		order += 1
		local label = Instance.new("TextLabel")
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromScale(0, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = math.round(size * big)
		label.TextColor3 = color
		label.Text = text
		if name and phone then -- as long as it is, up to its share of the row
			label.TextTruncate = Enum.TextTruncate.AtEnd
			local most = Instance.new("UISizeConstraint")
			most.MaxSize = Vector2.new(workspace.CurrentCamera.ViewportSize.X * 0.125, math.huge)
			most.Parent = label
		elseif name or shrink then
			label.TextTruncate = Enum.TextTruncate.AtEnd
			local flex = Instance.new("UIFlexItem")
			flex.FlexMode = Enum.UIFlexMode.Shrink
			flex.Parent = label
		end
		label.Parent = row
	end

	local suicide = kill.killerId ~= nil and kill.killerId == kill.victimId
	if kill.killer and not suicide then
		add(kill.killer, if kill.killerId == player.UserId then YOU else WHITE, 15, true)
	end
	if kill.weapon then
		add(`[{kill.weapon}]`, GREY, 12, false, phone) -- (on a phone there isn't room for a long one)
	end
	if kill.head then
		add(if phone then "HS" else "HEADSHOT", RED, 11)
	end
	add(kill.victim, if kill.victimId == player.UserId then YOU else WHITE, 15, true)
	if suicide or not kill.killer then
		add("died", GREY, 12)
	end

	if kill.killerId == player.UserId or kill.victimId == player.UserId then
		local stroke = Instance.new("UIStroke")
		stroke.Color = if kill.victimId == player.UserId then RED else YOU
		stroke.Thickness = 1.5 * big
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner -- inside the box, so it doesn't reach past it
		stroke.Parent = row
	end
	return row
end

-- Called by KillFeedService.
function KillFeed.killed(_self, kill: Kill)
	if #rows >= MAX_ROWS then
		remove(rows[1])
	end
	local row = build(kill)
	count += 1
	row.LayoutOrder = count
	row.Parent = list
	table.insert(rows, row)
	task.delay(LIFETIME, fade, row)
	local watched = KillFeed.watching and KillFeed.watching()
	if kill.streak and (kill.killerId == player.UserId or (watched ~= nil and kill.by == watched)) then
		MultiKill.show(kill.streak, kill.weapon == "KNIFE", kill.head)
	end
	if kill.streak == ACE and kill.killer then
		if FLAGS.TEAMS_ENABLED then
			if player.Team and kill.team == player.Team.Name then -- (the other team's isn't ours to celebrate)
				RoundResult.ace(kill.killer)
			end
		elseif FLAGS.testing() and kill.killerId == player.UserId then -- there are no rounds to end: to see it all the same
			RoundResult.ace(kill.killer)
			RoundResult.show(true, "ROUND WON", "DEFENDERS ELIMINATED")
		end
	end
end

-- No row wider than `width`, and no more of them than fit: the oldest goes.
local function keepTo(width: number)
	for _, row in rows do
		local widest = row:FindFirstChildOfClass("UISizeConstraint")
		if widest then
			widest.MaxSize = Vector2.new(math.max(width, 1), math.huge)
		end
	end
	list.ClipsDescendants = true
	local layout = list:FindFirstChildOfClass("UIListLayout")
	while layout and #rows > 1 and layout.AbsoluteContentSize.Y > list.AbsoluteSize.Y do
		remove(rows[1])
	end
end

-- Keeps the feed under the Settings button, beside the top bar and above the loadout, as the screen changes.
local function place()
	local playerGui = player:FindFirstChild("PlayerGui")
	local settings = playerGui and playerGui:FindFirstChild("SettingsGui")
	local button = settings and settings:FindFirstChild("SettingsButton") :: GuiObject?
	if not button or not list.Parent then
		return
	end
	local parts = Hud.parts()
	local layout = list:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	local left = Parts.compact() and Keybinds.device() == "Touch"
	layout.HorizontalAlignment = if left then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Right
	if left then
		local vitals = parts.vitals.frame :: GuiObject
		local screen = list.Parent :: ScreenGui
		local corner = vitals.AbsolutePosition + Vector2.new(0, vitals.AbsoluteSize.Y + GAP)
		local shift = corner - list.AbsolutePosition
		list.AnchorPoint = Vector2.new(0, 0)
		list.Position += UDim2.fromOffset(math.round(shift.X), math.round(shift.Y))
		local height = screen.AbsolutePosition.Y + screen.AbsoluteSize.Y * THUMBSTICK - corner.Y
		list.Size = UDim2.new(0.36, 0, 0, math.max(height, 0))
		keepTo(screen.AbsoluteSize.X * 0.34)
		return
	end
	local right = button.AbsolutePosition.X + button.AbsoluteSize.X
	local top = button.AbsolutePosition.Y + button.AbsoluteSize.Y + GAP
	-- (both GUIs give where things are on the same screen, so the feed is moved by how far off it is now)
	local at = list.AbsolutePosition + Vector2.new(list.AbsoluteSize.X, 0)
	local shift = Vector2.new(right, top) - at
	local topBar = parts.topBar.frame :: GuiObject
	local width = right - GAP * 2 - (topBar.AbsolutePosition.X + topBar.AbsoluteSize.X)
	local loadout = parts.loadout.frame :: GuiObject
	local screen = list.Parent :: ScreenGui
	local bottom = if loadout.Visible then loadout.AbsolutePosition.Y - GAP else screen.AbsoluteSize.Y * 0.5
	bottom = math.min(bottom, (CombatReport.top() or math.huge) - GAP)
	local height = bottom - (list.AbsolutePosition.Y + shift.Y)
	list.AnchorPoint = Vector2.new(1, 0)
	list.Position += UDim2.fromOffset(math.round(shift.X), math.round(shift.Y))
	list.Size = UDim2.fromOffset(math.max(width, 0), math.max(height, 0))
	keepTo(width)
end

function KillFeed.init(self)
	list = Hud.parts().killFeed
	self.networker = Networker.client.new("KillFeedService", self)
	RunService.Heartbeat:Connect(place)
end

return KillFeed
