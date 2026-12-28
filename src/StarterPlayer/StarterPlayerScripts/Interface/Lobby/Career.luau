-- Your own career: its page has the matches on the left, and leaves you standing on the right (MenuCharacter), over the
-- agents you play most. Career.title() is what the window says (Stage.window), Career.open() asks for it again.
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

local SHARE = 0.675 -- of the window's width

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
	card.frame.AnchorPoint = Vector2.new(1, 1)
	local zoom = New "UIScale" {}
	local frame = Kit.holder("CareerPage", { Visible = false, Kit.holder("Root", { zoom, view.frame, card.frame }) })
	page = frame
	Stage.arranged(function()
		local inside, small = Stage.inside, Stage.small
		zoom.Scale = Stage.scale;
		(zoom.Parent :: Frame).Size = UDim2.fromOffset(inside.width, inside.height)
		local pad = 24 -- between the window's edge and its inside
		view.fit(if small then inside.width else math.floor((inside.width + pad * 2) * SHARE) - pad * 2, inside.height, small)
		card.frame.Position = UDim2.new(1, 0, 1, pad)
		local list = card.frame:FindFirstChildOfClass("UIScale") or New "UIScale" { Parent = card.frame }
		local room = (inside.width + pad * 2) * (1 - SHARE) - pad * 2
		list.Scale = if small then 0 else math.min(room / AgentsPlayed.SIZE.X, 1) -- a phone has no room for it
	end)
	New "ScreenGui" {
		Name = "Career",
		DisplayOrder = 1,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
		frame,
	}
	return frame
end

function Career.title(): (string, string?, any, any)
	return "Career", nil, nil, { tabs = view.tabs, right = true, share = if Stage.small then 1 else SHARE }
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
