-- The tutorial's words on screen (TutorialService puts them on us as attributes): which exercise and how long it has
-- left, what to do, and how it is going. {Reload} and the like become the key of that binding.
-- Its defenders (tagged TutorialEnemy) are plain dummies until they are dressed and posed here, as players' bodies are.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local ContentController = require(script.Parent:WaitForChild("ContentController"))
local Interface = script.Parent.Parent:WaitForChild("Interface")
local Parts = require(Interface:WaitForChild("Components"):WaitForChild("Parts"))
local Notice = require(Interface:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("Notice"))

local player = Players.LocalPlayer

local TutorialController = {}

local function words(name: string): string?
	local text = player:GetAttribute(name) :: string?
	return text and (string.gsub(text, "{(%w+)}", function(id)
		return Keybinds.label(id)
	end))
end

local function dress(enemy: Instance)
	if not enemy:IsA("Model") then
		return
	end
	CharacterPose.add(enemy, function()
		return 0 -- looking level
	end)
	enemy.Destroying:Once(function()
		CharacterPose.remove(enemy)
	end)
	for _ = 1, 40 do
		local humanoid = enemy:FindFirstChildOfClass("Humanoid")
		if not enemy.Parent or (humanoid and humanoid.Health <= 0) then
			return
		end
		if AgentLooks.dress(enemy, enemy:GetAttribute("Agent") :: string?) then
			return
		end
		task.wait(0.25) -- its looks aren't here yet
	end
end

function TutorialController.start(self)
	CollectionService:GetInstanceAddedSignal("TutorialEnemy"):Connect(dress)
	for _, enemy in CollectionService:GetTagged("TutorialEnemy") do
		task.spawn(dress, enemy)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Tutorial"
	gui.DisplayOrder = 30
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	local function line(name: string, y: number, width: number): any
		local notice = Notice.new(name, y)
		local shape = notice.frame:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
		Parts.onScreen(notice.frame, function()
			-- on a phone they are higher for the screen, to be read, and between the minimap and the buttons
			local small = Parts.compact()
			local long = small and width > 0.5 -- the instructions: two lines, so higher
			local lower = if long then 0.022 elseif y > 0.2 then 0.045 else 0
			notice.frame.Size = if small then UDim2.fromScale(math.min(width * 1.1, 0.68), if long then 0.125 else 0.085) else UDim2.fromScale(width, 0.06)
			notice.frame.Position = UDim2.fromScale(if small then 0.445 else 0.5, if small then 0.16 + (y - 0.08) * 1.25 + lower else y)
			shape.AspectRatio = if long then 10.5 else 10
		end)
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
