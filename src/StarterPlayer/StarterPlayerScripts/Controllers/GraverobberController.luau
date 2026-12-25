-- Graverobber robbing the dead (Modules/GraverobberAbility), as it looks: black smoke that wells up out of the body and runs
-- into her hand. And for her, what there is to take from the body she stands over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local Audio = require(Shared:WaitForChild("Audio"))
local Bodies = require(Shared:WaitForChild("Bodies"))
local Interface = script.Parent.Parent:WaitForChild("Interface")
local AbilityAim = require(Interface:WaitForChild("Game"):WaitForChild("AbilityAim"))
local ControlHints = require(Interface:WaitForChild("Components"):WaitForChild("Hud"):WaitForChild("ControlHints"))

local PICTURE = "rbxassetid://404342776" -- SmokeVFX's
local BLACK, DARK = Color3.fromRGB(8, 7, 10), Color3.fromRGB(30, 26, 34)
local WELL = 0.3 -- seconds it wells up before it runs
local RUN = 0.65 -- seconds a strand takes to the hand
local STRANDS = 5
local EVERY = 0.09 -- seconds between them
local OWN_HAND = CFrame.new(-0.45, -0.75, -1.7) -- our own, in camera space

local player = Players.LocalPlayer
local hint: any = nil

local GraverobberController = {}

local function smoke(size: { number }, life: number, rate: number, props: { [string]: any }): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = PICTURE
	new.Color = ColorSequence.new(BLACK, DARK)
	new.LightEmission = 0
	new.LightInfluence = 1
	new.Lifetime = NumberRange.new(life * 0.7, life)
	new.Rate = rate
	new.Rotation = NumberRange.new(0, 360)
	new.RotSpeed = NumberRange.new(-60, 60)
	new.SpreadAngle = Vector2.new(180, 180)
	new.Speed = NumberRange.new(0.2, 0.8)
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size[1]), NumberSequenceKeypoint.new(0.35, size[2]), NumberSequenceKeypoint.new(1, size[3]) })
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.15, 0.35), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
	for key, value in props do
		(new :: any)[key] = value
	end
	return new
end

local function spot(at: Vector3): Attachment
	local new = Instance.new("Attachment")
	new.Name = "GraveSmoke"
	new.WorldPosition = at
	new.Parent = workspace.Terrain
	return new
end

-- Where it runs to: the left hand of whoever takes it.
local function handOf(id: number): Vector3?
	local camera = workspace.CurrentCamera
	local body = Bodies.of(id)
	if id == player.UserId and body and camera and camera.CameraSubject == body:FindFirstChildOfClass("Humanoid") then
		return (camera.CFrame * OWN_HAND).Position
	end
	local hand = body and body:FindFirstChild("LeftHand")
	return if hand and hand:IsA("BasePart") then hand.Position else nil
end

local function graverob(id: number, from: Vector3, _count: number)
	from -= Vector3.yAxis * 1.2 -- (the root's middle: the body lies lower)
	Audio.play("GraveTake", from)
	local rng = Random.new()
	local well = spot(from)
	local rising = smoke({ 0.8, 2.4, 3.2 }, 1.1, 0, { Speed = NumberRange.new(1, 3.2), Acceleration = Vector3.yAxis * 1.5, Drag = 2 })
	rising.Parent = well
	rising:Emit(18)
	local own = id == player.UserId
	local strands = {}
	for index = 1, STRANDS do
		local holder = spot(from)
		local small = if own then 0.55 else 1 -- (it comes right up to our eyes)
		local trail = smoke({ 0.4 * small, 0.95 * small, 0.2 }, 0.55, 70, { Enabled = false })
		trail.Parent = holder
		strands[index] = {
			holder = holder,
			trail = trail,
			starts = WELL * 0.5 + index * EVERY,
			bend = Vector3.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(0.8, 2.6), rng:NextNumber(-1.6, 1.6)),
			begin = from + Vector3.new(rng:NextNumber(-1, 1), 0.2, rng:NextNumber(-1, 1)),
		}
	end
	local began = os.clock()
	local last = handOf(id) or from + Vector3.yAxis * 3
	local grasp = spot(last)
	local curl = smoke({ 0.7, 0.8, 0.1 }, 0.5, 0, { Speed = NumberRange.new(0.3, 1) })
	curl.Parent = grasp
	local running: RBXScriptConnection
	running = RunService.Heartbeat:Connect(function()
		local time = os.clock() - began
		last = handOf(id) or last
		grasp.WorldPosition = last
		local going = false
		for _, strand in strands do
			local part = (time - strand.starts) / RUN
			if part < 0 then
				going = true
				continue
			elseif part >= 1 then
				if strand.trail.Enabled then
					strand.trail.Enabled = false
					curl:Emit(if own then 2 else 4)
				end
				continue
			end
			going = true
			strand.trail.Enabled = true
			local along = part * part * (3 - 2 * part)
			local middle = strand.begin:Lerp(last, 0.45) + strand.bend
			strand.holder.WorldPosition = strand.begin:Lerp(middle, along):Lerp(middle:Lerp(last, along), along)
		end
		if not going then
			running:Disconnect()
			task.delay(1.3, function()
				well:Destroy()
				grasp:Destroy()
				for _, strand in strands do
					strand.holder:Destroy()
				end
			end)
		end
	end)
end

-- What can be taken from the body beside us, over the ability bar.
local function refresh()
	local near = player:GetAttribute("GraveNear")
	local key = if player:GetAttribute("AbilityE") == "Graverob" then "E" elseif player:GetAttribute("AbilityQ") == "Graverob" then "Q" else nil
	if type(near) ~= "string" or not key or player:GetAttribute("UsingAbility") then
		hint.set(nil)
		return
	end
	local names = {}
	for _, name in string.split(near, ",") do
		table.insert(names, AbilityAim.nameOf(name))
	end
	hint.set({ { key, "TAKE " .. table.concat(names, " + ") } })
end

function GraverobberController.init(_self)
	(AbilityFx :: any).graverob = graverob
end

function GraverobberController.start(_self)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GraverobHint"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 19
	hint = ControlHints.new(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	for _, name in { "GraveNear", "UsingAbility", "AbilityE", "AbilityQ" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

return GraverobberController
