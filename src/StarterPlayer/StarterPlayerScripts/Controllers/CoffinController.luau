-- Graverobber's coffin wall (Modules/CoffinWall), as every screen draws it: it pushes up out of the floor like a grave being
-- opened, dirt pouring off it, a broken coffin with bones and skulls in it; it falls to pieces when it has been shot enough,
-- or sinks back when she takes it up again.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx")) :: any
local Config = require(Shared:WaitForChild("AbilityConfig")).Coffin
local GadgetLooks = require(Shared:WaitForChild("GadgetLooks"))

local TAG = "CoffinWall"
local PUFF = "rbxassetid://404342776" -- SmokeVFX's
local EARTH, DUST = Color3.fromRGB(74, 54, 38), Color3.fromRGB(128, 104, 80)
local GRAVITY = 70
local LIES = 3.5 -- seconds the pieces lie there
local PIECES = { "CoffinChunkA", "CoffinChunkB", "CoffinChunkC", "CoffinChunkA", "CoffinChunkB", "CoffinChunkC", "CoffinChunkB", "CoffinChunkC", "CoffinPlank", "CoffinPlank", "CoffinPlank", "CoffinPlank", "Skull", "Skull", "Bone", "Bone", "Bone", "Bone", "Bone" }

local CoffinController = {}

local looks: { [Instance]: { MeshPart } } = {} -- the wall over each of the server's blocks
local rng = Random.new()

local function home(): Folder
	local folder = workspace:FindFirstChild("CoffinWalls")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CoffinWalls"
		folder.Parent = workspace
	end
	return folder :: Folder
end

-- An unseen box for dirt and dust to come out of.
local function source(frame: CFrame, size: Vector3): Part
	local box = Instance.new("Part")
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.CastShadow = true, false, false, false, false
	box.Transparency = 1
	box.Size, box.CFrame = size, frame
	box.Parent = home()
	return box
end

-- Clods of earth: small, dark, thrown up and falling back.
local function clods(parent: Instance): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = PUFF
	new.Color = ColorSequence.new(EARTH)
	new.LightInfluence, new.LightEmission = 1, 0
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3, 0.12), NumberSequenceKeypoint.new(1, 0.2, 0.1) })
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.1), NumberSequenceKeypoint.new(1, 1) })
	new.Lifetime = NumberRange.new(0.5, 0.95)
	new.Speed = NumberRange.new(6, 15)
	new.SpreadAngle = Vector2.new(38, 38)
	new.Acceleration = Vector3.yAxis * -45
	new.Rotation, new.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-200, 200)
	new.EmissionDirection = Enum.NormalId.Top
	new.Rate = 0
	new.Parent = parent
	return new
end

local function dust(parent: Instance, size: number, life: number): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	new.Texture = PUFF
	new.Color = ColorSequence.new(DUST, EARTH)
	new.LightInfluence, new.LightEmission = 1, 0
	new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 1) })
	new.Lifetime = NumberRange.new(life * 0.6, life)
	new.Speed = NumberRange.new(1, 4)
	new.Drag = 2
	new.SpreadAngle = Vector2.new(70, 70)
	new.Rotation, new.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
	new.EmissionDirection = Enum.NormalId.Top
	new.Rate = 0
	new.Parent = parent
	return new
end

-- The wall's models, and where they go in one of `size` with its foot at `foot`.
local function models(): { MeshPart }
	local made = {}
	for which = 1, GadgetLooks.COFFINS do
		local model = GadgetLooks.model("CoffinWall")
		if model then
			model.Anchored = true
			made[which] = model
		end
	end
	return made
end

local function put(wall: { MeshPart }, foot: CFrame, size: Vector3)
	for which, model in wall do
		GadgetLooks.coffin(model, foot, size, which)
		if not model.Parent then
			model.Parent = home()
		end
	end
end

local function add(mark: Instance)
	if not mark:IsA("BasePart") or looks[mark] or not mark:IsDescendantOf(workspace) then
		return
	end
	local wall = models()
	if #wall == 0 then
		return
	end
	local size = mark.Size
	local foot = mark.CFrame * CFrame.new(0, -size.Y / 2, 0)
	local since = math.max(workspace:GetServerTimeNow() - ((mark:GetAttribute("RisenAt") or 0) :: number), 0)
	looks[mark] = wall
	-- crumbs that keep running down it, and a little dust
	for _, model in wall do
		local crumbs = clods(model)
		crumbs.Speed, crumbs.Rate = NumberRange.new(0, 0.6), 5
		crumbs.Size = NumberSequence.new(0.14, 0.08)
		crumbs.Shape = Enum.ParticleEmitterShape.Box
	end
	if since > 1 then
		put(wall, foot, size) -- (it only came near us)
		return
	end
	local down = size.Y + 0.9
	put(wall, foot * CFrame.new(0, -down, 0), size)
	local seam = source(foot * CFrame.new(0, 0.1, 0), Vector3.new(size.X, 0.2, size.Z + 0.8))
	local up, cloud = clods(seam), dust(seam, 3.2, 1.3)
	up:Emit(50)
	up.Rate, cloud.Rate = 210, 44
	AbilityFx.sound(foot.Position, "RockBreak", 0.9, 0.7, 110)
	local began = os.clock() - math.min(since, 0.15)
	local running: RBXScriptConnection
	running = RunService.Heartbeat:Connect(function()
		local time = (os.clock() - began) / Config.Rise
		local there = looks[mark] == wall
		if not there or time >= 1 then
			running:Disconnect()
			if there then
				put(wall, foot, size)
			end
			up.Rate, cloud.Rate = 0, 0
			up:Emit(24)
			task.delay(1.6, seam.Destroy, seam)
			return
		end
		-- by heaves: it sticks, and shoves on; shaking less and less
		local risen = 1 - (1 - time) ^ 2.4 + math.sin(time * math.pi * 5) * 0.025 * (1 - time)
		local shake = (1 - time) * 0.05
		put(wall, foot * CFrame.new(math.noise(os.clock() * 30, 3) * shake * 2, -down * (1 - risen), 0) * CFrame.Angles(0, 0, math.noise(5, os.clock() * 30) * shake), size)
	end)
end

local function drop(mark: Instance)
	local wall = looks[mark]
	looks[mark] = nil
	for _, model in wall or {} do
		model:Destroy()
	end
end

-- Shot to pieces: earth, boards, skulls and bones fall out of it and lie there a moment.
local function coffinBreak(frame: CFrame, size: Vector3)
	local floor = frame.Position.Y - size.Y / 2
	local box = source(frame, size)
	local up, cloud = clods(box), dust(box, 5, 1.8)
	up.Shape, cloud.Shape = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShape.Box
	up:Emit(110)
	cloud:Emit(40)
	task.delay(2.2, box.Destroy, box)
	AbilityFx.sound(frame.Position, "RockBreak", 1.2, 0.9, 130)
	local pieces = {}
	for i = 1, #PIECES * GadgetLooks.COFFINS do
		local piece = GadgetLooks.model(PIECES[(i - 1) % #PIECES + 1])
		if piece then
			local at = frame * Vector3.new(rng:NextNumber(-0.45, 0.45) * size.X, rng:NextNumber(-0.4, 0.45) * size.Y, rng:NextNumber(-0.3, 0.3) * size.Z)
			piece.Anchored = true
			piece.CFrame = CFrame.new(at) * CFrame.fromEulerAnglesXYZ(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
			piece.Parent = home()
			local out = frame:VectorToWorldSpace(Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(1, 10), rng:NextNumber(-8, 8)))
			table.insert(pieces, {
				part = piece,
				speed = out,
				spin = Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(-7, 7), rng:NextNumber(-7, 7)),
				rest = floor + math.min(piece.Size.X, piece.Size.Y, piece.Size.Z) / 2,
				lies = false,
			})
		end
	end
	local began = os.clock()
	local running: RBXScriptConnection
	running = RunService.Heartbeat:Connect(function(dt)
		local time = os.clock() - began
		for _, piece in pieces do
			local part = piece.part
			if piece.lies then
				continue
			end
			piece.speed -= Vector3.yAxis * GRAVITY * dt
			local to = part.Position + piece.speed * dt
			if to.Y <= piece.rest and piece.speed.Y < 0 then
				to = Vector3.new(to.X, piece.rest, to.Z)
				piece.lies = math.abs(piece.speed.Y) < 9
				piece.speed = Vector3.new(piece.speed.X * 0.45, -piece.speed.Y * 0.25, piece.speed.Z * 0.45)
				piece.spin *= 0.35
			end
			part.CFrame = CFrame.new(to) * CFrame.fromEulerAnglesXYZ(piece.spin.X * dt, piece.spin.Y * dt, piece.spin.Z * dt) * part.CFrame.Rotation
		end
		if time > LIES then
			running:Disconnect()
			for _, piece in pieces do
				TweenService:Create(piece.part, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = piece.part.Position - Vector3.yAxis * 2, Transparency = 1 }):Play()
				task.delay(0.75, piece.part.Destroy, piece.part)
			end
		end
	end)
end

-- Taken up again: back into the ground.
local function coffinSink(frame: CFrame, size: Vector3)
	local wall = models()
	local foot = frame * CFrame.new(0, -size.Y / 2, 0)
	put(wall, foot, size)
	local seam = source(foot * CFrame.new(0, 0.1, 0), Vector3.new(size.X, 0.2, size.Z + 0.8))
	local up, cloud = clods(seam), dust(seam, 2.6, 1.1)
	up.Rate, cloud.Rate = 100, 28
	AbilityFx.sound(foot.Position, "RockBreak", 0.6, 0.6, 80)
	for _, model in wall do
		TweenService:Create(model, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = model.CFrame - Vector3.yAxis * (size.Y + 1) }):Play()
		task.delay(0.6, model.Destroy, model)
	end
	task.delay(0.6, function()
		up.Rate, cloud.Rate = 0, 0
		task.delay(1.4, seam.Destroy, seam)
	end)
end

function CoffinController.init(_self)
	AbilityFx.coffinBreak = coffinBreak
	AbilityFx.coffinSink = coffinSink
end

function CoffinController.start(_self)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(drop)
	for _, mark in CollectionService:GetTagged(TAG) do
		add(mark)
	end
end

return CoffinController
