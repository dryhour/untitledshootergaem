-- While we look out of something else (the Dropcam, a drone), our own body stands where we left it and we can see it:
-- crouched if we were, looking where we looked and still holding its gun. Whoever takes the view calls enter() first,
-- and leave() when the view is ours again (with CameraType back to Custom).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Held = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Held"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local BodyViewController = {
	away = false, -- looking out of something else
	pitch = 0, -- how far up we looked when we left (radians), for the body
}

local reasons: { [string]: boolean } = {} -- who has the view
local watchers: { (boolean) -> () } = {}
local body: Model? = nil
local look = Vector3.zAxis -- which way we looked when we left
local before: { [Instance]: number } = {} -- how see-through each part was: the body is hidden in first person

local function tell()
	for _, watcher in watchers do
		watcher(BodyViewController.away)
	end
end

-- `watcher` hears whenever we leave our body (true) or are back in it (false).
function BodyViewController.onChanged(_self, watcher: (boolean) -> ())
	table.insert(watchers, watcher)
end

function BodyViewController.enter(self, reason: string)
	reasons[reason] = true
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if self.away or not character or not humanoid or not root then
		return
	end
	-- a gun stays in its hands (GunController puts ours away on screen), anything else goes
	local tool = Held.get(player)
	if tool and not tool:HasTag("Gun") then
		Held.equip(player, nil)
	end
	look = camera.CFrame.LookVector
	self.pitch = math.asin(math.clamp(look.Y, -1, 1))
	self.away = true
	body = character
	table.clear(before)
	root:SetAttribute("KeepCrouch", root:GetAttribute("Crouching") == true) -- MovementSimulation
	tell()
end

function BodyViewController.leave(self, reason: string)
	reasons[reason] = nil
	if not self.away or next(reasons) then
		return
	end
	self.away = false
	local character = body
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root:SetAttribute("KeepCrouch", nil)
	end
	if humanoid and humanoid.Health > 0 and character == player.Character then -- not if it has died: everyone sees that
		for item, amount in before do
			if item:IsDescendantOf(character :: Model) then
				(item :: any).LocalTransparencyModifier = amount
			end
		end
		-- looking the way the body still does, not the way the Dropcam did
		camera.CFrame = CFrame.lookAlong(if root then root.Position else camera.CFrame.Position, look)
	end
	body = nil
	table.clear(before)
	tell()
end

local function update()
	local character = body
	if not character then
		return
	end
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			local part = item :: any
			if before[item] == nil then
				before[item] = part.LocalTransparencyModifier
			end
			if part.LocalTransparencyModifier ~= 0 then
				part.LocalTransparencyModifier = 0
			end
		end
	end
end

function BodyViewController.start(_self)
	-- after Roblox's camera, which hides the body in first person
	RunService:BindToRenderStep("BodyViewController", Enum.RenderPriority.Last.Value + 1, update)
end

return BodyViewController
