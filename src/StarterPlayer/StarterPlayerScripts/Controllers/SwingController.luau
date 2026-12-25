-- What hangs loose on the new bodies (Shared/PlayerBody) swings: Reaper's locs and the skirts of his cloak, Graverobber's
-- ponytail and the chains on her irons. Only looks, and
-- only here: on every body drawn on this client that has bones named swing_<kind>_..._a, each with a _b hanging from it, and
-- maybe a _c from that and so on (put in by swing.py in art/reaper and art/graverobber). Each bone is a weight on a string from its limb: it lags behind, sways back and hangs
-- down when the limb tilts, but never goes far into what it hangs against. The wind blows it too (WindController's, the one
-- the plants bend in), less of it under a roof.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bodies = require(Shared:WaitForChild("Bodies"))
local PlayerBody = require(Shared:WaitForChild("PlayerBody"))
local WindController = require(script.Parent.WindController)

local SEEN = 80 -- studs from the camera: further off nobody sees it move, and it is left as it hangs
local JUMP = 6 -- studs in one frame: the body was put somewhere else, so nothing swings from that
local STEP = 1 / 60 -- seconds at most in one go: a slow frame is done in several
local LONGEST = 0.1 -- seconds of a slow frame that are made up for
local ROOF = 45 -- studs: with something of the map this near overhead, it is sheltered
local INDOORS = 0.2 -- how much of the wind gets there
local LOOK_EVERY = 0.3 -- seconds between looking for a roof
local EASE = 3 -- how quickly the wind picks up on the way out, and drops on the way in

-- By kind. Pull: how hard it is drawn back to where it hangs. Settle: how soon it stops swaying. Air: how much it trails
-- behind when moving. Wind: how much the wind takes hold of it. Down: how much of it hangs straight down when the limb tilts (0 to 1). Most: degrees it swings at most;
-- Inward: the same toward what it hangs against, and Along: to either side, along it. Sides: it hangs in front, behind or to
-- a side of the limb (a cloth round a leg), not anywhere round it. Loose: it hangs straight down however the limb is turned,
-- and swings any way but inward (Down, Most and Along don't count). Drawn: in first person too, on our own arms and legs.
-- Tip: how much more of the air each bone catches than the one above it, so that it bends toward its end.
-- Bend: degrees each bone below the first turns from the one above at most; and it stops dead at its limits (three or more
-- in a row that kept their speed there would set each other off, and never come to rest).
type Kind = { Pull: number, Settle: number, Air: number, Wind: number, Down: number, Most: number, Inward: number, Along: number, Sides: boolean, Loose: boolean?, Drawn: boolean?, Tip: number?, Bend: number? }
local KINDS: { [string]: Kind } = {
	loc = { Pull = 220, Settle = 9, Air = 2, Wind = 3, Down = 0.7, Most = 40, Inward = 6, Along = 30, Sides = false },
	cloak = { Pull = 130, Settle = 8, Air = 2, Wind = 2, Down = 0.6, Most = 35, Inward = 1, Along = 8, Sides = true },
	tail = { Pull = 170, Settle = 11, Air = 1.8, Wind = 1.1, Down = 0.75, Most = 55, Inward = 10, Along = 40, Sides = false, Tip = 0.3, Bend = 16 },
	chain = { Pull = 350, Settle = 6, Air = 0.75, Wind = 0.55, Down = 1, Most = 90, Inward = 4, Along = 90, Sides = false, Loose = true, Drawn = true, Tip = 0.5 },
}

type Link = { bone: Bone, rest: CFrame, length: number, at: Vector3, speed: Vector3 } -- `at`: where its end is, in the world
type Chain = {
	limb: BasePart,
	kind: Kind,
	from: CFrame, -- the first bone at rest, in the limb
	way: Vector3, -- which way it hangs at rest, in the limb
	out: Vector3, -- which way is away from the limb
	last: Vector3?, -- where it hung from a frame ago
	phase: number, -- so that they don't all flutter as one
	links: { Link }, -- from the top down
}

local rng = Random.new()

local SwingController = {}

local chains: { [Model]: { Chain } } = {}
local worn: { [Model]: string } = {} -- which body it had on when its chains were looked for
local drawings: { [any]: { Chain } } = setmetatable({}, { __mode = "k" }) :: any
type Shelter = { roofed: boolean, lookAt: number, open: number } -- `open`: how much of the wind it feels now
local shelters: { [Model]: Shelter } = {}
local overhead = RaycastParams.new()
overhead.FilterType = Enum.RaycastFilterType.Include

-- The chain that begins with the bone `first`, which is at `from` in `limb` with everything at rest. Nil if it isn't one.
local function chainFrom(limb: BasePart, first: Instance, from: CFrame, drawn: boolean): Chain?
	local name = first.Name:match("^(swing_.+)_a$")
	local kind = name and KINDS[name:match("^swing_(%a+)")]
	if not kind or not first:IsA("Bone") or (drawn and not kind.Drawn) then
		return nil
	end
	local links: { Link } = {}
	local at, bone = from, first
	for letter = string.byte("b"), string.byte("z") do
		local below = bone:FindFirstChild(`{name}_{string.char(letter)}`)
		-- (the last bone doesn't say how long it is: as long as the one before)
		local hangs = if below and below:IsA("Bone") then at:VectorToWorldSpace(below.Position) else nil
		local length = if hangs then hangs.Magnitude elseif links[1] then links[#links].length else 0
		if length < 0.01 then
			return nil
		end
		table.insert(links, { bone = bone, rest = at.Rotation, length = length, at = Vector3.zero, speed = Vector3.zero })
		if not below or not below:IsA("Bone") then
			break
		end
		at, bone = at * below.CFrame, below
	end
	local way = from:VectorToWorldSpace((links[2].bone :: Bone).Position).Unit
	local out = Vector3.new(from.X, 0, from.Z)
	if kind.Sides then
		out = if math.abs(out.X) > math.abs(out.Z) then Vector3.xAxis * out.X else Vector3.zAxis * out.Z
	end
	out -= way * out:Dot(way)
	return {
		limb = limb,
		kind = kind,
		from = from,
		way = way,
		out = if out.Magnitude > 0.01 then out.Unit else Vector3.zero,
		last = nil,
		phase = rng:NextNumber(0, 2 * math.pi),
		links = links,
	}
end

-- Where `bone` is with everything at rest, up to what isn't a bone or up to `top`.
local function restOf(bone: Bone, top: Bone?): CFrame
	local from = bone.CFrame
	local above = bone.Parent
	while above and above:IsA("Bone") and above ~= top do
		from = above.CFrame * from
		above = above.Parent
	end
	return from
end

-- The chains on `body`; none for most.
function SwingController.find(body: Model): { Chain }
	local found: { Chain } = {}
	for _, limb in body:GetChildren() do
		if not limb:IsA("BasePart") then
			continue
		end
		for _, item in limb:GetDescendants() do
			local chain = if item:IsA("Bone") then chainFrom(limb, item, restOf(item), false) else nil
			if chain then
				table.insert(found, chain)
			end
		end
	end
	return found
end

-- Has what hangs loose on `drawing` (PlayerBody.arms or .legs: ours in first person) swing too, for as long as it is there.
function SwingController.draw(drawing: any)
	local found: { Chain } = {}
	for _, drawn in drawing.meshes do
		for _, top in drawn.tops do
			for _, item in top.bone:GetDescendants() do
				local chain = if item:IsA("Bone") then chainFrom(drawing.limbs[top.limb], item, top.at * restOf(item, top.bone), true) else nil
				if chain then
					table.insert(found, chain)
				end
			end
		end
	end
	if #found > 0 then
		drawings[drawing] = found
	end
end

-- Moves the end of `link`, which hangs from `top` (going `moving` studs a second) and would hang along `rest`, but for its
-- weight along `down` and for `blow`, how hard the wind pushes it; `catch`: how much of the air it catches; `below`: it hangs from
-- another. Returns the way it hangs now.
local function sway(link: Link, kind: Kind, top: Vector3, moving: Vector3, rest: Vector3, down: Vector3, out: Vector3, blow: Vector3, catch: number, below: boolean, dt: number): Vector3
	local length, before = link.length, link.at
	local bend = if below then kind.Bend else nil
	-- (it is carried along with the top first: or it would lag a frame behind, more the slower they come)
	local pull = (top + down * length - link.at - moving * dt) * kind.Pull
	link.speed += (pull - (link.speed - moving) * kind.Settle - (link.speed * kind.Air - blow) * catch) * dt
	link.at += link.speed * dt
	local way = link.at - top
	if kind.Loose then
		local now = if way.Magnitude > 1e-4 then way.Unit else rest
		local into = now:Dot(out) + math.sin(math.rad(kind.Inward))
		if into < 0 then
			local clear = now - out * into
			now = if clear.Magnitude > 1e-3 then clear.Unit else rest
			link.speed -= out * math.min((link.speed - moving):Dot(out), 0)
		end
		link.speed -= now * (link.speed - moving):Dot(now) -- it doesn't stretch
		link.at = top + now * length
		return now
	end
	local hanging = way:Dot(rest)
	local most = math.tan(math.rad(bend or kind.Most))
	-- how far it is off its rest, as a slope: kept from going inward, and from going too far
	local off = if hanging > length * 0.05 then way / hanging - rest else (way - rest * hanging).Unit * most
	if off ~= off then
		off = Vector3.zero -- it hung on the very point it hangs from
	end
	local inward = off:Dot(out) + math.tan(math.rad(kind.Inward))
	if inward < 0 then
		off -= out * inward
		local into = (link.speed - moving):Dot(out)
		if into < 0 then
			link.speed -= out * into
		end
	end
	local side = rest:Cross(out)
	local along, widest = off:Dot(side), math.tan(math.rad(kind.Along))
	off += side * (math.clamp(along, -widest, widest) - along)
	if off.Magnitude > most then
		off = off.Unit * most
	end
	local now = (rest + off).Unit
	link.at = top + now * length
	if kind.Bend then
		link.speed = (link.at - before) / dt
	end
	return now
end

-- The wind on `chain` now: it flutters in it, more the harder it blows.
local function blowOn(chain: Chain, wind: Vector3): Vector3
	local now, phase = os.clock(), chain.phase
	local flutter = math.sin(now * 3.1 + phase) * 0.25 + math.sin(now * 7.3 + phase * 2) * 0.2
	local aside = Vector3.yAxis:Cross(wind) * 0.25 * math.sin(now * 4.7 + phase * 3)
	return (wind * (1 + flutter) + aside) * chain.kind.Wind
end

-- One step of `dt` seconds for `chain`, whose limb is at `limb`, in `wind` (studs/second).
function SwingController.step(chain: Chain, limb: CFrame, dt: number, wind: Vector3)
	local kind, links = chain.kind, chain.links
	local top = limb * chain.from.Position
	local rest = limb:VectorToWorldSpace(chain.way)
	local last = chain.last
	chain.last = top
	if not last or (top - last).Magnitude > JUMP then
		local at = top
		for _, link in links do
			at += rest * link.length
			link.at, link.speed = at, Vector3.zero
		end
		last = top
	end
	local out = limb:VectorToWorldSpace(chain.out)
	-- as the limb tilts, the way down turns against it
	local tilt = CFrame.fromRotationBetweenVectors(-limb.UpVector, -Vector3.yAxis)
	local hang = if kind.Loose then -Vector3.yAxis else CFrame.identity:Lerp(tilt, kind.Down):VectorToWorldSpace(rest)
	local times = math.max(1, math.ceil(math.min(dt, LONGEST) / STEP))
	local each = math.min(dt, LONGEST) / times
	local ways = table.create(#links, rest)
	local blow = blowOn(chain, wind)
	for i = 1, times do
		local at = (last :: Vector3):Lerp(top, i / times)
		local moving = (top - last :: Vector3) / math.max(dt, 1e-3)
		local above = rest
		for index, link in links do
			local before = link.at
			above = sway(link, kind, at, moving, above, hang, out, blow, 1 + (index - 1) * (kind.Tip or 0), index > 1, each)
			ways[index] = above
			at, moving = link.at, (link.at - before) / math.max(each, 1e-3)
		end
	end
	local turn, above = limb.Rotation, rest
	for index, link in links do
		local by = CFrame.fromRotationBetweenVectors(above, ways[index])
		local base = turn * link.rest
		link.bone.Transform = base:Inverse() * by * base
		turn, above = by * turn, ways[index]
	end
end

-- Whether there is a roof over `at`. What can't be seen isn't one: every map has a slab over it that keeps players in.
local function underRoof(at: Vector3): boolean
	local top = at.Y + ROOF
	for _ = 1, 4 do
		local hit = workspace:Raycast(at, Vector3.yAxis * (top - at.Y), overhead)
		if not hit then
			return false
		elseif hit.Instance.Transparency < 0.9 then
			return true
		end
		at = hit.Position + Vector3.yAxis * 0.05 -- on from inside it
	end
	return false
end

-- The wind where `body` is: little of it with a roof overhead.
local function windOn(body: Model, at: Vector3, dt: number): Vector3
	local shelter = shelters[body]
	local now = os.clock()
	if not shelter or now >= shelter.lookAt then
		overhead.FilterDescendantsInstances = { workspace:FindFirstChild("CurrentMap") }
		local roofed = underRoof(at)
		shelter = {
			roofed = roofed,
			lookAt = now + LOOK_EVERY,
			open = if shelter then shelter.open elseif roofed then INDOORS else 1,
		}
		shelters[body] = shelter
	end
	local goal = if shelter.roofed then INDOORS else 1
	shelter.open += (goal - shelter.open) * (1 - math.exp(-EASE * dt))
	return WindController.at(at) * shelter.open
end

local function update(dt: number)
	local camera = workspace.CurrentCamera.CFrame.Position
	for _, body in Bodies.all() do
		local name = body:GetAttribute(PlayerBody.Attribute)
		local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not name or not root or (root.Position - camera).Magnitude > SEEN then
			continue
		end
		local mine = chains[body]
		if not mine or worn[body] ~= name or (mine[1] and not mine[1].links[1].bone:IsDescendantOf(body)) then
			mine = SwingController.find(body)
			chains[body], worn[body] = mine, name
		end
		if #mine == 0 then
			continue
		end
		local wind = windOn(body, root.Position, dt)
		for _, chain in mine do
			SwingController.step(chain, chain.limb.CFrame, dt, wind)
		end
	end
	local character = Players.LocalPlayer.Character
	local own = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and own then
		for _, mine in drawings do
			if mine[1].links[1].bone:IsDescendantOf(game) then
				local wind = windOn(character, camera, dt)
				for _, chain in mine do
					SwingController.step(chain, chain.limb.CFrame, dt, wind)
				end
			end
		end
	end
	for body in chains do
		if not body:IsDescendantOf(game) then
			chains[body], worn[body], shelters[body] = nil, nil, nil
		end
	end
end

function SwingController.start(_self)
	RunService.PreRender:Connect(update)
end

return SwingController
