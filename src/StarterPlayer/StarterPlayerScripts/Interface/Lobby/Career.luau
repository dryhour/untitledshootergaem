-- Your own career: its page has the matches on the left, and the agent you play most standing on the right, over how much
-- you play each of them. Career.title() is what the window says (Stage.window), Career.open() asks for it again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CareerStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CareerStats")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local menu = components:WaitForChild("Menu")
local AgentsPlayed = require(menu:WaitForChild("AgentsPlayed")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local Standing = require(menu:WaitForChild("Standing")) :: any
local CareerView = require(components:WaitForChild("Social"):WaitForChild("CareerView")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local SHARE = 0.6 -- of the window's width

local player = Players.LocalPlayer

local Career = {}

local page: Frame? = nil
local view: any, card: any, standing: any

function Career.build(): Frame
	if page then
		return page
	end
	view, card = CareerView.new(), AgentsPlayed.new()
	view.who(player.UserId, player.DisplayName)
	card.frame.AnchorPoint = Vector2.new(1, 1)
	local zoom = New "UIScale" {}
	local frame = Kit.holder("CareerPage", { Visible = false, Kit.holder("Root", { zoom, view.frame, card.frame }) })
	page = frame
	standing = Standing.new(Stage.shades)
	local function see()
		standing.show(frame.Visible and card.frame.Visible and not Stage.small)
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(see)
	card.frame:GetPropertyChangedSignal("Visible"):Connect(see)
	Stage.arranged(function()
		local inside, small = Stage.inside, Stage.small
		zoom.Scale = Stage.scale;
		(zoom.Parent :: Frame).Size = UDim2.fromOffset(inside.width, inside.height)
		view.frame.Position = UDim2.fromOffset(0, Stage.row) -- the modes are there
		view.fit(if small then inside.width else math.floor(inside.width * SHARE), inside.height - Stage.row, small)
		card.frame.Position = UDim2.fromScale(1, 1)
		local list = card.frame:FindFirstChildOfClass("UIScale") or New "UIScale" { Parent = card.frame }
		local room = inside.width * (1 - SHARE) - 90
		list.Scale = if small then 0 else math.min(room / AgentsPlayed.SIZE.X, 1) -- a phone has no room for it
		local screen = Stage.shades.AbsoluteSize
		standing.fit((inside.x + inside.width - room / 2) * Stage.scale + (screen.X - Stage.width * Stage.scale) / 2, (room + 80) * Stage.scale, screen.Y * 0.9)
		see()
	end)
	New "ScreenGui" {
		Name = "Career",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		frame,
	}
	return frame
end

function Career.title(): (string, string?, any, any)
	return "Career", nil, nil, { tabs = view.tabs, share = if Stage.small then 1 else SHARE }
end

function Career.open()
	view.set(nil)
	Careers.get(player.UserId, function(career: any, why: string?)
		view.set(career, why or "COULDN'T LOAD YOUR CAREER")
		if career then
			local played = CareerStats.agents(career.modes)
			if played[1] then
				standing.set(played[1].agent)
			end
			card.set(played)
		end
	end)
end

function Career.xp(xp: number, most: number)
	view.xp(xp, most)
end

return Career
