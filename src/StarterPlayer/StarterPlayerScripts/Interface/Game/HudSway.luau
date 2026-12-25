-- Parts of the HUD that drift when the camera turns, then ease back where they were once it stops. They lag behind the
-- turn: look right and they slide left, a little, then settle. One spring is shared and each part takes a share of it
-- (its `strength`), so the loadout, the ammo and the health bar drift by different amounts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComfortSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ComfortSettings"))

local KICK = 55 -- pixels/second of drift speed added for each degree turned
local STIFFNESS = 90 -- how hard the spring pulls back to the middle
local DAMPING = 11 -- how quickly it stops swinging (lower: more wobble)
local MAX = 40 -- the most it drifts, in pixels
local MAX_TURN = 12 -- degrees per frame counted: a camera snap (respawn, spectating) doesn't fling it

local HudSway = {}

type Part = { part: GuiObject, base: UDim2, strength: number, dx: number, dy: number }
local parts: { Part } = {}
local x, y, vx, vy = 0, 0, 0, 0
local lastLook: Vector3? = nil
local started = false

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if camera and dt > 0 then
		local look = camera.CFrame.LookVector
		if lastLook then
			-- how far it turned sideways (yaw) and up or down (pitch), in degrees
			local flatNow, flatThen = Vector3.new(look.X, 0, look.Z), Vector3.new(lastLook.X, 0, lastLook.Z)
			local yaw = 0
			if flatNow.Magnitude > 1e-3 and flatThen.Magnitude > 1e-3 then
				yaw = math.deg(math.atan2(flatThen:Cross(flatNow).Y, flatThen:Dot(flatNow)))
			end
			local pitch = math.deg(math.asin(math.clamp(look.Y, -1, 1)) - math.asin(math.clamp(lastLook.Y, -1, 1)))
			yaw = math.clamp(yaw, -MAX_TURN, MAX_TURN)
			pitch = math.clamp(pitch, -MAX_TURN, MAX_TURN)
			-- looking right (yaw is negative that way round) slides the HUD left, looking up slides it down
			vx += yaw * KICK
			vy += pitch * KICK
		end
		lastLook = look
	end
	if not ComfortSettings.hudsway then
		x, y, vx, vy = 0, 0, 0, 0 -- turned off in Settings: everything rests in its place
	end
	dt = math.min(dt, 1 / 20)
	vx += (-STIFFNESS * x - DAMPING * vx) * dt
	vy += (-STIFFNESS * y - DAMPING * vy) * dt
	x = math.clamp(x + vx * dt, -MAX, MAX)
	y = math.clamp(y + vy * dt, -MAX, MAX)
	for _, item in parts do
		local part = item.part
		local parent = part.Parent
		if parent and parent:IsA("GuiObject") and parent:GetAttribute("GlitchWrap") then
			-- Glitch put this label in a frame after it was added: the frame is what moves (the label stays in
			-- the middle of it, or it would be pushed out of its own frame and off the screen)
			part.Position = UDim2.fromScale(0.5, 0.5)
			item.part = parent
			item.dx, item.dy = 0, 0
			part, parent = parent, parent.Parent
		end
		if parent then
			local dx, dy = x * item.strength, y * item.strength
			-- never drift off the screen (or out of the frame it is in): where it rests is where it is now,
			-- less what we moved it by last frame
			if parent:IsA("GuiBase2d") and parent.AbsoluteSize.X > 0 then
				local size, at, room = part.AbsoluteSize, part.AbsolutePosition, parent.AbsoluteSize
				local restX, restY = at.X - item.dx - parent.AbsolutePosition.X, at.Y - item.dy - parent.AbsolutePosition.Y
				-- (a part the design puts a little off the screen is pulled back on)
				dx = math.clamp(dx, -restX, math.max(room.X - size.X - restX, -restX))
				dy = math.clamp(dy, -restY, math.max(room.Y - size.Y - restY, -restY))
			end
			item.dx, item.dy = dx, dy
			part.Position = item.base + UDim2.fromOffset(dx, dy)
		end
	end
end

-- Makes `part` drift with the camera. `strength` is its share (1 is all of it). A label that Glitch put in a "Wrap" frame
-- moves that frame instead. Its position now is where it comes back to.
function HudSway.add(part: GuiObject, strength: number?)
	local parent = part.Parent
	if parent and parent:IsA("GuiObject") and parent.Name == part.Name .. "Wrap" then
		part = parent
	end
	for _, item in parts do
		if item.part == part then
			return
		end
	end
	table.insert(parts, { part = part, base = part.Position, strength = strength or 1, dx = 0, dy = 0 })
	if not started then
		started = true
		RunService:BindToRenderStep("HudSway", Enum.RenderPriority.Camera.Value + 1, step)
	end
end

-- Where `part` rests, without its drift.
local function find(part: GuiObject): Part?
	for _, item in parts do
		if item.part == part or (item.part == part.Parent and item.part:GetAttribute("GlitchWrap")) then
			return item
		end
	end
	return nil
end

-- What to move: the frame Glitch put a label in, or the part itself.
local function outer(part: GuiObject): GuiObject
	local parent = part.Parent
	return if parent and parent:IsA("GuiObject") and parent:GetAttribute("GlitchWrap") then parent else part
end

function HudSway.rest(part: GuiObject): UDim2
	local item = find(part)
	return if item then item.base else outer(part).Position
end

-- Puts it somewhere else, for good.
function HudSway.place(part: GuiObject, position: UDim2)
	local item = find(part)
	if item then
		item.base = position
	end
	outer(part).Position = position
end

return HudSway
