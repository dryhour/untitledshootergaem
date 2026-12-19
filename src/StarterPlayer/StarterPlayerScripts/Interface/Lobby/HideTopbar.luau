-- The main menu draws its own buttons, so Roblox's top bar and everything on it (chat, player list, backpack)
-- are turned off, except the chat (for the party commands).
local StarterGui = game:GetService("StarterGui")

local HideTopbar = {}

function HideTopbar.start(_self)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
	-- SetCore fails until Roblox's own scripts are ready for it
	for _ = 1, 50 do
		if pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", false) then
			return
		end
		task.wait(0.1)
	end
	warn("HideTopbar: couldn't turn off the top bar")
end

return HideTopbar
