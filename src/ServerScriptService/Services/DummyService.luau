-- Target dummies: anything tagged "Dummy" falls limp when it dies and comes back a moment later.
local CollectionService = game:GetService("CollectionService")

local DeathService = require(script.Parent.DeathService)

local RESPAWN_TIME = 3

local DummyService = {}

local function setup(dummy)
	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	local root = dummy:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or dummy:GetAttribute("DummyReady") then
		return
	end
	dummy:SetAttribute("DummyReady", true)
	root.Anchored = true -- stays put while being shot
	local template = dummy:Clone()
	template:SetAttribute("DummyReady", nil)
	local parent = dummy.Parent
	DeathService:prepare(dummy)
	humanoid.Died:Once(function()
		task.wait(RESPAWN_TIME)
		dummy:Destroy()
		template.Parent = parent -- the tag on the copy runs setup again
	end)
end

function DummyService.init(_self)
	CollectionService:GetInstanceAddedSignal("Dummy"):Connect(function(dummy)
		task.defer(setup, dummy)
	end)
	for _, dummy in CollectionService:GetTagged("Dummy") do
		setup(dummy)
	end
end

return DummyService
