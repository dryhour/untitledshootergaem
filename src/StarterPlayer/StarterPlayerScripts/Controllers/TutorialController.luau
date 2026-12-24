-- The tutorial's words on screen (TutorialService puts them on us as attributes): which exercise and how long it has
-- left, what to do, and how it is going. {Reload} and the like become the key of that binding.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local ContentController = require(script.Parent:WaitForChild("ContentController"))
local Interface = script.Parent.Parent:WaitForChild("Interface")
local Notice = require(Interface:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("Notice"))

local player = Players.LocalPlayer

local TutorialController = {}

local function words(name: string): string?
	local text = player:GetAttribute(name) :: string?
	return text and (string.gsub(text, "{(%w+)}", function(id)
		return Keybinds.label(id)
	end))
end

function TutorialController.start(self)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tutorial"
	gui.DisplayOrder = 30
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	local function line(name: string, y: number, width: number): any
		local notice = Notice.new(name, y)
		notice.frame.Size = UDim2.fromScale(width, 0.06)
		notice.frame.Parent = gui
		return notice
	end
	local title = line("Title", 0.08, 0.3)
	local body = line("Body", 0.15, 0.6)
	local note = line("Note", 0.22, 0.35)
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		local heading = words("TutorialTitle")
		local ends = player:GetAttribute("TutorialEnds") :: number?
		if heading and ends then
			heading ..= `   {math.max(math.ceil(ends - workspace:GetServerTimeNow()), 0)}s`
		end
		title.set(heading)
		body.set(words("TutorialText"))
		note.set(words("TutorialNote"))
	end)

	if FLAGS.MODE == "tutorial" then -- the tutorial's own server waits until we can see it
		ContentController:wait()
		Networker.client.new("TutorialService", self):fire("ready")
	end
end

return TutorialController
