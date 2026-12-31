-- Pistol slides, and the bolts of the other guns: the parts called "Slide" or "Bolt" in a gun's model (GunBuilder gives them a Weld called SlideWeld
-- instead of a fixed one). A spring drives each: firing kicks it back, and it springs forward again; a gun
-- that has run dry holds it back until it is loaded again. Client only.
local RunService = game:GetService("RunService")

local RackPose = require(script.Parent:WaitForChild("RackPose"))
local Springs = require(script.Parent:WaitForChild("Utils"):WaitForChild("Springs"))

local SPEED = 55 -- how snappy the spring is
local DAMPING = 0.55 -- under 1, so it comes forward with a little bounce
local KICK = 115 -- how hard a shot throws it back (1 is all the way, per second)

local Slide = {}
Slide.__index = Slide

-- Make one for each gun that is drawn.
-- `delay`: seconds from the shot to the part going back, for guns whose bolt is worked by hand (SlideDelay).
function Slide.new(delay: number?): any
	return setmetatable({ spring = Springs.new(0, SPEED, DAMPING), delay = delay or 0 }, Slide)
end

-- A shot has just been fired.
function Slide.fire(self: any)
	if self.delay > 0 then
		task.delay(self.delay, function()
			self.spring:kick(KICK)
		end)
	else
		self.spring:kick(KICK)
	end
end

-- How far back the slide is, 0 (shut) to 1 (all the way back). `locked` holds it back.
function Slide.step(self: any, dt: number, locked: boolean): number
	self.spring.target = if locked then 1 else 0
	return math.clamp(self.spring:step(dt), 0, 1)
end

local running: { [Instance]: any } = {}
local rests: { [Weld]: CFrame } = {}

-- The slide of a gun that somebody else is holding, which moves from now until it is at rest; nil without one.
local function run(tool: Instance?): any
	if not tool or not (tool:IsA("Tool") or tool.Name == "HeldLook") then -- a tool, or a copy of one in a hand (Held)
		return nil
	end
	local active = running[tool]
	if active then
		return active.slide
	end
	local welds: { Weld } = {}
	for _, child in tool:GetChildren() do
		local weld = child:FindFirstChild("SlideWeld")
		if weld and weld:IsA("Weld") then
			rests[weld] = rests[weld] or weld.C0
			table.insert(welds, weld)
		end
	end
	if #welds == 0 then
		return nil
	end
	local slide = Slide.new(tool:GetAttribute("SlideDelay") :: number?)
	running[tool] = { slide = slide }
	local startedAt = os.clock()
	task.spawn(function()
		while tool.Parent do
			local dt = RunService.Heartbeat:Wait()
			local locked = tool:GetAttribute("Ammo") == 0 and tool:GetAttribute("Reloading") ~= true
			local progress = if RackPose.byHand(tool) then RackPose.progress(tool) else nil
			local pulled = if progress then RackPose.pull(progress) else 0
			local amount = math.max(Slide.step(slide, dt, locked), pulled)
			for _, weld in welds do
				local hinge = weld:GetAttribute("Hinge") :: CFrame?
				if hinge then -- a lever, which turns
					weld.C0 = RackPose.swing(hinge, if progress then RackPose.pull(progress, true) else 0, rests[weld])
					continue
				end
				local back = weld:GetAttribute("Back") :: Vector3
				weld.C0 = rests[weld] + back * ((weld:GetAttribute("Travel") :: number) * (if weld:GetAttribute("ByHand") then pulled else amount))
			end
			if amount == 0 and not progress and not locked and math.abs(slide.spring.velocity) < 0.01 and os.clock() - startedAt > slide.delay then
				break
			end
		end
		running[tool] = nil
	end)
	return slide
end

-- Moves it for the shot they have just fired.
function Slide.kick(tool: Instance?)
	local slide = run(tool)
	if slide then
		Slide.fire(slide)
	end
end

-- They have just drawn the gun, and pull it back by hand (RackPose).
function Slide.rack(tool: Instance?)
	if RackPose.byHand(tool) then
		run(tool)
	end
end

return Slide
