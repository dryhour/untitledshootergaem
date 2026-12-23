-- Player side of the grenade: press to pull the pin, let go to throw, and the flight and blast
-- everyone sees, hears and feels. The server (GrenadeService) decides what it does.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Held = require(Shared:WaitForChild("Held"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Audio = require(Shared:WaitForChild("Audio"))
local Config = require(Shared:WaitForChild("GrenadeConfig"))
local GunConfig = require(Shared:WaitForChild("GunConfig"))
local ViewmodelMotion = require(Shared:WaitForChild("ViewmodelMotion"))
local ReplayLog = require(Shared:WaitForChild("ReplayLog"))
local GrenadeFlight = require(Shared:WaitForChild("GrenadeFlight"))
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local CoverController = require(script.Parent.CoverController)
local MouseController = require(script.Parent.MouseController)
local RoundController = require(script.Parent.RoundController)
local SmokeController = require(script.Parent.SmokeController)
local ViewmodelController = require(script.Parent.ViewmodelController)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Where the grenade in hand sits, in camera space
local HELD = CFrame.new(0.42, -0.74, -1.95) * CFrame.Angles(math.rad(8), math.rad(3), math.rad(-8))
local HELD_SCALE = 0.6 -- and how big it is drawn there
local WOUND = CFrame.new(0.25, 0.12, 0.3) -- where it is drawn back to while held ready
local WIND_TIME = 0.15 -- how long drawing it back takes

local context = Instance.new("InputContext")
context.Name = "GrenadeContext"
context.Enabled = false
local throwAction = Instance.new("InputAction")
throwAction.Name = "Throw"
for _, key in { "Fire", Enum.KeyCode.ButtonR2 } :: { any } do
	Keybinds.binding(key, throwAction)
end
throwAction.Parent = context
-- right click lobs it: the same, but an underhand toss
local lobAction = Instance.new("InputAction")
lobAction.Name = "Lob"
for _, key in { "Aim", Enum.KeyCode.ButtonL2 } :: { any } do
	Keybinds.binding(key, lobAction)
end
lobAction.Parent = context
context.Parent = script

local held: Tool? = nil
local viewmodel: any = nil -- from ViewmodelController
local motion: any = nil -- how it sways, from ViewmodelMotion
local shake = 0 -- 0 to 1, falling back to 0
local shaken = Vector2.zero -- degrees the shake has the view turned by now
local cooking: number? = nil -- when the pin was pulled, while it is still in hand
local lobbing = false -- it is held for a lob (right click) rather than a throw

type Flying = { state: GrenadeFlight.State, last: Vector3, model: Model, spin: CFrame, waiting: number, thrower: Player? }
local flying: { [number]: Flying } = {} -- those of a kill cam have their id below 0
local later: { () -> () } = {} -- smoke that came or went while a kill cam was playing

local GrenadeController = { networker = nil :: any }

local function isSmoke(tool: Instance): boolean
	return CollectionService:HasTag(tool, "SmokeGrenade")
end

local function drawnBack(): number
	return if cooking then math.clamp((os.clock() - cooking) / WIND_TIME, 0, 1) else 0
end

local function throw()
	if cooking and held then
		cooking = nil
		context.Enabled = false -- one throw
		GrenadeController.networker:fire("throw", camera.CFrame.LookVector, lobbing)
	end
end

local function refreshInput()
	if held == nil then
		cooking = nil -- before the context goes off, or that would count as letting go
	elseif MouseController.free then
		throw() -- the pin is out, so there is no calling it off
	end
	context.Enabled = held ~= nil and not MouseController.free
end

local function unequip()
	held = nil
	if viewmodel then
		ViewmodelController:destroy(viewmodel)
		viewmodel = nil
	end
	refreshInput()
end

local gripPose = ViewmodelController.gripPose
local RIGHT_HAND = gripPose(Vector3.new(0.12, -0.17, 0.05), Vector3.new(0.35, -0.6, 0.8), Vector3.new(-0.35, 1, 0.4)) -- closed round it
local LEFT_HAND = gripPose(Vector3.new(-0.2, 0.16, 0.03), Vector3.new(-0.45, -0.7, 0.6), Vector3.new(0.5, 0.8, 0.4)) -- on the pin
local PIN_PULLED = CFrame.new(-0.55, -0.1, 0.35) -- from there, once it is out

-- How one is held, for the kill cam.
GrenadeController.Held = { Offset = HELD, Scale = HELD_SCALE, Right = RIGHT_HAND, Left = LEFT_HAND }

local function equip(tool: Tool)
	unequip()
	held = tool
	local handle = tool:WaitForChild("Handle", 5) :: BasePart?
	if not handle or held ~= tool then
		return
	end
	viewmodel = ViewmodelController:buildItem(tool, handle, HELD_SCALE, RIGHT_HAND, LEFT_HAND)
	motion = ViewmodelMotion.new(GunConfig.Base.Springs)
	refreshInput()
end

local stopHeld: (() -> ())? = nil

local function watch(character: Model)
	unequip()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	if stopHeld then
		stopHeld()
	end
	-- what we hold (Shared/Held): tools stay in the Backpack
	stopHeld = Held.onChanged(function(who, child, was)
		if who ~= player or player.Character ~= character then
			return
		end
		if was and was == held then
			unequip()
		end
		if child and humanoid.Health > 0 and (CollectionService:HasTag(child, "Grenade") or isSmoke(child)) then
			equip(child)
		end
	end)
	humanoid.Died:Connect(unequip)
end

-- The explosion from Assets.Effects, plus a flash of light. Each emitter in it says how many
-- particles it throws (EmitCount) and how late (EmitDelay).
-- `sound` is which it makes (SoundConfig), if not a grenade's. `name` picks another effect than the grenade's.
local function blast(position: Vector3, silent: boolean?, sound: string?, name: string?)
	local source = ReplicatedStorage.Assets.Effects:FindFirstChild(name or "ExplosionVFX") :: Attachment?
	local effect = if source then source:Clone() else Instance.new("Attachment")
	effect.Position = position
	effect.Parent = workspace.Terrain

	local longest = 0
	for _, emitter in effect:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			local delay = emitter:GetAttribute("EmitDelay") or 0
			longest = math.max(longest, delay + emitter.Lifetime.Max)
			task.delay(delay, function()
				emitter:Emit(emitter:GetAttribute("EmitCount") or 20)
			end)
		end
	end

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 60)
	light.Range = 30
	light.Brightness = 6
	light.Parent = effect
	TweenService:Create(light, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	Debris:AddItem(effect, longest + 1)

	if not silent then
		Audio.play(sound or "GrenadeExplosion", position)
	end
end

-- Blurs the view, clearing up over BlurTime. `strength` is 0 to 1; a weaker blast never clears a stronger one's.
local blur: BlurEffect? = nil
local function blurView(strength: number)
	local effect = blur
	if not effect then
		effect = Instance.new("BlurEffect")
		effect.Name = "BlastBlur"
		effect.Size = 0
		effect.Parent = Lighting
		blur = effect
	end
	effect.Size = math.max(effect.Size, Config.BlurSize * strength)
	TweenService:Create(effect, TweenInfo.new(Config.BlurTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = 0 }):Play()
end

local function fly(dt: number)
	if not next(flying) then
		return
	end
	local params = GrenadeFlight.params()
	for id, grenade in flying do
		grenade.model.Parent = if id < 0 or not ReplayLog.active then workspace else nil
		grenade.waiting = math.min(grenade.waiting + dt, 0.25)
		while grenade.waiting >= GrenadeFlight.STEP do
			grenade.waiting -= GrenadeFlight.STEP
			grenade.last = grenade.state.position
			local hit = GrenadeFlight.step(grenade.state, params)
			if id > 0 and hit and hit > Config.RestSpeed and not RoundController:isMuted(grenade.thrower) then
				Audio.play("GrenadeBounce", grenade.state.position)
			end
		end
		if not grenade.state.resting then
			grenade.spin *= CFrame.Angles(8 * dt, 5 * dt, 0)
		end
		local at = grenade.last:Lerp(grenade.state.position, grenade.waiting / GrenadeFlight.STEP)
		grenade.model:PivotTo(CFrame.new(at) * grenade.spin)
	end
end

-- Called by GrenadeService: someone has thrown one.
function GrenadeController.flying(_self, id: number, position: Vector3, velocity: Vector3, smoke: boolean, thrower: Player?, flash: boolean?)
	ReplayLog.event("throw", nil, { id = id, position = position, velocity = velocity, smoke = smoke, flash = flash })
	local model = Instance.new("Model")
	model.Name = "Grenade"
	local parts = GrenadeFlight.parts(smoke, flash)
	for _, p in parts do
		p.Anchored = true
		p.CanQuery = false
		p.Parent = model
	end
	model.PrimaryPart = parts[1]
	model:PivotTo(CFrame.new(position))
	model.Parent = if ReplayLog.ignoring() then nil else workspace
	flying[id] = {
		state = { position = position, velocity = velocity, resting = false, gravity = Config.Gravity },
		last = position,
		model = model,
		spin = CFrame.identity,
		waiting = 0,
		thrower = thrower,
	}
end

local function land(id: number)
	local grenade = flying[id]
	if grenade then
		grenade.model:Destroy()
		flying[id] = nil
		ReplayLog.event("land", nil, { id = id })
	end
end

-- Called by GrenadeService: a flashbang went off, which has its own light and sound (AbilityService).
function GrenadeController.gone(_self, id: number)
	land(id)
end

-- Called by GrenadeService: a smoke grenade went off, and has `seconds` of smoke left.
function GrenadeController.smoked(_self, id: number, position: Vector3, seconds: number)
	land(id)
	if ReplayLog.active then
		local ends = os.clock() + seconds
		table.insert(later, function()
			if ends > os.clock() then
				SmokeController:spawn(id, position, ends - os.clock(), true)
			end
		end)
		return
	end
	SmokeController:spawn(id, position, seconds)
end

-- Called by GrenadeService: a blast blew this smoke cloud away.
function GrenadeController.smokeBlown(_self, id: number)
	if ReplayLog.active then
		table.insert(later, function()
			SmokeController:blow(id)
		end)
		return
	end
	SmokeController:blow(id)
end

-- Called by GrenadeService: a shot hurt this breakable part without breaking it. It pulses in a
-- white highlight, so you can see it can be broken.
local flickers: { [BasePart]: { highlight: Highlight, ends: number } } = {}
local FLICKER_TIME = 0.5 -- seconds it goes on after the last hit
local FLICKER_RATE = 4 -- pulses a second

local function flickerPart(part: BasePart)
	local now = os.clock()
	local flicker = flickers[part]
	if not flicker or not flicker.highlight.Parent then
		local highlight = Instance.new("Highlight")
		highlight.Name = "CoverFlicker"
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.FillColor = Color3.new(1, 1, 1)
		highlight.OutlineColor = Color3.new(1, 1, 1)
		highlight.Adornee = part
		highlight.Parent = part
		flicker = { highlight = highlight, ends = now + FLICKER_TIME } -- (task.spawn below runs at once, so it must already be in the future)
		flickers[part] = flicker
		local highlightOf = flicker
		task.spawn(function()
			while os.clock() < highlightOf.ends and highlight.Parent do
				-- brightest as it is hit, then swelling and dimming smoothly
				local pulse = 0.5 + 0.5 * math.cos((os.clock() - now) * FLICKER_RATE * math.pi * 2)
				local fade = math.clamp((highlightOf.ends - os.clock()) / FLICKER_TIME, 0, 1)
				highlight.FillTransparency = 1 - 0.5 * pulse * fade
				highlight.OutlineTransparency = 1 - 0.9 * pulse * fade
				highlight.Enabled = not SmokeController:blocks(camera.CFrame.Position, part.Position)
				task.wait()
			end
			highlight:Destroy()
			if flickers[part] == highlightOf then
				flickers[part] = nil
			end
		end)
	end
	flicker.ends = now + FLICKER_TIME
end

-- A bullet hit cover: the sound of what it is made of.
function GrenadeController.coverShot(_self, position: Vector3, sound: string)
	if typeof(position) == "Vector3" and type(sound) == "string" and sound:sub(1, 6) == "Cover/" then
		Audio.play("CoverShot", position, { Sound = sound })
	end
end

-- Once some of it has been broken off, the block is hidden and other parts are drawn for it.
function GrenadeController.coverHit(_self, part: BasePart?, _health: number)
	if ReplayLog.active or not part or not part:IsDescendantOf(workspace) then
		return -- not streamed in here
	end
	for _, piece in CoverController:visibleParts(part) do
		flickerPart(piece)
	end
end

-- What a blast does to us: the shake, and up close the blur and ringing. It goes by where our body is, not by what
-- we are looking out of (a Dropcam, a drone); dead, by where we are watching from.
local function feel(position: Vector3)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local at = if humanoid and humanoid.Health > 0 and head then head.Position else camera.CFrame.Position
	local distance = (at - position).Magnitude
	if distance < Config.RingRadius then
		blurView(1 - 0.5 * distance / Config.RingRadius)
		-- let the bang itself through first
		task.delay(Config.RingDelay, Audio.deafen, Config.RingTime, Config.RingRecovery)
	end
	local near = 1 - distance / Config.ShakeRadius
	shake = math.max(shake, math.clamp(near, 0, 1))
end

-- Called by GrenadeService, on every client.
function GrenadeController.exploded(_self, id: number, position: Vector3, thrower: Player?)
	land(id)
	if ReplayLog.active then
		return
	end
	ReplayLog.event("blast", nil, { position = position })
	blast(position, RoundController:isMuted(thrower))
	SmokeController:haze(position, 1)
	feel(position)
end

-- For the Airstrike (AirstrikeController): one of its blasts. `name` picks another effect than the grenade's, `sound` is
-- which it makes (none: silent), `haze` how big a cloud it leaves, `feel` whether it shakes us like a grenade.
function GrenadeController.strikeBlast(_self, position: Vector3, how: { name: string?, sound: string?, haze: number?, feel: boolean? })
	if ReplayLog.active then
		return
	end
	ReplayLog.event("blast", nil, { position = position, name = how.name })
	blast(position, how.sound == nil, how.sound, how.name)
	if how.haze then
		SmokeController:haze(position, how.haze)
	end
	if how.feel then
		feel(position)
	end
end

-- Keeps our view shaking at least this hard (0 to 1), called every frame while it should.
function GrenadeController.rumble(_self, strength: number)
	shake = math.max(shake, math.clamp(strength, 0, 1))
end

-- For the bomb: its own effect, and heard all over the map.
function GrenadeController.bombExploded(_self, position: Vector3)
	if ReplayLog.active then
		return
	end
	ReplayLog.event("blast", nil, { position = position, name = "BombExplosionVFX" })
	blast(position, false, "BombExplosion", "BombExplosionVFX")
	SmokeController:haze(position, 2) -- twice the size
	feel(position)
end

-- A kill cam starts or ends. What grenades do meanwhile isn't shown; smoke and broken cover are there when it is over.
function GrenadeController.setReplay(_self, on: boolean)
	CoverController:hold(on)
	if on then
		shake = 0 -- nothing of the blast that killed us
		if blur then
			blur.Size = 0
			TweenService:Create(blur, TweenInfo.new(0), { Size = 0 }):Play() -- (stops the one still going)
		end
		return
	end
	for id, grenade in table.clone(flying) do
		if id < 0 then
			grenade.model:Destroy()
			flying[id] = nil
		end
	end
	local waiting = later
	later = {}
	for _, change in waiting do
		change()
	end
end

-- Plays one of these again for the kill cam: "throw", "land" or "blast". Called inside Volume.inReplay.
function GrenadeController.again(self, kind: string, data: any)
	if kind == "throw" then
		self:flying(-data.id, data.position, data.velocity, data.smoke, nil, data.flash)
	elseif kind == "land" then
		land(-data.id)
	elseif kind == "blast" then
		blast(data.position, true, nil, data.name)
	end
end

-- Called by GrenadeService: cover is about to break, so start cutting it.
function GrenadeController.prepareBreak(_self, id: number, position: Vector3)
	CoverController:prepare(id, position)
end

-- Called by GrenadeService: and now it does.
function GrenadeController.breakCover(_self, id: number, position: Vector3, thrower: Player?, radius: number?)
	CoverController:blast(id, position, RoundController:isMuted(thrower), radius)
end

-- Called by GrenadeService: what broke before we joined.
function GrenadeController.brokenBefore(_self, blasts: { any })
	CoverController:catchUp(blasts)
end

local function update(dt: number)
	fly(dt)

	-- The camera keeps the turns we give it, so only the change since last frame is applied.
	shake = math.max(shake - dt / Config.ShakeTime, 0)
	local strength = shake * shake * Config.ShakeAngle
	local t = os.clock() * 18
	local turn = Vector2.new(math.noise(t, 0.5), math.noise(0.5, t)) * 2 * strength
	local delta = turn - shaken
	shaken = turn
	if strength > 0 or delta.Magnitude > 1e-5 then
		local roll = math.noise(t, t * 0.7) * strength -- the camera drops roll by itself every frame
		camera.CFrame *= CFrame.Angles(math.rad(delta.X), math.rad(delta.Y), math.rad(roll))
	end

	if viewmodel then
		local back = drawnBack()
		viewmodel.left = LEFT_HAND:Lerp(PIN_PULLED * LEFT_HAND, back)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lowered, moved = motion:step(dt, root, 0)
		ViewmodelController:pivotTo(viewmodel, camera.CFrame * HELD * CFrame.identity:Lerp(WOUND, back) * lowered * moved)
	end
end

-- Called by GrenadeService when a new round starts.
function GrenadeController.reset(_self)
	local ids = {}
	for id in flying do
		table.insert(ids, id)
	end
	for _, id in ids do
		land(id)
	end
	table.clear(later)
	SmokeController:clear()
	CoverController:reset()
end

function GrenadeController.init(self)
	self.networker = Networker.client.new("GrenadeService", self)
end

function GrenadeController.start(self)
	self.networker:fire("ready")
	local function pull(lob: boolean)
		if held and not cooking and not MouseController.free and not RoundController:refuseThrow() then
			cooking = os.clock()
			lobbing = lob
			if not isSmoke(held) then -- smoke can be held ready as long as you like
				self.networker:fire("cook")
			end
		end
	end
	throwAction.Pressed:Connect(function()
		pull(false)
	end)
	lobAction.Pressed:Connect(function()
		pull(true)
	end)
	throwAction.Released:Connect(function()
		if not lobbing then
			throw()
		end
	end)
	lobAction.Released:Connect(function()
		if lobbing then
			throw()
		end
	end)
	MouseController:onChanged(refreshInput)
	RunService:BindToRenderStep("GrenadeController", Enum.RenderPriority.Camera.Value + 3, update)

	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return GrenadeController
