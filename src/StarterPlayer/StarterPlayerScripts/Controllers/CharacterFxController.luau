-- How characters look to us: teammates have their name over their
-- heads, and the other team can't be seen at all until the buy phase is over and the walls drop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local RoundController = require(script.Parent.RoundController)
local SmokeController = require(script.Parent.SmokeController)
local KillCamController = require(script.Parent.KillCamController)
local Bodies = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bodies"))
local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bots"))
local Held = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Held"))
local SightWalls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SightWalls"))
local byInstance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("byInstance"))
local Teams = game:GetService("Teams")

local player = Players.LocalPlayer

local CharacterFxController = {}

local tags: { [Player]: BillboardGui } = {}
-- Everything of the other team that we have hidden, while they can't be seen: exactly what has to be put back
-- (not "their character", which may be another one by then, or streamed out and in again).
local hidden: { [Player]: { [Instance]: true } } = {}

-- A faint red outline on the other team, only where we can see them (not through walls). A scan has its own,
-- stronger one through walls (AbilityAim.scanned: "ScanOutline"), as has Reaper's fog. Only one is ever drawn on a body, so
-- ours gives way to theirs.
local OUTLINE_NAME = "EnemyOutline"
local OUTLINE_COLOR = Color3.fromRGB(255, 50, 50)
local outlines: { [Player]: Highlight } = {}

local function litUp(character: Model?): boolean
	for _, name in { "ScanOutline", "FogOutline" } do
		local other = character and character:FindFirstChild(name)
		if other and other:IsA("Highlight") and other.Enabled then
			return true
		end
	end
	return false
end

local function tagFor(other: Player): BillboardGui
	local tag = tags[other]
	if tag then
		return tag
	end
	local new = Instance.new("BillboardGui")
	new.Name = `Teammate{other.UserId}`
	new.AlwaysOnTop = true
	new.Size = UDim2.fromOffset(160, 34)
	new.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	new.ResetOnSpawn = false
	UI.text(new, other.DisplayName, 13, {
		Size = UDim2.new(1, 0, 0, 16),
		TextColor3 = UI.Ours,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	UI.text(new, "▼", 12, {
		Position = UDim2.fromOffset(0, 17),
		Size = UDim2.new(1, 0, 0, 14),
		TextColor3 = UI.Ours,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	new.Parent = player:WaitForChild("PlayerGui")
	tags[other] = new
	return new
end

local function hideAway(other: Player, character: Model)
	local mine = hidden[other]
	if not mine then
		mine = {}
		hidden[other] = mine
	end
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			mine[item] = true
			if item.LocalTransparencyModifier ~= 1 then
				item.LocalTransparencyModifier = 1
			end
		end
	end
end

local function bringBack(other: Player)
	local mine = hidden[other]
	if mine then
		for item in mine do
			if item.Parent then
				(item :: any).LocalTransparencyModifier = 0
			end
		end
		hidden[other] = nil
	end
end

local function setOutline(other: Player, character: Model?, shown: boolean)
	local current = outlines[other]
	if not shown or not character then
		if current then
			current:Destroy()
			outlines[other] = nil
		end
		return
	end
	if current and current.Parent == character then
		return
	end
	if current then
		current:Destroy()
	end
	local new = Instance.new("Highlight")
	new.Name = OUTLINE_NAME
	new.DepthMode = Enum.HighlightDepthMode.Occluded
	new.FillColor = OUTLINE_COLOR
	new.FillTransparency = 0.9
	new.OutlineColor = OUTLINE_COLOR
	new.OutlineTransparency = 0.55
	new.Parent = character
	outlines[other] = new
end

-- A bot stands in here as a table with what is read of a player (see botKey).
local function updateOne(other: any, character: Model?)
	do
		if RoundController:isMuted(other) then
			if character then
				hideAway(other, character) -- every frame, as more of them streams in
			end
		else
			if hidden[other] then
				bringBack(other)
			end
			-- Whatever else is still see-through on someone we can see (say a side swap moved the buy phase's
			-- hiding to a body we no longer track) is put right, so nobody stays invisible.
			-- Not the one we are spectating: we look out of their eyes, so their arms and gun stay hidden
			-- (SpectateController), which the camera being on their head tells us.
			local head = character and character:FindFirstChild("Head")
			if character and not KillCamController.active and not (head and workspace.CurrentCamera.CameraSubject == head) then
				-- nor what someone held before they took the defuse kit out (DefuserController)
				local away = if character:FindFirstChild("DefuseKit") then Held.look(character) else nil
				for _, item in character:GetDescendants() do
					if (item:IsA("BasePart") or item:IsA("Decal")) and (item :: any).LocalTransparencyModifier == 1 and not (away and item:IsDescendantOf(away)) then
						(item :: any).LocalTransparencyModifier = 0
					end
				end
			end
		end

		local teammate = player.Team ~= nil and other.Team == player.Team
		local living = character and character:FindFirstChildOfClass("Humanoid") :: Humanoid?
		-- not while they are hidden (the buy phase): an outline would give them away
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- not through smoke either: the outline would show where they are
		local smoked = root ~= nil and SmokeController:blocks(workspace.CurrentCamera.CFrame.Position, root.Position)
		-- nor through an ability wall
		local walled = root ~= nil and SightWalls.blocks(workspace.CurrentCamera.CFrame.Position, root.Position)
		setOutline(other, character, living ~= nil and living.Health > 0 and not teammate and not smoked and not walled and not litUp(character) and not RoundController:isMuted(other))
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if teammate and head and humanoid and humanoid.Health > 0 then
			local tag = tagFor(other)
			tag.Adornee = head :: BasePart
			tag.Enabled = true
		elseif tags[other] then
			tags[other].Enabled = false
		end
	end
end

-- The same table for a bot every frame (the tables here are keyed by it), kept up with its team.
local botKeys: { [Instance]: any } = byInstance()
local function botKey(folder: Instance): any
	local key = botKeys[folder]
	if not key then
		key = { UserId = folder:GetAttribute("UserId") or 0, DisplayName = folder.Name }
		botKeys[folder] = key
	end
	local team = folder:GetAttribute("Team")
	key.Team = if type(team) == "string" then Teams:FindFirstChild(team) else nil
	return key
end

local function update()
	local live: { [any]: true } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			live[other] = true
			updateOne(other, Bodies.of(other))
		end
	end
	for _, folder in Bots.folders() do
		local key = botKey(folder)
		live[key] = true
		updateOne(key, Bots.characterOf(folder))
	end
	-- a bot that has gone (replaced, or the match is over) leaves no name tag behind
	for key, tag in tags do
		if not live[key] then
			tag:Destroy()
			tags[key] = nil
		end
	end
	for key in outlines do
		if not live[key] then
			setOutline(key, nil, false)
		end
	end
	for key in hidden do
		if not live[key] then
			hidden[key] = nil
		end
	end
end

function CharacterFxController.start(_self)
	Players.PlayerRemoving:Connect(function(other)
		if tags[other] then
			tags[other]:Destroy()
			tags[other] = nil
		end
		hidden[other] = nil
		setOutline(other, nil, false)
	end)
	-- after the camera and everything else that sets how see-through things are
	RunService:BindToRenderStep("CharacterFxController", Enum.RenderPriority.Last.Value, update)
end

return CharacterFxController
