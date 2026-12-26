-- Hands what TutorialService puts on us (attributes) to TutorialHud, which shows it: a line, waypoints and keys. It also turns
-- our view the way to go whenever we appear, or are put back.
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
local ContentController = require(script.Parent:WaitForChild("ContentController"))
local Interface = script.Parent.Parent:WaitForChild("Interface")
local TutorialHud = require(Interface:WaitForChild("Game"):WaitForChild("TutorialHud"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local TutorialController = {}

-- Turns our view the way the server has turned our new body, which goes by the view and not the other way round.
local function face(character: Model)
	local deadline = os.clock() + 10
	while player:GetAttribute("InTutorial") and player.Character == character and os.clock() < deadline do
		local facing = character:GetAttribute("TutorialFacing") :: Vector3?
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if facing and humanoid and camera.CameraType == Enum.CameraType.Custom and camera.CameraSubject == humanoid then
			for _ = 1, 10 do -- (Roblox's camera may still be settling)
				camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, facing)
				RunService.Heartbeat:Wait()
			end
			return
		end
		RunService.Heartbeat:Wait()
	end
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
	player.CharacterAdded:Connect(face)
	player:GetAttributeChangedSignal("TutorialReset"):Connect(function() -- put back to try again
		if player.Character then
			face(player.Character)
		end
	end)
	if player.Character then
		task.spawn(face, player.Character)
	end
	TutorialHud.start()
	-- once the view is where it will be drawn from
	RunService:BindToRenderStep("TutorialHud", Enum.RenderPriority.Camera.Value + 3, function()
		if not player:GetAttribute("InTutorial") then
			TutorialHud.update(nil)
			return
		end
		local foes = {}
		for _, enemy in CollectionService:GetTagged("TutorialEnemy") do
			local humanoid = enemy:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 and enemy:GetAttribute("Coming") and enemy:IsDescendantOf(workspace) then
				table.insert(foes, enemy)
			end
		end
		local ends = player:GetAttribute("TutorialEnds") :: number?
		TutorialHud.update({
			step = player:GetAttribute("TutorialStep") :: number?,
			steps = player:GetAttribute("TutorialSteps") :: number?,
			left = if ends then math.max(ends - workspace:GetServerTimeNow(), 0) else nil,
			say = player:GetAttribute("TutorialSay") :: string?,
			theirs = player:GetAttribute("TutorialTheirs") :: string?,
			go = player:GetAttribute("TutorialGo") :: Vector3?,
			cue = player:GetAttribute("TutorialCue") :: string?,
			foes = foes,
		})
	end)

	if FLAGS.MODE == "tutorial" then -- the tutorial's own server waits until we can see it
		ContentController:wait()
		Networker.client.new("TutorialService", self):fire("ready")
	end
end

return TutorialController
