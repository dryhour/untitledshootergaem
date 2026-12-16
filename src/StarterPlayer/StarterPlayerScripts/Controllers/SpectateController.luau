-- With FLAGS.TEAMS_ENABLED, what you see from dying until the next round: a moment of your own body
-- (DeathCameraController), then whoever on your team is still alive, from behind. Click for the next
-- one, right click for the last; the mouse looks around. With no teammates left it is anyone alive.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FLAGS = require(Shared:WaitForChild("FLAGS"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local DeathCameraController = require(script.Parent.DeathCameraController)
local MouseController = require(script.Parent.MouseController)
local RoundController = require(script.Parent.RoundController)

local BODY_TIME = 3 -- seconds spent on our own body first
local DISTANCE = 9 -- studs behind whoever we watch
local HEIGHT = 1.5 -- above their head
local FOLLOW = 18 -- how closely the view follows them

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local deadSince: number? = nil -- os.clock()
local target: Player? = nil
local focus: Vector3? = nil -- what the view is centred on, once we have seen someone

local context: InputContext
local label: TextLabel, hint: TextLabel

local SpectateController = {}

local function choices(): { Player }
	local team, anyone = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Alive") then
			table.insert(anyone, other)
			if other.Team == player.Team then
				table.insert(team, other)
			end
		end
	end
	local list = if #team > 0 then team else anyone
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

-- Moves on to the player `step` places along.
local function switch(step: number)
	local list = choices()
	local index = target and table.find(list, target)
	local new = if index then list[(index - 1 + step) % #list + 1] else list[1]
	if new and new ~= target then
		RoundController:watch(new) -- has the server load the map around them
	end
	target = new
end

-- Our own humanoid, once we have a living body again.
local function living(): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

-- Back to our own eyes.
local function stop(humanoid: Humanoid)
	deadSince, target, focus = nil, nil, nil
	context.Enabled = false
	label.Visible, hint.Visible = false, false
	DeathCameraController:stop()
	camera.CameraSubject = humanoid
	local flat = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then
		camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, flat.Unit) -- not looking down at the floor
	end
end

local function update(dt: number)
	-- The body comes a little before the Alive attribute does, so go by the body, or we would turn the
	-- new one's camera back to whoever we were watching.
	local humanoid = living()
	if humanoid then
		if deadSince then
			stop(humanoid)
		end
		return
	elseif player:GetAttribute("Alive") then
		return
	end
	local since = deadSince or os.clock()
	deadSince = since
	if os.clock() - since < BODY_TIME then
		return
	end

	local list = choices()
	if not target or not table.find(list, target) then
		switch(1) -- the one we watched died or left, or a teammate has come along
	end
	context.Enabled = #list > 0 and not MouseController.free
	label.Visible, hint.Visible = target ~= nil, #list > 1
	if target then
		label.Text = `SPECTATING {target.DisplayName}`
	end

	local character = target and target.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if head then
		DeathCameraController:stop()
		camera.CameraSubject = head
		local goal = head.Position + Vector3.new(0, HEIGHT, 0)
		local from = focus
		-- straight to somebody new who is far away
		focus = if from and (from - goal).Magnitude < 30 then from:Lerp(goal, 1 - math.exp(-FOLLOW * dt)) else goal
	end
	local center = focus
	if not center then
		return -- nobody to watch yet: still on our own body
	end
	-- Roblox's camera has already turned with the mouse
	local look = camera.CFrame.LookVector
	local wall = workspace:Spherecast(center, 0.4, -look * DISTANCE, GrenadeFlight.params())
	camera.CFrame = CFrame.lookAlong(center - look * (if wall then wall.Distance else DISTANCE), look)
	camera.Focus = CFrame.new(center)
end

local function text(name: string, size: number, y: number, parent: Instance): TextLabel
	local new = Instance.new("TextLabel")
	new.Name = name
	new.AnchorPoint = Vector2.new(0.5, 1)
	new.Position = UDim2.new(0.5, 0, 1, y)
	new.Size = UDim2.fromOffset(500, size + 8)
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.GothamBold
	new.TextSize = size
	new.TextColor3 = Color3.new(1, 1, 1)
	new.TextStrokeTransparency = 0.5
	new.Text = ""
	new.Visible = false
	new.Parent = parent
	return new
end

function SpectateController.init(_self)
	if not FLAGS.TEAMS_ENABLED then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpectateHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	label = text("Name", 22, -70, gui)
	hint = text("Hint", 14, -48, gui)
	hint.Text = "CLICK TO SWITCH"
	gui.Parent = player:WaitForChild("PlayerGui")

	context = Instance.new("InputContext")
	context.Name = "SpectateContext"
	context.Enabled = false
	for name, entry in
		{
			Next = { keys = { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR1 }, step = 1 },
			Previous = { keys = { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL1 }, step = -1 },
		}
	do
		local action = Instance.new("InputAction")
		action.Name = name
		for _, key in entry.keys do
			local binding = Instance.new("InputBinding")
			binding.Name = key.Name
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Parent = context
		action.Pressed:Connect(function()
			switch(entry.step)
		end)
	end
	context.Parent = script
end

function SpectateController.start(_self)
	if FLAGS.TEAMS_ENABLED then
		-- with DeathCameraController, right after Roblox's camera
		RunService:BindToRenderStep("SpectateController", Enum.RenderPriority.Camera.Value + 1, update)
	end
end

return SpectateController
