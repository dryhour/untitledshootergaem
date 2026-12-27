-- Everyone drawn with one of the new bodies (Shared/PlayerBody) blinks now and then, and the dead have their eyes shut.
-- Only looks, and only here. The lids are bones in the head (art/agents/lids.py); the `head` bone they hang from has the
-- tag below, so every copy of a body is found by itself: people, the menus' characters, the shop's picture.
-- Between blinks nothing runs but a timer for each head.
local CollectionService = game:GetService("CollectionService")

local TAG = "Blinks"
local UPPER, LOWER = math.rad(-36), math.rad(14) -- how far each lid turns to shut
local EVERY = NumberRange.new(2.2, 6) -- seconds between blinks
local TWICE = 0.15 -- how often a second one comes right after
local SHUTTING, OPENING = 0.07, 0.13 -- seconds
local SEEN = 60 -- studs from the camera: further off nobody sees it
local TURNS = { lid_up_l = UPPER, lid_up_r = UPPER, lid_lo_l = LOWER, lid_lo_r = LOWER }

type Lid = { bone: Bone, turn: number }

local BlinkController = {}

local random = Random.new()
local watched: { [Instance]: true } = {} -- the heads with a timer

-- How far shut the eyes are: 0 open, 1 shut. (Transform, not CFrame: a CFrame set before a body is first drawn is taken
-- for how it is at rest, and doesn't show.)
local function set(lids: { Lid }, shut: number)
	for _, lid in lids do
		lid.bone.Transform = CFrame.Angles(lid.turn * shut, 0, 0)
	end
end

local function move(lids: { Lid }, from: number, to: number, seconds: number)
	local passed = 0
	while passed < seconds do
		passed += task.wait()
		set(lids, from + (to - from) * math.min(passed / seconds, 1))
	end
end

local function watch(head: Instance)
	-- a drawing (PlayerBody.still) has all the bones in each of its meshes: only the head's count
	local part = head:FindFirstAncestorWhichIsA("BasePart")
	if not part or (part.Name:find("^PlayerBase_") and part.Name ~= "PlayerBase_Head") then
		return
	end
	local lids: { Lid } = {}
	for name, turn in TURNS do
		local bone = head:FindFirstChild(name)
		if bone and bone:IsA("Bone") then
			table.insert(lids, { bone = bone, turn = turn })
		end
	end
	local body = head:FindFirstAncestorWhichIsA("Model")
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	local fallen = body ~= nil and body.Name == "Body" -- DeathController's limp copy
	set(lids, if fallen then 1 else 0)
	while not fallen do
		task.wait(random:NextNumber(EVERY.Min, EVERY.Max))
		if not head:HasTag(TAG) or not head:IsDescendantOf(game) then
			return
		end
		if humanoid and humanoid.Health <= 0 then
			set(lids, 1)
			return
		end
		local camera = workspace.CurrentCamera
		if part:IsDescendantOf(workspace) and (part.Position - camera.CFrame.Position).Magnitude > SEEN then
			continue
		end
		for _ = 1, if random:NextNumber() < TWICE then 2 else 1 do
			move(lids, 0, 1, SHUTTING)
			move(lids, 1, 0, OPENING)
		end
	end
end

function BlinkController.start(_self)
	local function added(head: Instance)
		if not head:IsDescendantOf(game:GetService("ReplicatedStorage")) then
			-- (one that was put away and comes back may still have its timer)
			task.defer(function() -- once the rest of it is there
				if not watched[head] then
					watched[head] = true
					watch(head)
					watched[head] = nil
				end
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(added)
	for _, head in CollectionService:GetTagged(TAG) do
		added(head)
	end
end

return BlinkController
