-- How characters look to us: our jump uses the game's own animation, teammates have their name over their
-- heads, and the other team can't be seen at all until the buy phase is over and the walls drop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))
local RoundController = require(script.Parent.RoundController)

local player = Players.LocalPlayer

local CharacterFxController = {}

local tags: { [Player]: BillboardGui } = {}
local hidden: { [Player]: Model } = {} -- the other team, while they can't be seen

local function setJumpAnimation(character: Model)
	local assets = ReplicatedStorage:WaitForChild("Assets", 10)
	local anims = assets and assets:FindFirstChild("Anims")
	local jump = anims and anims:FindFirstChild("Jump")
	local animate = character:WaitForChild("Animate", 10)
	local folder = animate and animate:WaitForChild("jump", 10)
	if not jump or not jump:IsA("Animation") or not folder then
		return
	end
	for _, animation in folder:GetChildren() do
		if animation:IsA("Animation") then
			animation.AnimationId = jump.AnimationId -- Animate reloads when it changes
		end
	end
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

local function show(character: Model, visible: boolean)
	local amount = if visible then 0 else 1
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = amount
		end
	end
end

local function update()
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local character = other.Character
		if character and RoundController:isMuted(other) then
			show(character, false) -- every frame, as more of them streams in
			hidden[other] = character
		elseif hidden[other] then
			show(hidden[other], true)
			hidden[other] = nil
		end

		local teammate = player.Team ~= nil and other.Team == player.Team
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

function CharacterFxController.start(_self)
	player.CharacterAdded:Connect(setJumpAnimation)
	if player.Character then
		task.spawn(setJumpAnimation, player.Character)
	end
	Players.PlayerRemoving:Connect(function(other)
		if tags[other] then
			tags[other]:Destroy()
			tags[other] = nil
		end
		hidden[other] = nil
	end)
	-- after the camera and everything else that sets how see-through things are
	RunService:BindToRenderStep("CharacterFxController", Enum.RenderPriority.Last.Value, update)
end

return CharacterFxController
