-- The menu's view. It rests on you (MenuCharacter), turning a little toward the mouse, and every now and then goes off for a
-- shot of its own: up close to you, up over the city, or after a dogfight (Dogfight) until someone is down. Then it comes
-- back.
-- It rests at a part in Workspace called MenuCamera if there is one, and otherwise just behind the spawn. Every place
-- here is in studs to the right of that, above it and ahead of it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Dogfight = require(script.Parent.Dogfight)
local Stage = require(script.Parent.Stage) :: any
local Springs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Springs"))

local MAX_YAW, MAX_PITCH = math.rad(4), math.rad(2.5) -- with the mouse at the edge of the screen
local SPEED, DAMPING = 6, 0.9 -- of the spring the view follows on
local DEFAULT = CFrame.lookAt(Vector3.new(0, 8, 18), Vector3.new(0, 6, 0))

local TALL, BROAD = 6.3, 4.4 -- studs: you, with room for the gun
local FILL = 0.92 -- how much of what the buttons leave free you fill
local EYE = 3 -- studs over your feet that it looks from, so that the city is behind you and not the ground

local REST = { 14, 20 } -- seconds on you between two shots
local WAIT = 8 -- seconds more it waits for a dogfight to come, when it is the turn of one
local DIP = 0.45 -- seconds to fade to black, and back in

-- Over the city: `path` is where it goes, `look` where it looks on the way, `time` how long that takes in seconds.
-- `leaves`: it takes off from where it rests. The others are cut to.
type Flight = { path: { Vector3 }, look: { Vector3 }, time: number, fov: number, leaves: boolean? }
local V = Vector3.new
local FLIGHTS: { Flight } = {
	{ -- up over the wall and down the street
		leaves = true,
		path = { V(0, 0, 0), V(0, 13, 10), V(0, 15, 55), V(0, 6, 120), V(0, 16, 185) },
		look = { V(0, -1, 25), V(0, 6, 120), V(0, 4, 200), V(0, 20, 270), V(0, 42, 330) },
		time = 15,
		fov = 66,
	},
	{ -- high over the roofs, from the right
		path = { V(-125, 74, 120), V(-85, 66, 100), V(-35, 56, 85) },
		look = { V(40, 16, 330), V(25, 22, 330), V(0, 30, 330) },
		time = 12,
		fov = 58,
	},
	{ -- down past the towers, from the left
		path = { V(70, 82, 165), V(35, 58, 130), V(5, 34, 95) },
		look = { V(-40, 30, 340), V(-20, 34, 330), V(0, 44, 320) },
		time = 12,
		fov = 60,
	},
}

-- Close on you: as above, but measured from your middle, wherever you stand. The city is only ahead of where the camera
-- rests, so these all stay on the near side of you and look that way ("ahead" is negative).
local CLOSE: { Flight } = {
	{ -- coming in on your face
		path = { V(-2, 1.5, -5.6), V(-0.9, 1.7, -4) },
		look = { V(0, 1.3, 0), V(0, 1.55, 0) },
		time = 7,
		fov = 42,
	},
	{ -- from the gun up to you
		path = { V(-3, 0.3, -4), V(-2.2, 1.9, -3.8) },
		look = { V(-0.4, 0.6, 0), V(0, 1.45, 0) },
		time = 8,
		fov = 42,
	},
	{ -- across in front of you
		path = { V(-4.2, 0.8, -5), V(0, 1.2, -6.8), V(3.6, 1.2, -5.4) },
		look = { V(0, 0.3, 0), V(0, 0.35, 0), V(0, 0.4, 0) },
		time = 9,
		fov = 48,
	},
}
local ASIDE = 0.5 -- close on you, how far right of the middle of the screen you are: the buttons are on the left
local TURNS = { "you", "fight", "you", "city" } -- what the shots are of, over and over

local PERCH = V(0, 15, 12) -- where it watches a dogfight from, over the wall
local PERCH_FOV = 24
local RISE = 2.6 -- seconds to get up there, and back
local TRACK = 5 -- how quickly it keeps up with the jets
local AFTER = 2.2 -- seconds it stays on where one came down
local LONGEST = 20 -- seconds on one dogfight at most

local MenuCamera = {}

MenuCamera.FOV = 70 -- at rest, where there is no part to stand at

-- Where it rests, before it turns to you.
function MenuCamera.home(): CFrame
	local part = workspace:FindFirstChild("MenuCamera")
	return if part and part:IsA("BasePart") then part.CFrame else DEFAULT
end

-- What it sees at rest, and how wide: you (standing at the part called MenuPlayer), all of you, as big as fits in the
-- middle of what the home page's buttons leave free. It comes down to
-- your height and zooms.
function MenuCamera.rest(): (CFrame, number)
	local home = MenuCamera.home()
	local spot, open = workspace:FindFirstChild("MenuPlayer"), Stage.open()
	local size = workspace.CurrentCamera.ViewportSize
	if not spot or not spot:IsA("BasePart") or not open or open.Width <= 0 or open.Height <= 0 or size.Y <= 0 then
		return home, MenuCamera.FOV
	end
	local feet = (spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)).Position
	local from = Vector3.new(home.Position.X, math.min(home.Position.Y, feet.Y + EYE), home.Position.Z)
	local way = feet + Vector3.yAxis * TALL / 2 - from
	local wide = size.X / size.Y
	local x, y = open.Min.X + open.Max.X - 1, 1 - open.Min.Y - open.Max.Y -- the middle, from -1 to 1
	local most = math.tan(math.rad(MenuCamera.FOV / 2))
	local half, toward = most, -Vector3.zAxis
	for _ = 1, 4 do -- (how far off the middle you are changes how big you look)
		toward = Vector3.new(x * half * wide, y * half, -1).Unit
		local needs = math.max(TALL / open.Height, BROAD / open.Width / wide) / FILL
		half = math.min(needs / (2 * way.Magnitude * -toward.Z), most)
	end
	-- turned so that you are there, and level
	local pitch = math.asin(math.clamp(way.Unit.Y / math.sqrt(toward.Y ^ 2 + toward.Z ^ 2), -1, 1)) - math.atan2(toward.Y, -toward.Z)
	local tipped = CFrame.Angles(pitch, 0, 0) * toward
	local yaw = math.atan2(-way.X, -way.Z) - math.atan2(-tipped.X, -tipped.Z)
	return CFrame.new(from) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0), 2 * math.deg(math.atan(half))
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- A place on the curve through all the points, `t` (0 to 1) of the way.
local function along(points: { Vector3 }, t: number): Vector3
	local at = math.clamp(t, 0, 1) * (#points - 1)
	local i = math.min(math.floor(at) + 1, #points - 1)
	local u = at - (i - 1)
	local b, c = points[i], points[i + 1]
	local a, d = points[i - 1] or b * 2 - c, points[i + 2] or c * 2 - b
	return 0.5 * (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u ^ 2 + (b * 3 - a - c * 3 + d) * u ^ 3)
end

-- A shot: called every frame with how long it has gone on, says where the camera is, what it sees and whether it is over.
-- `cutIn` and `cutOut`: it is reached, and left, through black.
type Shot = { step: (number, number) -> (CFrame, number, boolean), cutIn: boolean, cutOut: boolean }

local function level(home: CFrame): CFrame
	return CFrame.lookAlong(home.Position, home.LookVector * V(1, 0, 1))
end

local function place(view: CFrame, at: Vector3): Vector3
	return view:PointToWorldSpace(V(at.X, at.Y, -at.Z))
end

-- `on`: what the flight's places are measured from, if not from where the camera rests.
local function fly(flight: Flight, on: CFrame?): Shot
	return {
		cutIn = not flight.leaves,
		cutOut = true,
		step = function(since: number, _dt: number)
			local home = MenuCamera.home()
			local view = on or level(home)
			-- one that takes off starts slowly; the others are already going when we see them. None of them stops
			local t = since / flight.time
			local way = if flight.leaves then t * t * (1.6 - 0.6 * t) else t
			local now = CFrame.lookAt(place(view, along(flight.path, way)), place(view, along(flight.look, way)))
			local fov = flight.fov
			if flight.leaves then
				local gone = smooth(since / 3)
				local rest, wide = MenuCamera.rest()
				now, fov = rest:Lerp(now, gone), wide + (fov - wide) * gone
			end
			if on then -- turned off you a little, so you are beside the buttons and not behind them
				local size = workspace.CurrentCamera.ViewportSize
				local open = Stage.open()
				local aside = if open then open.Min.X + open.Max.X - 1 else ASIDE
				now *= CFrame.Angles(0, math.atan(aside * math.tan(math.rad(fov / 2)) * size.X / size.Y), 0)
			end
			return now, fov, t >= 1
		end,
	}
end

local function follow(target: () -> (Vector3, boolean)): Shot
	local looking: Vector3? = nil
	local endsAt: number? = nil -- when it turns back
	return {
		cutIn = false,
		cutOut = false,
		step = function(since: number, dt: number)
			local home = MenuCamera.home()
			local at, going = target()
			looking = if looking then looking:Lerp(at, 1 - math.exp(-TRACK * dt)) else at
			if not endsAt and (not going or since > LONGEST) then
				endsAt = since + AFTER
			end
			local up = smooth(since / RISE)
			if endsAt then
				up = math.min(up, 1 - smooth((since - endsAt) / RISE))
			end
			local perch = CFrame.lookAt(place(level(home), PERCH), looking :: Vector3)
			local rest, wide = MenuCamera.rest()
			return rest:Lerp(perch, up), wide + (PERCH_FOV - wide) * up, endsAt ~= nil and since > endsAt + RISE
		end,
	}
end

function MenuCamera.start(_self)
	local player = Players.LocalPlayer
	local mouse = player:GetMouse()
	local page = player:WaitForChild("PlayerGui"):WaitForChild("MainMenu"):WaitForChild("Main"):WaitForChild("Body"):WaitForChild("HomePage")
	local rng = Random.new()
	local sway = Springs.new(Vector2.zero, SPEED, DAMPING)

	local black = Instance.new("ColorCorrectionEffect") -- only over the world: the buttons stay
	black.Name = "MenuCut"
	black.Enabled = false
	black.Parent = Lighting

	local shot: Shot? = nil
	local waiting: Shot? = nil -- what comes after the black
	local since = 0 -- seconds the shot has gone on
	local dip: { began: number, cut: boolean }? = nil
	local restUntil = os.clock() + rng:NextNumber(REST[1], REST[2])
	local turn = 0 -- how many shots there have been
	local flight = rng:NextInteger(1, #FLIGHTS)
	local close = rng:NextInteger(1, #CLOSE)

	local function rest()
		restUntil = os.clock() + rng:NextNumber(REST[1], REST[2])
	end
	-- goes over to `to` (nil: back to you), through black
	local function cut(to: Shot?)
		waiting = to
		dip = { began = os.clock(), cut = false }
	end
	local function choose()
		local kind = TURNS[turn % #TURNS + 1]
		local new: Shot? = nil
		if kind == "fight" then
			local target = Dogfight.watch()
			if target then
				new = follow(target)
			elseif os.clock() < restUntil + WAIT then
				return
			end
		elseif kind == "you" then
			local body = workspace:FindFirstChild("MenuCharacter")
			local root = body and body:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				close = close % #CLOSE + 1
				new = fly(CLOSE[close], CFrame.new(root.Position) * level(MenuCamera.home()).Rotation)
			end
		end
		if not new then
			flight = flight % #FLIGHTS + 1
			new = fly(FLIGHTS[flight])
		end
		turn += 1
		local chosen = new :: Shot
		if chosen.cutIn then
			cut(chosen)
		else
			shot, since = chosen, 0
		end
	end

	RunService:BindToRenderStep("MenuCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		local size = camera.ViewportSize
		if UserInputService.MouseEnabled and size.X > 0 and size.Y > 0 then
			-- -1 to 1 from the middle of the screen, and never further
			sway.target = Vector2.new(
				math.clamp(mouse.X / size.X * 2 - 1, -1, 1),
				math.clamp(mouse.Y / size.Y * 2 - 1, -1, 1)
			)
		end
		local offset = sway:step(dt)

		if not page.Visible then -- on another page it stays put
			if shot and not dip then
				cut(nil)
			end
			if not shot then
				restUntil = math.max(restUntil, os.clock() + 4)
			end
		elseif not shot and not dip and os.clock() > restUntil then
			choose()
		end

		if dip then
			local t = (os.clock() - dip.began) / DIP
			if t >= 1 and not dip.cut then
				dip.cut = true
				shot, waiting, since = waiting, nil, 0
				if not shot then
					rest()
				end
			end
			black.Enabled = t < 2
			black.Brightness = -math.clamp(1 - math.abs(t - 1), 0, 1)
			if t >= 2 then
				dip = nil
			end
		end

		local view, fov = MenuCamera.rest()
		if shot then
			since += dt
			local over
			view, fov, over = shot.step(since, dt)
			if over and not dip then
				if shot.cutOut then
					cut(nil)
				else
					shot = nil
					rest()
				end
			end
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		local much = fov / MenuCamera.FOV -- zoomed in, it turns less
		camera.CFrame = view * CFrame.Angles(-offset.Y * MAX_PITCH * much, -offset.X * MAX_YAW * much, 0)
	end)
end

return MenuCamera
