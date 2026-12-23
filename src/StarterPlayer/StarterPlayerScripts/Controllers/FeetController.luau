-- Look down in first person and you see your own feet. The real body stays hidden; what is drawn is a fake copy of
-- the hips and legs that is moved onto the real ones every frame, so it walks, slides and jumps with the body.
-- (The arms are the viewmodel's.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PlayerBody = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PlayerBody"))

local camera = workspace.CurrentCamera
local player = Players.LocalPlayer

local COPIED = {
	"LowerTorso",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}
local TURN = CFrame.identity -- each fake part turned on the spot: CFrame.Angles(0, math.pi, 0) is half way round
local FIRST_PERSON = 4 -- studs: the camera is this close to the root part or nearer

local FeetController = {}

local folder: Folder
local pairs_: { { real: BasePart, fake: BasePart, grounded: CFrame? } } = {}
local shownFor: Model? = nil
local shownLooks: any = nil -- the agent whose looks they were copied with (Shared/AgentLooks)
local shownBody: any = nil -- which of the new bodies it wore then (Shared/PlayerBody), nil for the old one
local skin: any = nil -- that one's legs, drawn over the fakes

local function clear()
	for _, pair in pairs_ do
		pair.fake:Destroy()
	end
	if skin then
		PlayerBody.remove(skin)
		skin = nil
	end
	pairs_ = {}
	shownFor = nil
end

local function copy(real: BasePart)
	local fake = real:Clone()
	for _, child in fake:GetChildren() do
		if not (child:IsA("SpecialMesh") or child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("Texture")) then
			child:Destroy() -- joints, attachments, scripts, sounds
		end
	end
	fake.Name = real.Name .. "Fake"
	fake.Anchored = true
	fake.CanCollide = false
	fake.CanQuery = false
	fake.CanTouch = false
	fake.CastShadow = false
	fake.Massless = true
	fake.Parent = folder
	table.insert(pairs_, { real = real, fake = fake })
	return fake
end

local function build(character: Model)
	clear()
	for _, name in COPIED do
		local real = character:FindFirstChild(name)
		if real and real:IsA("BasePart") then
			copy(real).Transparency = 0
			for _, worn in real:GetChildren() do
				if worn:IsA("BasePart") and worn:GetAttribute("AgentLook") and not PlayerBody.isSkin(worn) then
					-- what the agent wears on it (the new body's own meshes are drawn by PlayerBody.legs)
					copy(worn)
				end
			end
		end
	end
	local limbs = {}
	for _, pair in pairs_ do
		if pair.real.Parent == character then
			limbs[pair.real.Name] = pair.fake
		end
	end
	skin = PlayerBody.legs(folder, character, limbs)
	shownBody = character:GetAttribute(PlayerBody.Attribute)
	shownFor = character
	shownLooks = character:GetAttribute("AgentLookOf")
end

local function update()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- our own eyes only: not a death camera, spectating or a drone
	local ours = character ~= nil
		and humanoid ~= nil
		and root ~= nil
		and humanoid.Health > 0
		and camera.CameraSubject == humanoid
		and camera.CameraType == Enum.CameraType.Custom
		and (camera.CFrame.Position - root.Position).Magnitude <= FIRST_PERSON
	if not ours then
		if shownFor then
			clear()
		end
		return
	end
	if
		shownFor ~= character
		or shownLooks ~= (character :: Model):GetAttribute("AgentLookOf")
		or shownBody ~= (character :: Model):GetAttribute(PlayerBody.Attribute)
	then
		build(character :: Model)
	end
	-- in the air the legs hold the pose they had on the ground: the jump and fall animations don't play on them
	local airborne = humanoid.FloorMaterial == Enum.Material.Air
	for _, pair in pairs_ do
		if pair.real.Parent then
			if pair.fake.Color ~= pair.real.Color then -- the agent's tint comes after the body (BodyTintController)
				pair.fake.Color = pair.real.Color
			end
			if airborne and pair.grounded then
				pair.fake.CFrame = root.CFrame * pair.grounded * TURN
			else
				pair.grounded = root.CFrame:ToObjectSpace(pair.real.CFrame)
				pair.fake.CFrame = pair.real.CFrame * TURN
			end
		end
		pair.real.LocalTransparencyModifier = 1 -- the real ones stay hidden
	end
	if skin then
		PlayerBody.pose(skin)
		PlayerBody.hideLegs(character :: Model)
	end
end

function FeetController.start(_self)
	folder = Instance.new("Folder")
	folder.Name = "FirstPersonLegs"
	folder.Parent = camera
	-- after Roblox's own camera, and the body it has just moved
	RunService:BindToRenderStep("FeetController", Enum.RenderPriority.Camera.Value + 3, update)
end

return FeetController
