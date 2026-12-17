-- The map in the top left, seen from above, with a dot for everyone our side can see and a square for the
-- bomb (MinimapService decides what that is). The picture is the server's copy of the map, in a viewport.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("WhiteUI"))

local SIZE = 220 -- pixels across
local FOV = 8 -- narrow and far away, so there is next to no perspective
local STALE = 1 -- seconds without news and the dots go

local player = Players.LocalPlayer

local Minimap = {}

local holder: Frame
local pool: { Frame } = {}
local middle = Vector3.zero
local span = 1 -- studs across the picture
local heard = 0

-- Where on the map picture a spot in the world is. North (-Z) is at the top.
local function place(position: Vector3): UDim2
	return UDim2.fromScale(
		math.clamp(0.5 + (position.X - middle.X) / span, 0.02, 0.98),
		math.clamp(0.5 + (position.Z - middle.Z) / span, 0.02, 0.98)
	)
end

local function dot(index: number): Frame
	local existing = pool[index]
	if existing then
		return existing
	end
	local new = Instance.new("Frame")
	new.AnchorPoint = Vector2.new(0.5, 0.5)
	new.BorderSizePixel = 0
	new.ZIndex = 3
	new.Parent = holder
	UI.corner(new, 8)
	UI.stroke(new, Color3.new(0, 0, 0), 1)
	pool[index] = new
	return new
end

function Minimap.set(allies: { any }, enemies: { any }, bomb: Vector3?)
	if not holder then
		return
	end
	heard = os.clock()
	local used = 0
	local function add(position: Vector3, color: Color3, size: number, square: boolean?)
		used += 1
		local frame = dot(used)
		frame.Position = place(position)
		frame.Size = UDim2.fromOffset(size, size)
		frame.BackgroundColor3 = color
		frame.Rotation = if square then 45 else 0
		frame.ZIndex = if square then 2 else 3
		local corner = frame:FindFirstChildOfClass("UICorner") :: UICorner
		corner.CornerRadius = UDim.new(0, if square then 1 else 8)
		frame.Visible = true
	end
	for _, ally in allies do
		add(ally.position, if ally.id == player.UserId then UI.White else UI.Ours, if ally.id == player.UserId then 10 else 8)
	end
	for _, enemy in enemies do
		add(enemy.position, UI.Theirs, 8)
	end
	if bomb then
		add(bomb, Color3.fromRGB(255, 200, 40), 9, true)
	end
	for i = used + 1, #pool do
		pool[i].Visible = false
	end
end

local function draw(model: Model)
	local viewport = Instance.new("ViewportFrame")
	viewport.BackgroundTransparency = 1
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.Ambient = Color3.fromRGB(190, 190, 190)
	viewport.LightColor = Color3.fromRGB(120, 120, 120)
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.3)
	model:Clone().Parent = viewport
	local cframe, size = model:GetBoundingBox()
	middle = cframe.Position
	span = math.max(size.X, size.Z) * 1.04
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local height = span / 2 / math.tan(math.rad(FOV / 2))
	camera.CFrame = CFrame.lookAt(middle + Vector3.yAxis * height, middle, -Vector3.zAxis)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Parent = holder
end

function Minimap.start(_self)
	local gui = UI.gui("Minimap", 3, player:WaitForChild("PlayerGui"))
	holder = UI.panel(gui, { Position = UDim2.fromOffset(16, 64), Size = UDim2.fromOffset(SIZE, SIZE) })
	holder.BackgroundColor3 = Color3.fromRGB(25, 28, 34)
	holder.BackgroundTransparency = 0.2
	holder.Visible = false
	local model = ReplicatedStorage:WaitForChild("MinimapMap", 30)
	if model then
		draw(model :: Model)
	end
	while true do
		holder.Visible = os.clock() - heard < STALE
		task.wait(0.2)
	end
end

return Minimap
