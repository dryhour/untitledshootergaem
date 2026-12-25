-- The in-game HUD's one ScreenGui, built at runtime out of the components in Interface/Components/Hud. Each HUD module
-- (TopBar, Minimap, InventoryHud, GunHud, ...) takes its own parts from `Hud.parts()` and fills them in; everything
-- starts hidden, and is shown by the module that has something to show.
--
-- Nothing is read from StarterGui. The drawings kept there (MainHud, Shop, Backup) are only for designing in Studio:
-- the copies Roblox makes of them for the player are removed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local FLAGS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FLAGS"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local Pieces = Components:WaitForChild("Hud")
local AbilityBar = require(Pieces:WaitForChild("AbilityBar"))
local Labels = require(Pieces:WaitForChild("Labels"))
local Loadout = require(Pieces:WaitForChild("Loadout"))
local Minimap = require(Pieces:WaitForChild("Minimap"))
local Notice = require(Pieces:WaitForChild("Notice"))
local ProgressBar = require(Pieces:WaitForChild("ProgressBar"))
local Prompt = require(Pieces:WaitForChild("Prompt"))
local TopBar = require(Pieces:WaitForChild("TopBar"))
local Vitals = require(Pieces:WaitForChild("Vitals"))

local DESIGNS = { MainHud = true, Shop = true, Backup = true } -- in StarterGui
local SLOTS = { "MAIN", "SIDEARM", "KNIFE", "GADGET", "GADGET", "GADGET", "GADGET" }
local ORANGE = Color3.fromRGB(255, 170, 0)

local Hud = {
	covered = false, -- the shop is open: none of the HUD shows (see cover)
}

local function make(): (ScreenGui, any)
	local parts = {
		topBar = TopBar.new(),
		minimap = Minimap.new(),
		loadout = Loadout.new(SLOTS),
		abilityBar = AbilityBar.new(),
		vitals = Vitals.new(),
		ammo = Labels.ammo(),
		gunStatus = Labels.gunStatus(),
		spectateName = Labels.spectateName(),
		spectateHint = Labels.spectateHint(),
		buyTime = Notice.new("BuyTimeLabel", 0.15),
		bombNotice = Notice.new("BombNotice", 0.205),
		afkNotice = Notice.new("AfkNotice", 0.33),
		passivePrompt = Prompt.new(ORANGE, { Name = "PassivePrompt", LayoutOrder = 4, Size = UDim2.fromScale(0.7, 0.2) }),
		passiveProgress = ProgressBar.new(5),
		mouseHint = Prompt.new(Parts.White, {
			Name = "MouseHint",
			Position = UDim2.fromScale(0.5, 0.27),
			Size = UDim2.fromScale(0.25, 0.05),
		}),
		bombPrompt = Prompt.new(ORANGE, { Name = "BombPrompt", LayoutOrder = 1, Size = UDim2.fromScale(0.5, 0.2) }),
		pickupPrompt = Prompt.new(Parts.White, { Name = "PickupPrompt", LayoutOrder = 2, Size = UDim2.fromScale(0.7, 0.25) }),
		bombProgress = ProgressBar.new(3),
		killFeed = New "Frame" {
			Name = "KillFeed",
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.2, 0.5),
			New "UIListLayout" {
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			},
		},
	}
	-- on a short screen these are bigger than their share of it (TouchControls makes the room for that)
	for _, part in { parts.gunStatus, parts.spectateName, parts.spectateHint } do
		Parts.fit(Parts.boost).Parent = part
	end
	for _, part in { parts.abilityBar, parts.vitals, parts.buyTime, parts.bombNotice, parts.afkNotice, parts.mouseHint } do
		Parts.fit(Parts.boost).Parent = part.frame
	end
	Parts.fit(function()
		return math.min(Parts.boost(), 1.2) -- (it is big already)
	end).Parent = parts.ammo
	parts.prompts = New "Frame" { -- what you can do right here, one above the other
		Name = "Prompts",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.5, 0.75),
		Size = UDim2.fromScale(0.3, 0.2),
		New "UIListLayout" {
			Padding = UDim.new(0.2, 0),
			VerticalFlex = Enum.UIFlexAlignment.SpaceEvenly,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
		Parts.fit(Parts.boost),
		parts.bombPrompt,
		parts.pickupPrompt,
		parts.bombProgress,
		parts.passivePrompt,
		parts.passiveProgress,
	}
	local screen: ScreenGui = New "ScreenGui" {
		Name = "HUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 3,
		ZIndexBehavior = Enum.ZIndexBehavior.Global,
		Parts.padding(0.025, 0.025, 0.05, 0.035),
		parts.minimap,
		parts.killFeed,
		parts.loadout,
		parts.spectateName,
		parts.spectateHint,
		parts.gunStatus,
		parts.ammo,
		parts.vitals,
		parts.abilityBar,
		parts.topBar,
		parts.prompts,
		parts.mouseHint,
		parts.buyTime,
		parts.bombNotice,
		parts.afkNotice,
	}

	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- Roblox's bar at the top right: ours is in Vitals
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen.Parent = playerGui
	local function drop(child: Instance)
		if DESIGNS[child.Name] then
			task.defer(child.Destroy, child)
		end
	end
	playerGui.ChildAdded:Connect(drop)
	for _, child in playerGui:GetChildren() do
		drop(child)
	end
	return screen, parts
end

local gui: ScreenGui? = nil
local made: any = nil

function Hud.gui(): ScreenGui
	if not gui then
		gui, made = make()
	end
	return gui :: ScreenGui
end

-- The components, by name (see make).
function Hud.parts(): any
	Hud.gui()
	return made
end

-- Hides all of the HUD while `on`, and brings it back as it was: for the shop.
function Hud.cover(on: boolean)
	Hud.covered = on
	Hud.gui().Enabled = not on
end

-- Whether the match HUD (the top bar, the minimap and the loadout) may show yet: in a match, once the player
-- has picked (locked in) their agent. Without matches nobody picks, so it always may.
function Hud.picked(): boolean
	if Players.LocalPlayer:GetAttribute("InTutorial") then
		return true
	end
	if not (FLAGS.MATCHES_ENABLED and FLAGS.TEAMS_ENABLED) then
		return true
	end
	return Players.LocalPlayer:GetAttribute("Locked") == true
end

return Hud
