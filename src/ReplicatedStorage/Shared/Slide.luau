-- Pistol slides, and the bolts of the other guns: the parts called "Slide" or "Bolt" in a gun's model (GunBuilder gives them a Weld called SlideWeld
-- instead of a fixed one). A spring drives each: firing kicks it back, and it springs forward again; a gun
-- that has run dry holds it back until it is loaded again. Client only.
local RunService = game:GetService("RunService")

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

local running: { [Tool]: any } = {}
local rests: { [Weld]: CFrame } = {}

-- Moves the slide on a gun that somebody else is holding, for the shot just fired.
function Slide.kick(tool: Instance?)
	if not tool or not tool:IsA("Tool") then
		return
	end
	local active = running[tool]
	if active then
		Slide.fire(active.slide)
		return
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
		return
	end
	local slide = Slide.new(tool:GetAttribute("SlideDelay") :: number?)
	Slide.fire(slide)
	running[tool] = { slide = slide }
	local startedAt = os.clock()
	task.spawn(function()
		while tool.Parent do
			local dt = RunService.Heartbeat:Wait()
			local locked = tool:GetAttribute("Ammo") == 0 and tool:GetAttribute("Reloading") ~= true
			local amount = Slide.step(slide, dt, locked)
			for _, weld in welds do
				local back = weld:GetAttribute("Back") :: Vector3
				weld.C0 = rests[weld] + back * ((weld:GetAttribute("Travel") :: number) * amount)
			end
			if amount == 0 and not locked and math.abs(slide.spring.velocity) < 0.01 and os.clock() - startedAt > slide.delay then
				break
			end
		end
		running[tool] = nil
	end)
end

return Slide
