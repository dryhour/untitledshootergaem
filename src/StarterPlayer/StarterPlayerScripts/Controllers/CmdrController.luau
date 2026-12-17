-- Cmdr's console, on F2, for admins (CmdrService says who is one and checks every command).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local CmdrController = {}

function CmdrController.start(_self)
	local client = ReplicatedStorage:WaitForChild("CmdrClient", 20)
	if not client then
		return -- Cmdr isn't installed
	end
	local Cmdr = require(client) :: any
	local function allow()
		local admin = player:GetAttribute("Admin") == true
		Cmdr:SetActivationKeys(if admin then { Enum.KeyCode.F2 } else {})
		Cmdr:SetEnabled(admin)
	end
	player:GetAttributeChangedSignal("Admin"):Connect(allow)
	allow()
end

return CmdrController
