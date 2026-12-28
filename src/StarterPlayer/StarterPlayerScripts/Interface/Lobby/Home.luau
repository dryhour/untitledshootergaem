-- The home page: the modes, CASES and LOCKER on the left, how far you are to the next level under them, and the agent you play
-- most on the right, beside you (MenuCharacter). Pages says what the buttons open.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CareerStats = require(Shared:WaitForChild("CareerStats"))
local CrateConfig = require(Shared:WaitForChild("CrateConfig")) :: any
local MapPools = require(Shared:WaitForChild("MapPools")) :: any
local MapViews = require(Shared:WaitForChild("MapViews")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local Parts = require(components:WaitForChild("Parts")) :: any
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local MostPlayed = require(menu:WaitForChild("MostPlayed")) :: any
local Pictures = require(menu:WaitForChild("Pictures")) :: any
local Rail = require(menu:WaitForChild("Rail")) :: any
local Tile = require(menu:WaitForChild("Tile")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local GAP = 14
local SHARE = 0.33 -- of the screen's width: the buttons, all together
local WIDE, SHAPE = 620, 1.12 -- and at most, and how high they are for that

local Home = {
	onOpen = nil :: ((string, string?) -> ())?, -- a page, and the mode for PLAY's
}

local page: Frame? = nil
local card: any
local locker: any
local progress: any, badge: TextLabel, toNext: TextLabel, lastMatch: TextLabel

function Home.build(): Frame
	if page then
		return page
	end
	local frame = Kit.holder("HomePage", { Size = UDim2.fromScale(1, 1) })
	page = frame

	local function tile(info: any, open: string, mode: string?): any
		local new = Tile.new(info)
		new.frame.Parent = frame
		new.button.Activated:Connect(function()
			if Home.onOpen then
				Home.onOpen(open, mode)
			end
		end)
		return new
	end
	local names = { "5V5" }
	for _, map in MapPools.match do
		table.insert(names, string.upper(map))
	end
	local play = tile({ id = "PlayButton", name = "PLAY", note = table.concat(names, "  ·  "), picture = MapViews.image("Oilrig") }, "play", "match")
	play.pick(true)
	local modes = {
		tile({ id = "PracticeButton", name = "DEATHMATCH", picture = MapViews.image("La Vida") }, "play", "practice"),
		tile({ id = "DuelButton", name = "1V1", picture = Pictures.Duel }, "play", "duel"),
		tile({ id = "GunGameButton", name = "GUN GAME", picture = Pictures.GunGame }, "play", "gungame"),
	}
	local newest = CrateConfig.List[#CrateConfig.List]
	local cases = tile({ id = "CasesButton", name = "CASES", note = string.upper(newest.Name), over = true, noteColor = Color3.fromRGB(217, 184, 255), picture = Pictures.Case, color = Color3.fromRGB(89, 64, 110) }, "cases")
	locker = tile({ id = "LockerButton", name = "LOCKER", note = "", over = true, picture = Pictures.Locker, color = Color3.fromRGB(78, 85, 97) }, "locker")

	-- the level, and how the last match went
	local square
	square, badge = Kit.square(36, "1", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.5, 0) })
	badge.TextSize = 15
	toNext = Kit.text(14, { Name = "ToNext", Position = UDim2.new(0, 68, 0.5, -18), Size = UDim2.new(0.5, 0, 0, 18) })
	progress = Kit.bar({ Position = UDim2.new(0, 68, 0.5, 9), Size = UDim2.new(0.48, 0, 0, 4) })
	lastMatch = Kit.text(14, { Name = "LastMatch", RichText = true, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -20, 1, 0) })
	local level = Kit.panel({ Name = "Level", Parent = frame, square, toNext, progress.frame, lastMatch })

	card = MostPlayed.new()
	card.frame.Parent = frame
	card.button.Activated:Connect(function()
		if Home.onOpen then
			Home.onOpen("agents", card.agent)
		end
	end)

	Stage.arranged(function()
		local small = Stage.small
		local x = if small then 16 else Stage.inside.x
		local gap = if small then 6 else GAP
		local wide = math.floor(math.min(WIDE, Stage.width * SHARE))
		local room = Stage.height - Stage.top - (if small then 14 else 44)
		local all = math.floor(math.min(wide * SHAPE, room))
		local y = Stage.top + math.floor((room - all) / 2) -- in the middle, up and down
		local high = all - gap * (if small then 2 else 3)
		local shares = if small then { 0.46, 0.23, 0.31 } else { 0.41, 0.215, 0.295 } -- (the rest is the level's)
		local rows = {}
		for index, share in shares do
			rows[index] = math.floor(high * share)
		end

		play.frame.Position = UDim2.fromOffset(x, y)
		play.fit(Vector2.new(wide, rows[1]), if small then 24 else 46, small)
		y += rows[1] + gap
		local each = (wide - gap * 2) / 3
		for index, mode in modes do
			mode.frame.Position = UDim2.fromOffset(x + (index - 1) * (each + gap), y)
			mode.fit(Vector2.new(each, rows[2]), if small then 10 else 18, small)
		end
		y += rows[2] + gap
		local first = math.floor((wide - gap) * 0.55)
		for index, tile in { cases, locker } do
			tile.frame.Position = UDim2.fromOffset(if index == 1 then x else x + first + gap, y)
			tile.fit(Vector2.new(if index == 1 then first else wide - gap - first, rows[3]), if small then 13 else 24, small)
		end
		y += rows[3] + gap
		level.Visible = not small
		level.Position, level.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(wide, high - rows[1] - rows[2] - rows[3])

		-- you, in the middle of what is left, and what you play under your feet
		local left, right = x + wide, Stage.width - (if small then Rail.SMALL else Rail.WIDTH)
		local size, foot = if small then 0.6 else 1, if small then 14 else 46
		card.scale.Scale = size
		card.frame.Position = UDim2.new(0, math.floor((left + right) / 2), 1, -foot)
		Stage.free = Rect.new(left, Stage.bar, right, Stage.height - foot - card.frame.Size.Y.Offset * size)
	end)
	return frame
end

-- How many skins are in the locker.
function Home.skins(count: number)
	if locker then
		locker.note.Text = if count == 1 then "1 SKIN" else `{count} SKINS`
	end
end

function Home.level(level: number, xp: number, most: number, words: (number) -> string)
	badge.Text = tostring(level)
	toNext.Text = `{words(math.max(most - xp, 0))} XP TO LEVEL {level + 1}`
	progress.set(xp / math.max(most, 1))
end

function Home.career(career: any)
	if not career then
		return
	end
	local most = career.most or CareerStats.most(career.modes)
	if most then
		card.set(most.agent, most)
	end
	local last = CareerStats.last(career.modes)
	if last then
		local won = last.result == "win"
		lastMatch.Text = `LAST MATCH  <font color="#{(if won then Kit.Good else Kit.Bad):ToHex()}">{if won then "VICTORY" else "DEFEAT"} {last.mine} : {last.theirs}</font>`
	end
end

function Home.start(_self)
	Careers.get(Players.LocalPlayer.UserId, Home.career)
end

return Home
