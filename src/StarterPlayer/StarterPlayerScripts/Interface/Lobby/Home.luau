-- The home page: the modes, CASES and LOCKER on the left, and you on the right (MenuCharacter). Pages says what the buttons open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrateConfig = require(Shared:WaitForChild("CrateConfig")) :: any
local MapViews = require(Shared:WaitForChild("MapViews")) :: any
local components = script.Parent.Parent:WaitForChild("Components")
local menu = components:WaitForChild("Menu")
local Kit = require(menu:WaitForChild("Kit")) :: any
local Pictures = require(menu:WaitForChild("Pictures")) :: any
local Tile = require(menu:WaitForChild("Tile")) :: any
local Stage = require(script.Parent.Stage)

local GAP = 14
local SHARE = 0.33 -- of the screen's width: the buttons, all together
local WIDE, SHAPE = 620, 1.04 -- and at most, and how high they are for that

local Home = {
	onOpen = nil :: ((string, string?) -> ())?, -- a page, and the mode for PLAY's
}

local page: Frame? = nil
local locker: any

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
	local play = tile({ id = "PlayButton", name = "PLAY", picture = MapViews.image("Oilrig") }, "play", "match")
	play.pick(true)
	local modes = {
		tile({ id = "RankedButton", name = "RANKED", picture = MapViews.image("Nuked Town") }, "play", "ranked"),
		tile({ id = "PracticeButton", name = "DEATHMATCH", picture = MapViews.image("La Vida") }, "play", "practice"),
		tile({ id = "DuelButton", name = "1V1", picture = Pictures.Duel }, "play", "duel"),
	}
	local newest = CrateConfig.List[#CrateConfig.List]
	local cases = tile({ id = "CasesButton", name = "CASES", note = string.upper(newest.Name), noteColor = Color3.fromRGB(217, 184, 255), picture = Pictures.Case, color = Color3.fromRGB(89, 64, 110) }, "cases")
	locker = tile({ id = "LockerButton", name = "LOCKER", note = "", picture = Pictures.Locker, color = Color3.fromRGB(78, 85, 97) }, "locker")

	Stage.arranged(function()
		local small = Stage.small
		local x = if small then 16 else Stage.inside.x
		local gap = if small then 6 else GAP
		local wide = math.floor(math.min(WIDE, Stage.width * SHARE))
		local room = Stage.height - Stage.top - (if small then 14 else 44)
		local all = math.floor(math.min(wide * SHAPE, room))
		local y = Stage.top + math.floor((room - all) / 2) -- in the middle, up and down
		local high = all - gap * 2
		local shares = if small then { 0.46, 0.23, 0.31 } else { 0.45, 0.235, 0.315 }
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

		-- you, in the middle of what is left
		Stage.free = Rect.new(x + wide, Stage.bar, Stage.width - Stage.side, Stage.height - (if small then 14 else 46))
	end)
	return frame
end

-- How many skins are in the locker.
function Home.skins(count: number)
	if locker then
		locker.note.Text = if count == 1 then "1 SKIN" else `{count} SKINS`
	end
end

return Home
