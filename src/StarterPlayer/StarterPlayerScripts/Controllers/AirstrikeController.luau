-- What an Airstrike looks, sounds and feels like, on each player's own screen: the jet flying in (Shared/AirstrikePath),
-- its bombs, the blasts, the view shaking as it passes over, and it coming down burning when it is shot. The server
-- (AgentAbilities) says when through AbilityFx, and does the damage.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx"))
local AirstrikePath = require(Shared:WaitForChild("AirstrikePath"))
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("AbilityConfig")).Airstrike
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local GrenadeController = require(script.Parent:WaitForChild("GrenadeController"))

local FLYBY_PEAK = 1.1 -- seconds into the JetFlyby recording it is loudest: that is as it speeds off
local PEAK_AFTER = 0.35 -- seconds after it starts to
local FADE_IN = 1.2 -- seconds it takes to come into view, far off
local CATCH_UP = 2 -- how quickly its clock is drawn to the server's (a share of the difference each second)
local LOST = 0.25 -- seconds off, from which it goes straight there instead
local MANY_SHAKE = 220 -- studs from which one bomb of many still shakes us
local BOMB_SCALE = 1.5 -- times the size of the missiles on the jet
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

type Strike = {
	run: AirstrikePath.Run,
	clock: number?, -- seconds since its start (times its rate), counted by our own frames: the server's time comes in small jumps, which show
	jet: Model,
	hit: BasePart, -- what our own bullets are seen to hit: the server decides whether they did, with its own
	stores: { BasePart }, -- the missiles, gone from it once the bombs are away
	bombs: { BasePart? },
	spots: { Vector3 },
	landed: number,
	dropped: boolean,
	fall: AirstrikePath.Fall?,
	start: AudioPlayer?, -- the warning that it is coming
	sound: AudioPlayer?,
	engine: AudioPlayer?, -- the sound of it coming in
	parts: { BasePart },
	solid: boolean, -- all there
	boosted: boolean,
}

local AirstrikeController = {}

local strikes: { [string]: Strike } = {}

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local new = Instance.new("ParticleEmitter")
	for key, value in props do
		(new :: any)[key] = value
	end
	new.Parent = parent
	return new
end

local function smokeTrail(parent: Instance, size: number, color: Color3, rate: number, life: number): ParticleEmitter
	return emitter(parent, {
		Texture = SMOKE,
		Color = ColorSequence.new(color),
		LightEmission = 0,
		LightInfluence = 1,
		Size = NumberSequence.new(size, size * 3),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(life * 0.7, life),
		Rate = rate,
		Speed = NumberRange.new(0, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-30, 30),
	})
end

local function partOf(jet: Instance, name: string): BasePart?
	local found = jet:FindFirstChild(name, true)
	while found and not found:IsA("BasePart") do
		found = found:FindFirstChildWhichIsA("BasePart", true)
	end
	return found :: BasePart?
end

-- The jet made in Studio, Scale times its size, turned so its pivot looks out of its nose.
local function newJet(): Model?
	local models = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("Models")
	local source = models and models:FindFirstChild("FighterJet")
	if not source or not source:IsA("Model") then
		warn("No FighterJet in Assets.Models: the Airstrike has no jet to show")
		return nil
	end
	local jet = source:Clone()
	for _, item in jet:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		end
	end
	local glass, nozzle = partOf(jet, "Canopy_Glass"), partOf(jet, "Nozzle")
	local middle, size = jet:GetBoundingBox()
	local nose = if glass and nozzle then glass.Position - nozzle.Position else middle.LookVector
	jet.PrimaryPart = nil
	jet.WorldPivot = CFrame.lookAlong(middle.Position, Vector3.new(nose.X, 0, nose.Z))
	jet:ScaleTo(jet:GetScale() * Config.Scale)
	size *= Config.Scale

	-- the afterburner, and a streak of vapour off each wingtip
	if nozzle then
		local back = Instance.new("Attachment")
		back.Name = "Burner"
		back.WorldCFrame = CFrame.lookAlong(nozzle.Position - nose.Unit * nozzle.Size.Z * 0.45, -nose.Unit)
		back.Parent = nozzle
		back.WorldCFrame = CFrame.lookAlong(nozzle.Position - nose.Unit * nozzle.Size.Z * 0.45, -nose.Unit)
		emitter(back, {
			Texture = FIRE,
			Color = ColorSequence.new(Color3.fromRGB(150, 190, 255), Color3.fromRGB(255, 130, 50)),
			LightEmission = 1,
			LightInfluence = 0,
			Size = NumberSequence.new(nozzle.Size.X * 0.9, nozzle.Size.X * 0.15),
			Transparency = NumberSequence.new(0.2, 1),
			Lifetime = NumberRange.new(0.09, 0.14),
			Rate = 90,
			Speed = NumberRange.new(30, 45),
			SpreadAngle = Vector2.new(3, 3),
			EmissionDirection = Enum.NormalId.Front,
			LockedToPart = true,
		})
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 160, 80), 14, 2
		glow.Parent = back
	end
	local wings = partOf(jet, "Wings")
	if wings then
		for _, side in { -1, 1 } do
			local ends = {}
			for n = 0, 1 do
				local at = Instance.new("Attachment")
				at.Position = Vector3.new(side * wings.Size.X / 2, n * 0.35, 0)
				at.Parent = wings
				ends[n] = at
			end
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = ends[0], ends[1]
			trail.FaceCamera = true
			trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
			trail.Transparency = NumberSequence.new(0.55, 1)
			trail.Lifetime = 0.7
			trail.Parent = wings
		end
	end
	return jet
end

local function newHit(): BasePart
	local hit = Instance.new("Part")
	hit.Name = "JetHit"
	hit.Size = AirstrikePath.HitSize
	hit.Anchored, hit.CanCollide, hit.CanTouch, hit.CastShadow = true, false, false, false
	hit.Transparency = 1
	hit.Material = Enum.Material.Metal
	hit:SetAttribute("NoHoles", true) -- EffectsController: no bullet holes hanging in the air
	return hit
end

local function newBomb(jet: Model): BasePart?
	local source = partOf(jet, "MissileTip_L")
	if not source then
		return nil
	end
	local bomb = source:Clone()
	bomb:ClearAllChildren()
	local skin = source:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin:Clone().Parent = bomb
	end
	bomb.Name = "Bomb"
	bomb.Size *= BOMB_SCALE
	bomb.Transparency = 0
	bomb.PivotOffset = CFrame.Angles(0, math.pi, 0) -- its nose is along +Z
	smokeTrail(bomb, 0.7, Color3.fromRGB(200, 200, 200), 60, 0.5)
	return bomb
end

local function hushStart(strike: Strike)
	local start = strike.start
	strike.start = nil
	if start and start.Parent then
		Audio.fade(start, 0.5)
	end
end

local function finish(id: string)
	local strike = strikes[id]
	strikes[id] = nil
	if not strike then
		return
	end
	local sound = strike.sound
	if sound and sound.Parent then
		Audio.fade(sound, 1.5)
		Debris:AddItem(strike.jet, 1.6)
		for _, item in strike.jet:GetDescendants() do
			if item:IsA("BasePart") then
				item.Transparency = 1
			elseif item:IsA("ParticleEmitter") or item:IsA("Light") or item:IsA("Trail") then
				(item :: any).Enabled = false
			end
		end
	else
		strike.jet:Destroy()
	end
	strike.hit:Destroy()
	hushStart(strike) -- (a new round)
	if strike.engine then
		strike.engine:Destroy()
	end
	for _, bomb in strike.bombs do
		(bomb :: BasePart):Destroy()
	end
end

-- A jet has been called in.
local function airstrike(id: string, run: AirstrikePath.Run)
	local jet = newJet()
	if not jet or strikes[id] then
		return
	end
	local stores, parts = {}, {}
	for _, item in jet:GetDescendants() do
		if item:IsA("BasePart") and string.sub(item.Name, 1, 7) == "Missile" then
			table.insert(stores, item)
		end
		if item:IsA("BasePart") then
			table.insert(parts, item)
		end
	end
	strikes[id] = {
		run = run,
		start = if ReplayLog.active or run.many then nil else Audio.play("AirstrikeStart"),
		jet = jet,
		hit = newHit(),
		stores = stores,
		parts = parts,
		solid = false,
		boosted = false,
		bombs = {},
		spots = if run.empty then {} else AirstrikePath.spots(run.target),
		landed = 0,
		dropped = false,
	}
end

-- It was shot down: burning, it goes over and falls out of the map (AirstrikePath.fall).
local function airstrikeDown(id: string, fall: AirstrikePath.Fall)
	local strike = strikes[id]
	if not strike or strike.fall then
		return
	end
	strike.fall = fall
	hushStart(strike)
	if strike.landed == 0 and fall.starts - strike.run.starts < AirstrikePath.lands(1) then
		-- no strike: what bombs are on their way go off up there, hurting nobody
		strike.dropped = false
		for i, bomb in strike.bombs do
			if bomb and bomb.Parent and i % 2 == 1 then
				GrenadeController:strikeBlast(bomb.Position, {})
			end
			if bomb then
				bomb:Destroy()
			end
		end
		table.clear(strike.bombs)
	end
	local body = partOf(strike.jet, "Fuselage")
	if body then
		smokeTrail(body, 7, Color3.fromRGB(35, 33, 32), 70, 2.2)
		emitter(body, {
			Texture = FIRE,
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 110), Color3.fromRGB(220, 60, 20)),
			LightEmission = 0.8,
			LightInfluence = 0,
			Size = NumberSequence.new(6, 1.5),
			Transparency = NumberSequence.new(0.1, 1),
			Lifetime = NumberRange.new(0.3, 0.6),
			Rate = 80,
			Speed = NumberRange.new(2, 8),
			SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360),
		})
	end
	-- the hit that did it
	GrenadeController:strikeBlast(strike.jet:GetPivot().Position, { sound = "JetHit", feel = false })
end

-- Where our ears and feet are: our body, or what we are watching from when there is none.
local function here(): Vector3
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root.Position
	end
	return workspace.CurrentCamera.CFrame.Position
end

local function land(strike: Strike, i: number)
	local bomb = strike.bombs[i]
	if bomb then
		bomb:Destroy()
		strike.bombs[i] = nil
	end
	-- the middle one is the big one, and the one that is heard
	local big = i == 1
	GrenadeController:strikeBlast(strike.spots[i], {
		name = if big then "BombExplosionVFX" else nil,
		sound = if i == 1 then "AirstrikeBlast" elseif i % 2 == 0 and not strike.run.many then "GrenadeExplosion" else nil,
		haze = if i == 1 then 2 else nil,
		feel = i == 1 and not strike.run.many, -- (a lot of them would leave us deaf and blind: only the shake)
	})
	if i == 1 and strike.run.many then
		GrenadeController:rumble(math.clamp(1.1 - (strike.spots[1] - here()).Magnitude / MANY_SHAKE, 0.12, 0.85))
	end
	if i == 1 then
		AbilityFx.shockwave(strike.spots[1] + Vector3.yAxis * 0.3, Color3.fromRGB(255, 190, 120), Config.Radius, 0.5)
	end
end

-- Its burner opens up: a longer, fiercer flame.
local function boost(strike: Strike)
	strike.boosted = true
	local back = strike.jet:FindFirstChild("Burner", true)
	local flame = back and back:FindFirstChildOfClass("ParticleEmitter")
	local glow = back and back:FindFirstChildOfClass("PointLight")
	if flame then
		flame.Rate, flame.Speed, flame.Lifetime = 220, NumberRange.new(70, 100), NumberRange.new(0.14, 0.22)
	end
	if glow then
		glow.Range, glow.Brightness = 40, 5
	end
end

local function update(dt: number)
	local serverNow = workspace:GetServerTimeNow()
	for id, strike in table.clone(strikes) do
		local run = strike.run
		local rate = run.rate or 1
		local due = (serverNow - run.starts) * rate
		local t = if strike.clock then strike.clock + dt * rate else due
		t = if math.abs(due - t) > LOST then due else t + (due - t) * math.min(CATCH_UP * dt, 1)
		strike.clock = t
		local hidden = ReplayLog.active -- not in a kill cam: that shows what happened before
		local jet = strike.jet
		if t < 0 then
			continue
		end
		local fall = strike.fall
		local at: CFrame
		if fall then
			local fell = math.max(run.starts + t - fall.starts, 0)
			at = AirstrikePath.fall(fall, math.min(fell, fall.ends))
			if fell >= fall.ends then
				if not hidden then
					-- it goes up where it hits, outside the map: seen, heard and felt from afar, and it hurts nobody
					GrenadeController:strikeBlast(at.Position + Vector3.yAxis * 4, { name = "BombExplosionVFX", sound = "JetCrash", haze = 2, feel = true })
				end
				finish(id)
				continue
			end
		else
			at = AirstrikePath.jet(run, t)
		end
		jet:PivotTo(at)
		jet.Parent = if hidden then nil else workspace
		strike.hit.CFrame = at
		strike.hit.Parent = if hidden or fall then nil else workspace
		if not strike.solid then
			strike.solid = t >= FADE_IN
			for _, item in strike.parts do
				item.LocalTransparencyModifier = 1 - math.min(t / FADE_IN, 1)
			end
		end
		if not strike.boosted and not fall and t >= AirstrikePath.Away then
			boost(strike)
		end
		if not strike.engine and not strike.sound and not fall and not hidden and not run.silent then
			local body = partOf(jet, "Fuselage")
			strike.engine = body and Audio.play("JetApproach", body, { Loop = true })
		end
		local heard = (t - AirstrikePath.Away - PEAK_AFTER) / rate + FLYBY_PEAK
		if strike.engine and (fall or heard >= FLYBY_PEAK) then
			Audio.fade(strike.engine, 0.6)
			strike.engine = nil
		end
		if not strike.sound and not fall and not hidden and not run.silent and heard >= 0 then
			local body = partOf(jet, "Fuselage")
			strike.sound = body and Audio.play("JetFlyby", body, { Skip = heard })
		end

		-- the bombs: away unless it is shot down first (or before one has landed: airstrikeDown)
		if not strike.dropped and not run.empty and t >= AirstrikePath.Release and not fall then
			strike.dropped = true
			for i in strike.spots do
				strike.bombs[i] = newBomb(jet)
			end
			for _, item in strike.stores do
				item.Transparency = 1
			end
		end
		if strike.dropped then
			for i, spot in strike.spots do
				if i <= strike.landed then
					continue
				elseif t >= AirstrikePath.lands(i) then
					strike.landed = i
					if hidden then
						local bomb = strike.bombs[i]
						strike.bombs[i] = nil
						if bomb then
							bomb:Destroy()
						end
					else
						land(strike, i)
					end
				else
					local bomb = strike.bombs[i]
					if bomb then
						bomb:PivotTo(AirstrikePath.bomb(run, i, spot, t))
						bomb.Parent = if hidden or t < AirstrikePath.lands(i) - Config.Fall then nil else workspace
					end
				end
			end
		end

		-- it passes over and speeds off: everything near shakes, the more the nearer. Not before, as it comes in: that would
		-- make the jet look like it stutters, and it has to be aimed at.
		if not hidden then
			local near = 1 - (at.Position - here()).Magnitude / Config.Shake
			if near > 0 then
				local fast = if fall then 1 else (AirstrikePath.speed(t) - Config.Slow) / (Config.Fast - Config.Slow)
				if fast > 0 then
					GrenadeController:rumble(math.min(math.sqrt(near), 1) * Config.ShakeMost * math.min(fast * 3, 1))
				end
			end
		end
		if not fall and t >= AirstrikePath.Finish then
			finish(id)
		end
	end
end

function AirstrikeController.init(_self)
	local fx = AbilityFx :: any
	fx.airstrike = airstrike
	fx.airstrikeDown = airstrikeDown
	fx.airstrikeOff = finish
end

function AirstrikeController.start(_self)
	RunService:BindToRenderStep("Airstrike", Enum.RenderPriority.Camera.Value + 2, update)
end

return AirstrikeController
