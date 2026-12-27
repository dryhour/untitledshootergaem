-- The pictures in 3D on the home page's buttons: a case and two guns on SHOP, and three of the agents on CAREER. They go in the
-- ViewportFrame called Scene that each of those has in the place's MainMenu, where the rest of the page is laid out too: the
-- buttons' places and sizes, and the other ones' pictures. The words on them are as big as the screen allows.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Parts = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("Parts"))
local PlayerBody = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerBody"))

local SCREEN = 924 -- how high the screen is that the words' sizes are for
local WORDS = { Row1Buttons = 28, Row2Buttons = 22, Row3Buttons = 22 }
local SMALLEST = 13

local V, CF = Vector3.new, CFrame.new
local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- What is on SHOP: where each is, and how many studs its longest side is. The guns are in Assets.Models.Guns.
local CASE = { long = 3.1, at = CF(-2.6, -0.35, 0.3) * turn(0, 25, 0) }
local GUNS = {
	{ name = "Kalash-200", long = 3.9, at = CF(1.2, 0.75, 0) * turn(0, 12, 6) },
	{ name = "AWPer", long = 4.2, at = CF(1.2, -0.5, 0.6) * turn(0, 12, 6) },
}
local SHOP_VIEW = { fov = 22, at = CFrame.lookAt(V(-0.4, 1.1, -9), V(-0.4, 0.05, 0)) }
-- And on CAREER: Ace, Pigeon and Recruit in front.
local AGENTS = {
	{ id = "Striker1", at = CF(1.45, 0, 1) * turn(0, -12, 0) },
	{ id = "Anchor1", at = CF(-1.45, 0, 1) * turn(0, 12, 0) },
	{ id = "Fragger2", at = CFrame.identity },
}
local CAREER_VIEW = { fov = 24, at = CFrame.lookAt(V(0, 1.75, -9.4), V(0, 1.35, 0)) }

local Home = {}

local function still(model: Instance)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
		end
	end
end

local function look(scene: ViewportFrame, view: { fov: number, at: CFrame }): WorldModel
	local camera = Instance.new("Camera")
	camera.FieldOfView = view.fov
	camera.CFrame = view.at
	camera.Parent = scene
	scene.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = scene
	return world
end

-- Puts a copy of a model at `at`, its longest side `long` and lying across.
local function put(world: WorldModel, source: Model, long: number, at: CFrame)
	local copy = source:Clone()
	still(copy)
	copy.Parent = world
	local _, size = copy:GetBoundingBox()
	copy:ScaleTo(copy:GetScale() * long / math.max(size.X, size.Y, size.Z))
	local box, now = copy:GetBoundingBox()
	local across = if now.Z >= now.X and now.Z >= now.Y then turn(0, 90, 0) else CFrame.identity
	copy:PivotTo(at * across * box:Inverse() * copy:GetPivot())
end

local function shop(scene: ViewportFrame)
	local world = look(scene, SHOP_VIEW)
	local case = ReplicatedStorage:WaitForChild("CaseMenu", 30)
	if case then
		put(world, case, CASE.long, CASE.at)
	end
	local guns = ReplicatedStorage:WaitForChild("Assets", 30)
	guns = guns and guns:FindFirstChild("Guns", true)
	for _, gun in GUNS do
		local source = guns and guns:FindFirstChild(gun.name, true)
		if source and source:IsA("Model") then
			put(world, source, gun.long, gun.at)
		end
	end
end

local function career(scene: ViewportFrame)
	local starter = StarterPlayer:WaitForChild("StarterCharacter", 30)
	if not starter then
		return
	end
	local world = look(scene, CAREER_VIEW)
	starter.Archivable = true
	for _, agent in AGENTS do
		local model = starter:Clone() :: Model
		still(model)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		model:PivotTo(agent.at)
		model.Parent = world
		PlayerBody.wear(model, PlayerBody.of(agent.id), agent.id)
		still(model) -- what it wears now, too
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Transparency = 1
		end
	end
end

function Home.start(_self)
	local main = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main")
	local rows = main:WaitForChild("Body"):WaitForChild("HomePage"):WaitForChild("LeftFloat")
	Parts.onScreen(rows, function()
		local size = workspace.CurrentCamera.ViewportSize.Y / SCREEN
		for name, words in WORDS do
			local row = rows:FindFirstChild(name)
			for _, button in if row then row:GetChildren() else {} do
				local label = button:FindFirstChild("Label", true)
				if label and label:IsA("TextLabel") then
					label.TextSize = math.max(math.round(words * size), SMALLEST)
				end
			end
		end
	end)

	if not game:IsLoaded() then
		game.Loaded:Wait() -- all the meshes have to be here
	end
	local row = rows:WaitForChild("Row2Buttons")
	for name, fill in { ShopButton = shop, CareerButton = career } do
		local button = row:FindFirstChild(name)
		local scene = button and button:FindFirstChild("Scene")
		if scene and scene:IsA("ViewportFrame") then
			fill(scene)
		end
	end
end

return Home
