-- For testing, with the admin command "toggle esp": every enemy is outlined through walls, with their name, health
-- and how far off they are. In the buy phase their bodies aren't drawn (CharacterFxController), so there is only the
-- text. toggleServer puts a copy on the client of whoever asked for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bots = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bots"))

local STEP = "Esp"
local RIVAL = "EnemyOutline" -- the game's own outline (CharacterFxController): of two, the last one put in is drawn
local FILL = Color3.fromRGB(255, 70, 70)
local OUTLINE = Color3.new(1, 1, 1)

type Mark = { highlight: Highlight, label: TextLabel, rival: Instance? }

local player = Players.LocalPlayer
local marks: { [Model]: Mark } = {}

local screen = script.Parent :: ScreenGui
screen.ScreenInsets = Enum.ScreenInsets.None -- so places on it are places in the camera's view

-- What to call a body: a player's name, a bot's, or the model's for a dummy.
local function nameOf(character: Model): string
	local owner = Players:GetPlayerFromCharacter(character)
	if owner then
		return owner.DisplayName
	end
	for _, folder in Bots.folders() do
		if Bots.characterOf(folder) == character then
			return (folder:GetAttribute("DisplayName") or folder.Name) :: string
		end
	end
	return character.Name
end

local function newMark(): Mark
	local highlight = Instance.new("Highlight")
	highlight.Name = "EspOutline"
	highlight.FillColor = FILL
	highlight.FillTransparency = 0.6
	highlight.OutlineColor = OUTLINE
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.fromOffset(200, 32)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = OUTLINE
	label.TextStrokeTransparency = 0.3
	label.Parent = screen
	return { highlight = highlight, label = label, rival = nil }
end

local function remove(character: Model)
	local mark = marks[character]
	marks[character] = nil
	mark.highlight:Destroy()
	mark.label:Destroy()
end

-- The living enemies: players, bots and the target dummies.
local function enemies(): { [Model]: BasePart }
	local all = Bots.allCharacters()
	for _, dummy in CollectionService:GetTagged("Dummy") do
		if dummy:IsA("Model") and dummy:IsDescendantOf(workspace) then
			table.insert(all, dummy)
		end
	end
	local mine = player.Character
	local team = Bots.teamOf(mine) or (if player.Team then player.Team.Name else nil)
	local found = {}
	for _, character in all do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local head = character:FindFirstChild("Head")
		local friend = team ~= nil and Bots.teamOf(character) == team
		if character ~= mine and not friend and humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then
			found[character] = head
		end
	end
	return found
end

-- after everything that moves the camera
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, function()
	if (script.Parent :: Instance):GetAttribute("Off") then -- turned off
		RunService:UnbindFromRenderStep(STEP)
		for character in marks do
			remove(character)
		end
		return
	end
	local camera = workspace.CurrentCamera
	local found = enemies()
	for character in marks do
		if not found[character] then
			remove(character) -- dead, gone or on our team now
		end
	end
	for character, head in found do
		local mark = marks[character]
		if not mark then
			mark = newMark()
			marks[character] = mark
		end
		local rival = character:FindFirstChild(RIVAL)
		if mark.highlight.Parent ~= character or mark.rival ~= rival then
			mark.rival = rival
			mark.highlight.Parent = nil
			mark.highlight.Parent = character
		end
		local at = camera:WorldToViewportPoint(head.Position + Vector3.yAxis)
		mark.label.Visible = at.Z > 0
		mark.label.Position = UDim2.fromOffset(at.X, at.Y)
		local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
		local studs = math.round((head.Position - camera.CFrame.Position).Magnitude)
		mark.label.Text = `{nameOf(character)}\n{math.ceil(humanoid.Health)} HP  ·  {studs} studs`
	end
end)
