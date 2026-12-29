-- The menu's own pictures: made by art/lobby_ui/up/tiles.py, duel.py and scenes.py, and uploaded to the group. The maps' are in Shared/MapViews.
return {
	Duel = "rbxassetid://113273597935033",
	DuelWide = "rbxassetid://79074076587534",
	Quickplay = "rbxassetid://126725983583247", -- art/thumbnail/op_recruit.png, cropped (up/quickplay.jpg)
	Case = "rbxassetid://98645007198054",
	Locker = "rbxassetid://120072881894556",
	Rays = "rbxassetid://126487855879431", -- light, behind what comes out of a case (up/rays.py)
	-- Seige Points: one, and what the shop sells, the least first (made by art/currency/coins.py)
	Coin = "rbxassetid://88748312766437",
	Bundles = { "rbxassetid://85347475812389", "rbxassetid://139341018791614", "rbxassetid://103051473878985", "rbxassetid://128251788094175" },
	-- each agent from the hips up on nothing, by their id in Agents
	Agents = {
		Striker1 = "rbxassetid://73797784240247", -- Ace
		Scanner2 = "rbxassetid://140324404168492", -- Ghost
		Anchor2 = "rbxassetid://72608929766333", -- Graverobber
		Fragger1 = "rbxassetid://80679355939046", -- Jumper
		Anchor1 = "rbxassetid://78398101068348", -- Pigeon
		Smokes2 = "rbxassetid://99014653574332", -- Reaper
		Fragger2 = "rbxassetid://94525035672450", -- Recruit
		Smokes1 = "rbxassetid://107606001240695", -- Sailor
		Scanner1 = "rbxassetid://133202855167099", -- Zemlya
	} :: { [string]: string },
	-- each agent at work, for behind their page; the right side of the screen
	Scenes = {
		Striker1 = "rbxassetid://133584194808772", -- Ace
		Scanner2 = "rbxassetid://133173566031636", -- Ghost
		Anchor2 = "rbxassetid://136674134538586", -- Graverobber
		Fragger1 = "rbxassetid://93087789175773", -- Jumper
		Anchor1 = "rbxassetid://110753140247840", -- Pigeon
		Smokes2 = "rbxassetid://81606405659538", -- Reaper
		Fragger2 = "rbxassetid://115891126227561", -- Recruit
		Smokes1 = "rbxassetid://131200018461294", -- Sailor
		Scanner1 = "rbxassetid://95440710017668", -- Zemlya
	} :: { [string]: string },
	SceneShape = 1.09, -- how wide they are for their height
}
