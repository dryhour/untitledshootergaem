-- Ace's self-destruct charging up, before the blast (PassiveService): the limp body is pulled up off the floor, arched back
-- and shaking harder and harder, while lightning runs from it to the ground around it. The arcs crawl over the floor and
-- there are more and more of them. Each player's own screen draws it; only the blast at the end of it hurts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local Audio = require(Shared:WaitForChild("Audio"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local Lightning = require(Shared:WaitForChild("Lightning"))

local GLOW, CORE = Color3.fromHex("8FA2FF"), Color3.fromHex("F4F6FF") -- as the Shock's (AbilityLooksController)
local FEWEST, MOST = 2, 8 -- arcs at once, at the start and at the end
local ARC_LIFE = { 0.12, 0.3 } -- seconds each one lasts
local REDRAW = 1 / 30 -- seconds between its shapes
local PIECES = 8
local WIDTH = 0.055
local NEAREST, FURTHEST = 2, 7 -- studs from the body its foot comes down
local CRAWL = 7 -- studs/second its foot runs over the floor
local DOWN = 14 -- studs to look for the floor
local ZAP_EVERY = 0.16 -- seconds between the sounds of them

local LIFT = 2.4 -- studs the body is pulled up
local LIFT_TIME = 0.55 -- of the whole, that it takes
local ROOM = 2.5 -- studs over its middle that have to be free
local ARCH = math.rad(-38) -- how far back it leans
local SHAKE_EVERY = 0.05 -- seconds
local SHAKE = 16 -- studs/second its limbs are thrown about by, at the end
local LIMBS = { "Head", "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm", "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "UpperTorso" }

local rng = Random.new()

local SelfDestructFx = {}

type Arc = { from: BasePart?, foot: Vector3, way: Vector3, until_: number, drawnAt: number, parts: { BasePart } }

-- `body`: the limp body (DeathController), or nil if we don't have it: then the arcs come out of `at`, where it fell.
-- Returns what ends it before its time.
function SelfDestructFx.charge(body: Model?, at: Vector3, seconds: number): () -> ()
	local chest = body and body:FindFirstChild("UpperTorso") :: BasePart?
	local solid = GrenadeFlight.params()
	local folder = Instance.new("Folder")
	folder.Name = "SelfDestruct"

	-- the light, and the hum that climbs
	local middle = Instance.new("Part")
	middle.Name = "Middle"
	middle.Size, middle.Transparency = Vector3.one * 0.2, 1
	middle.Anchored, middle.CanCollide, middle.CanQuery, middle.CanTouch, middle.CastShadow = true, false, false, false, false
	middle.Position = if chest then chest.Position else at
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = GLOW, 10, 0
	lamp.Parent = middle
	middle.Parent = folder
	folder.Parent = workspace
	local hum = Audio.play("SelfDestructCharge", middle, { Loop = true })
	local humSpeed = if hum then hum.PlaybackSpeed else 1

	-- what holds the body up
	local holds: { Instance } = {}
	local pull: AlignPosition? = nil
	local rest = middle.Position
	local rise = 0
	if chest then
		local up = workspace:Raycast(rest, Vector3.yAxis * (LIFT + ROOM), solid)
		rise = if up then math.clamp(up.Distance - ROOM, 0, LIFT) else LIFT
		local hold = Instance.new("Attachment")
		hold.Name = "SelfDestruct"
		hold.Parent = chest
		local position = Instance.new("AlignPosition")
		position.Mode = Enum.PositionAlignmentMode.OneAttachment
		position.Attachment0 = hold
		position.Position = rest
		position.MaxForce, position.MaxVelocity, position.Responsiveness = math.huge, 30, 18
		position.Parent = folder
		local turn = Instance.new("AlignOrientation")
		turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
		turn.Attachment0 = hold
		local look = chest.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
		turn.CFrame = CFrame.lookAlong(Vector3.zero, look) * CFrame.Angles(-ARCH, 0, 0)
		turn.MaxTorque, turn.MaxAngularVelocity, turn.Responsiveness = math.huge, 12, 12
		turn.Parent = folder
		holds = { hold }
		pull = position
	end

	local arcs: { Arc } = {}
	local began = os.clock()
	local shookAt, zapAt = began, began
	local ended = false

	local function origin(arc: Arc): Vector3
		return if arc.from and arc.from.Parent then arc.from.Position else middle.Position
	end

	local function floorUnder(place: Vector3): Vector3?
		local hit = workspace:Raycast(place + Vector3.yAxis, -Vector3.yAxis * DOWN, solid)
		return hit and hit.Position
	end

	-- A new one, from some part of the body to the floor beside it; nil over a drop.
	local function strike(arc: Arc, now: number): boolean
		local limb = body and body:FindFirstChild(LIMBS[rng:NextInteger(1, #LIMBS)])
		arc.from = if limb and limb:IsA("BasePart") then limb else nil
		local round = rng:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(round), 0, math.sin(round))
		local reach = rng:NextNumber(NEAREST, FURTHEST)
		local wall = workspace:Raycast(middle.Position, way * reach, solid) -- not through it
		local foot = floorUnder(middle.Position + way * (if wall then wall.Distance * 0.9 else reach))
		if not foot then
			return false
		end
		arc.foot = foot
		arc.way = Vector3.new(-way.Z, 0, way.X) * (if rng:NextInteger(0, 1) == 0 then 1 else -1)
		arc.until_ = now + rng:NextNumber(ARC_LIFE[1], ARC_LIFE[2])
		arc.drawnAt = 0
		AbilityFx.sparks(foot, CORE, 5, 6)
		return true
	end

	local function draw(arc: Arc, thick: number)
		local from = origin(arc)
		if #arc.parts == 0 then
			arc.parts = Lightning.bolt(folder, from, arc.foot, { color = GLOW, core = CORE, width = WIDTH, pieces = PIECES })
		end
		local points = Lightning.path(from, arc.foot, PIECES, math.min((arc.foot - from).Magnitude * 0.16, 1.2))
		for i = 1, #points - 1 do -- (Lightning.bolt: two for each piece, the glow and then the core)
			local glow, core = arc.parts[i * 2 - 1], arc.parts[i * 2]
			if glow and core then
				Lightning.place(glow, points[i], points[i + 1], WIDTH * 2.4 * thick)
				Lightning.place(core, points[i], points[i + 1], WIDTH * thick)
			end
		end
	end

	local running: RBXScriptConnection
	local function finish()
		if ended then
			return
		end
		ended = true
		running:Disconnect()
		if hum then
			Audio.fade(hum, 0.1)
		end
		for _, hold in holds do
			hold:Destroy()
		end
		folder:Destroy()
	end

	running = RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local k = (now - began) / seconds
		if k >= 1 then
			finish()
			return
		end
		if chest and chest.Parent then
			middle.Position = chest.Position
		end
		if pull then
			local climbed = 1 - (1 - math.min(k / LIFT_TIME, 1)) ^ 3
			pull.Position = rest + Vector3.yAxis * rise * climbed
		end
		if body and now - shookAt > SHAKE_EVERY then
			shookAt = now
			for _, name in LIMBS do
				local limb = body:FindFirstChild(name)
				if limb and limb:IsA("BasePart") then
					limb.AssemblyLinearVelocity += rng:NextUnitVector() * SHAKE * k * k
				end
			end
		end
		lamp.Brightness = (0.5 + 1.7 * k * k) * rng:NextNumber(0.6, 1.2)
		lamp.Range = 10 + 14 * k
		if hum then
			hum.PlaybackSpeed = humSpeed * (1 + 1.2 * k * k)
		end

		local wanted = math.floor(FEWEST + (MOST - FEWEST) * k + 0.5)
		while #arcs < wanted do
			table.insert(arcs, { from = nil, foot = Vector3.zero, way = Vector3.zero, until_ = 0, drawnAt = 0, parts = {} })
		end
		for _, arc in arcs do
			if now >= arc.until_ then
				if not strike(arc, now) then
					arc.until_ = 0
					for _, piece in arc.parts do
						piece:Destroy()
					end
					arc.parts = {}
					continue
				end
				if now >= zapAt then
					zapAt = now + ZAP_EVERY
					AbilityFx.sound(arc.foot, "ShockZap", 0.45, 1.1 + 0.6 * k, 90)
				end
			end
			-- it runs along the floor
			arc.foot = floorUnder(arc.foot + arc.way * CRAWL * dt) or arc.foot
			if now - arc.drawnAt >= REDRAW then
				arc.drawnAt = now
				draw(arc, rng:NextNumber(0.7, 1.3) * (1 + 0.6 * k))
			end
		end
	end)
	return finish
end

return SelfDestructFx
