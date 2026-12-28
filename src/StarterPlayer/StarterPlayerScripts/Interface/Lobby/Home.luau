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
local Tile = require(menu:WaitForChild("Tile")) :: any
local Careers = require(script.Parent.Careers)
local Stage = require(script.Parent.Stage)

local GAP = 14
local WIDEST = 870

local Home = {
	onOpen = nil :: ((string, string?) -> ())?, -- a page, and the mode for PLAY's
}

local page: Frame? = nil
local card: any
local locker: any
local progress: any, badge: TextLabel, toNext: TextLabel, lastMatch: TextLabel

local function maps(mode: string): string
	local pool = MapPools[mode] or {}
	return if #pool == 1 then string.upper(pool[1]) else `{#pool} MAPS`
end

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
		tile({ id = "PracticeButton", name = "DEATHMATCH", note = maps("practice"), picture = MapViews.image("La Vida") }, "play", "practice"),
		tile({ id = "DuelButton", name = "1V1", note = maps("duel"), picture = Pictures.Duel }, "play", "duel"),
		tile({ id = "GunGameButton", name = "GUN GAME", note = maps("gungame"), picture = Pictures.GunGame }, "play", "gungame"),
	}
	local newest = CrateConfig.List[#CrateConfig.List]
	local cases = tile({ id = "CasesButton", name = "CASES", note = string.upper(newest.Name), noteColor = Color3.fromRGB(217, 184, 255), picture = Pictures.Case, whole = true }, "cases")
	locker = tile({ id = "LockerButton", name = "LOCKER", picture = Pictures.Locker, whole = true }, "locker")

	-- the level, and how the last match went
	local square
	square, badge = Kit.square(38, "1", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 24, 0.5, 0) })
	badge.TextSize = 17
	toNext = Kit.text(16, { Name = "ToNext", Position = UDim2.fromOffset(78, 20), Size = UDim2.new(0.5, 0, 0, 20) })
	progress = Kit.bar({ Position = UDim2.fromOffset(78, 50), Size = UDim2.new(0.5, -20, 0, 6) })
	lastMatch = Kit.text(19, { Name = "LastMatch", RichText = true, TextColor3 = Kit.Soft, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -24, 1, 0) })
	local level = Kit.panel({ Name = "Level", Parent = frame, square, toNext, progress.frame, lastMatch }, 0.24)

	card = MostPlayed.new()
	card.frame.Parent = frame
	card.button.Activated:Connect(function()
		if Home.onOpen then
			Home.onOpen("agents", card.agent)
		end
	end)

	Stage.arranged(function()
		local small = Stage.small
		local x, y = if small then 14 else 44, Stage.top + (if small then -4 else 6)
		local gap = if small then 8 else GAP
		local wide = math.min(WIDEST, Stage.width * (if small then 0.6 else 0.48))
		local strip = if small then 0 else 76
		local high = Stage.height - y - (if small then 10 else 28) - gap * 2 - (if strip > 0 then strip + gap else 0)
		local rows = { high * 0.44, high * 0.245, high * 0.315 }
		local function foot(row: number, share: number, most: number): number
			return math.floor(math.clamp(rows[row] * share, 26, most))
		end

		play.frame.Position = UDim2.fromOffset(x, y)
		play.fit(Vector2.new(wide, rows[1]), foot(1, 0.25, 84), if small then 28 else 50)
		y += rows[1] + gap
		local each = (wide - gap * 2) / 3
		for index, mode in modes do
			mode.frame.Position = UDim2.fromOffset(x + (index - 1) * (each + gap), y)
			mode.fit(Vector2.new(each, rows[2]), foot(2, 0.27, 50), if small then 16 else 22)
			mode.note.Visible = not small
		end
		y += rows[2] + gap
		local first = (wide - gap) * 0.555
		cases.frame.Position = UDim2.fromOffset(x, y)
		cases.fit(Vector2.new(first, rows[3]), foot(3, 0.26, 62), if small then 19 else 30)
		locker.frame.Position = UDim2.fromOffset(x + first + gap, y)
		locker.fit(Vector2.new(wide - gap - first, rows[3]), foot(3, 0.26, 62), if small then 19 else 30)
		y += rows[3] + gap
		level.Visible = strip > 0
		level.Position, level.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(wide, strip)

		local room = Stage.width - x - wide - (if small then 60 else 112) - 24
		card.scale.Scale = math.min(room / 470, if small then 0.62 else 1)
		card.frame.Position = UDim2.new(1, if small then -56 else -112, 1, if small then -14 else -44)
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
