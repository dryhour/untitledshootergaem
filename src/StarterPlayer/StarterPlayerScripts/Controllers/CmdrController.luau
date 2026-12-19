-- Cmdr's console, on [, for admins (CmdrService says who is one and checks every command).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local CmdrController = {}

function CmdrController.start(_self)
	task.spawn(function()
		-- the server makes CmdrClient when it loads Cmdr, which in a live server can be after we start
		local client = ReplicatedStorage:WaitForChild("CmdrClient", 30)
		if not client then
			warn("Cmdr: CmdrClient never appeared (is Cmdr installed, and did CmdrService start?)")
			return
		end
		local Cmdr = require(client) :: any
		local function allow()
			local admin = player:GetAttribute("Admin") == true
			Cmdr:SetActivationKeys(if admin then { Enum.KeyCode.LeftBracket } else {})
			Cmdr:SetEnabled(admin)
		end
		player:GetAttributeChangedSignal("Admin"):Connect(allow)
		allow()
	end)
end

return CmdrController
