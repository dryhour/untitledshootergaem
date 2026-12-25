-- Look down in first person and you see your own feet. The real body stays hidden; what is drawn is a fake copy of
-- the hips and legs that is moved onto the real ones every frame, so it walks and slides with the body, and its feet stand
-- on the ground as theirs do (Shared/CharacterPose). In the air it goes by CharacterPose.aloft.
-- (The arms are the viewmodel's.)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CharacterPose = require(Shared:WaitForChild("CharacterPose"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local SwingController = require(script.Parent.SwingController)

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
local BACK = 0.8 -- studs they are drawn behind where they are, so looking down doesn't show where the hips end
local FIRST_PERSON = 4 -- studs: the camera is this close to the root part or nearer

local BLEND = 0.12 -- seconds the legs take from the ground's pose to the air's, and back

local FeetController = {}

local folder: Folder
-- `shown`: where it is, from the root part; `from`: where it was as we last left the ground or landed
local pairs_: { { real: BasePart, fake: BasePart, shown: CFrame?, from: CFrame? } } = {}
local wasAirborne = false
local changedAt = -math.huge -- os.clock() of that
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
	if skin then
		SwingController.draw(skin)
	end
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
	local now = os.clock()
	if airborne ~= wasAirborne then
		wasAirborne, changedAt = airborne, now
		for _, pair in pairs_ do
			pair.from = pair.shown
		end
	end
	local aloft = if airborne then CharacterPose.aloft(character :: Model) else nil
	local blend = math.clamp((now - changedAt) / BLEND, 0, 1)
	blend *= blend * (3 - 2 * blend)
	for _, pair in pairs_ do
		if pair.real.Parent then
			if pair.fake.Color ~= pair.real.Color then -- the agent's tint comes after the body (BodyTintController)
				pair.fake.Color = pair.real.Color
			end
			local at = root.CFrame:ToObjectSpace(pair.real.CFrame)
			if airborne then
				-- (what the agent wears goes with the limb it is on)
				local limb = if pair.real.Parent == character then pair.real else pair.real.Parent :: BasePart
				local place = aloft and aloft[limb.Name]
				at = if place then place * limb.CFrame:ToObjectSpace(pair.real.CFrame) else pair.shown or at
			end
			if blend < 1 and pair.from then
				at = pair.from:Lerp(at, blend)
			end
			pair.shown = at
			pair.fake.CFrame = root.CFrame * CFrame.new(0, 0, BACK) * at * TURN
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
