-- Tints everyone's body a little toward the color of the agent they picked (Agents.All[id].Color), here on the
-- client: your own body and the puppets PuppetController draws (Shared/Bodies). Each limb goes back to the
-- StarterCharacter's own color when there is no agent. Whoever changes agent while they are alive gets the new one's
-- looks here too (Shared/AgentLooks); a new body comes with them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Agents = require(Shared:WaitForChild("Agents"))
local Bodies = require(Shared:WaitForChild("Bodies"))

local TINT = 0.3 -- how far toward the agent's color: 0 none, 1 all of it
local EVERY = 0.25 -- seconds between looks

local BodyTintController = {}

local base: { [string]: Color3 } = {} -- limb name: its StarterCharacter color

local function agentOf(body: Model): string?
	local owner = Bodies.ownerOf(body)
	if not owner and body == Players.LocalPlayer.Character then
		owner = Players.LocalPlayer
	end
	local id = owner and owner:GetAttribute("Agent")
	return if type(id) == "string" and Agents.All[id] then id else nil
end

local function tint(body: Model)
	local id = agentOf(body)
	local color = if id then Agents.All[id].Color else nil
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then -- the dead are hidden, and stay as they fell
		AgentLooks.dress(body, id)
	end
	for name, original in base do
		local part = body:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local want = if color then original:Lerp(color, TINT) else original
			if part.Color ~= want then
				part.Color = want
			end
		end
	end
end

function BodyTintController:start()
	local template = StarterPlayer:WaitForChild("StarterCharacter", 30)
	if not template then
		return
	end
	for _, part in template:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			base[part.Name] = part.Color
		end
	end
	while true do
		for _, body in Bodies.all() do
			tint(body)
		end
		task.wait(EVERY)
	end
end

return BodyTintController
