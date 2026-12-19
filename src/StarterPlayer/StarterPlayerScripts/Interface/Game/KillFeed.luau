-- The kill feed at the top right, under the Settings button: killer, weapon, victim, newest at the bottom.
-- Rows about you are outlined.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Hud = require(script.Parent.Hud)
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local MAX_ROWS = 5
local LIFETIME, FADE = 6, 0.5 -- seconds a row stays, then fades out over
local BACKGROUND = 0.4 -- transparency

local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(190, 190, 190)
local YOU = Color3.fromRGB(255, 220, 90)
local RED = Color3.fromRGB(255, 80, 80)

type Kill = { victim: string, victimId: number?, killer: string?, killerId: number?, weapon: string?, head: boolean }

local player = Players.LocalPlayer
local list: Frame
local rows: { Frame } = {}
local count = 0

local KillFeed = {}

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
	local row = Instance.new("Frame")
	row.Name = "Kill"
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 28)
	row.BackgroundColor3 = Color3.new(0, 0, 0)
	row.BackgroundTransparency = BACKGROUND
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = row
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row

	local order = 0
	local function add(text: string, color: Color3, size: number)
		order += 1
		local label = Instance.new("TextLabel")
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromScale(0, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = size
		label.TextColor3 = color
		label.Text = text
		label.Parent = row
	end

	local suicide = kill.killerId ~= nil and kill.killerId == kill.victimId
	if kill.killer and not suicide then
		add(kill.killer, if kill.killerId == player.UserId then YOU else WHITE, 15)
	end
	if kill.weapon then
		add(`[{kill.weapon}]`, GREY, 12)
	end
	if kill.head then
		add("HEADSHOT", RED, 11)
	end
	add(kill.victim, if kill.victimId == player.UserId then YOU else WHITE, 15)
	if suicide or not kill.killer then
		add("died", GREY, 12)
	end

	if kill.killerId == player.UserId or kill.victimId == player.UserId then
		local stroke = Instance.new("UIStroke")
		stroke.Color = if kill.victimId == player.UserId then RED else YOU
		stroke.Thickness = 1.5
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
end

function KillFeed.init(self)
	-- the rows go in MainHud.KillFeed (see Hud), or in a plain list when the design has none
	local designed = Hud.find("KillFeed")
	if designed and designed:IsA("Frame") then
		list = designed
		list.BackgroundTransparency = 1
		list.Visible = true
	else
		list = Instance.new("Frame")
		list.Name = "List"
		list.AnchorPoint = Vector2.new(1, 0)
		list.Position = UDim2.new(1, -12, 0, 54)
		list.Size = UDim2.fromOffset(500, 200)
		list.BackgroundTransparency = 1
		list.Parent = Hud.gui()
	end
	local layout = list:FindFirstChildOfClass("UIListLayout") or Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = list
	self.networker = Networker.client.new("KillFeedService", self)
end

return KillFeed
