-- A health bar over each living teammate's head, bots too, seen through walls, for whoever has the Stim Pistol out: who
-- needs a dart, and how badly. Just over their name (CharacterFxController).
--   TeamHealth.step(): every frame while it should show; TeamHealth.hide(): away with them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local Bots = require(Shared:WaitForChild("Bots"))

local FULL = Color3.fromHex("8FE3B4") -- the darts' green
local HALF = Color3.fromHex("FFC24A")
local LOW = Color3.fromHex("FF4A4A")

local player = Players.LocalPlayer

local TeamHealth = {}

type Bar = { gui: BillboardGui, fill: Frame, words: TextLabel }
local bars: { [Model]: Bar } = {}

local function barFor(character: Model): Bar
	local bar = bars[character]
	if bar then
		return bar
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TeamHealth"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(110, 70) -- around the middle of the name's own, so the top of it is over that
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.AnchorPoint = Vector2.new(0.5, 0)
	back.Position = UDim2.new(0.5, 0, 0, 4)
	back.Size = UDim2.new(1, 0, 0, 12)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BackgroundTransparency = 0.4
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Position = UDim2.fromOffset(2, 2)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local words = Instance.new("TextLabel")
	words.Name = "Health"
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.RobotoCondensed
	words.TextSize = 12
	words.TextColor3 = Color3.new(1, 1, 1)
	words.TextStrokeTransparency = 0.3
	words.Size = UDim2.fromScale(1, 1)
	words.ZIndex = 2
	words.Parent = back
	gui.Parent = player:WaitForChild("PlayerGui")
	local new = { gui = gui, fill = fill, words = words }
	bars[character] = new
	return new
end

local function show(character: Model?, live: { [Model]: true })
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not head or not humanoid or humanoid.Health <= 0 or humanoid.MaxHealth <= 0 then
		return
	end
	live[character] = true
	local bar = barFor(character)
	local part = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	bar.gui.Adornee = head :: BasePart
	bar.fill.Size = UDim2.new(part, -4 * part, 1, -4)
	bar.fill.BackgroundColor3 = if part > 0.5 then HALF:Lerp(FULL, (part - 0.5) * 2) else LOW:Lerp(HALF, part * 2)
	bar.words.Text = tostring(math.ceil(humanoid.Health))
end

function TeamHealth.step()
	local live: { [Model]: true } = {}
	if player.Team then
		for _, other in Players:GetPlayers() do
			if other ~= player and other.Team == player.Team then
				show(Bodies.of(other), live)
			end
		end
		for _, folder in Bots.folders() do
			local team = folder:GetAttribute("Team")
			if type(team) == "string" and Teams:FindFirstChild(team) == player.Team then
				show(Bots.characterOf(folder), live)
			end
		end
	end
	for character, bar in bars do
		if not live[character] then
			bar.gui:Destroy()
			bars[character] = nil
		end
	end
end

function TeamHealth.hide()
	for _, bar in bars do
		bar.gui:Destroy()
	end
	table.clear(bars)
end

return TeamHealth
