-- Your own career: its page has the matches on the left, and the three operators you play most on the right.
-- Career.title() is what the window says (Stage.window), Career.open() asks for it again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CareerStats = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CareerStats")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local New = require(components:WaitForChild("New")) :: any
local menu = components:WaitForChild("Menu")
local AgentsPlayed = require(menu:WaitForChild("AgentsPlayed")) :: any
local Kit = require(menu:WaitForChild("Kit")) :: any
local CareerView = require(components:WaitForChild("Social"):WaitForChild("CareerView")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local SHARE, SMALL_SHARE = 0.57, 0.64 -- of the window's width, for the matches; and on a phone

local player = Players.LocalPlayer

local Career = {}

local page: Frame? = nil
local view: any, card: any

function Career.build(): Frame
	if page then
		return page
	end
	view, card = CareerView.new(), AgentsPlayed.new()
	view.who(player.UserId, player.DisplayName)
	card.frame.AnchorPoint = Vector2.new(1, 0)
	local zoom = New "UIScale" {}
	local frame = Kit.holder("CareerPage", { Visible = false, Kit.holder("Root", { zoom, view.frame, card.frame }) })
	page = frame
	Stage.arranged(function()
		local inside, small = Stage.inside, Stage.small
		zoom.Scale = Stage.scale;
		(zoom.Parent :: Frame).Size = UDim2.fromOffset(inside.width, inside.height)
		view.frame.Position = UDim2.fromOffset(0, Stage.row) -- the modes are there
		local left, high = math.floor(inside.width * (if small then SMALL_SHARE else SHARE)), inside.height - Stage.row
		view.fit(left, high, small)
		card.frame.Position = UDim2.new(1, 0, 0, Stage.row)
		card.fit(inside.width - left - (if small then 10 else 40), high, small)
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
	return "Career", nil, nil, { tabs = view.tabs }
end

function Career.open()
	view.set(nil)
	Careers.get(player.UserId, function(career: any, why: string?)
		view.set(career, why or "COULDN'T LOAD YOUR CAREER")
		if career then
			card.set(CareerStats.agents(career.modes))
		end
	end)
end

function Career.xp(xp: number, most: number)
	view.xp(xp, most)
end

return Career
