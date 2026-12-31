-- The agent select screen at the start of a match (MatchService's "select" phase): click an agent to see its
-- kit, then LOCK IN. Agents a teammate has locked in can't be picked. Your team's picks are along the bottom, with
-- its bots, who pick once every player has.
-- The game is seen through it from Workspace.CharacterSelect.Camera, looking at its Character, which takes on a
-- little of the colour of the agent we are looking at and wears what they do. Nobody stands there until an agent is clicked; then it
-- stands at ease, swaying a little (AgentStand). With ABILITIES it also shows one of that agent's abilities (EMOTES),
-- again each time the Character is clicked. The camera drifts in slowly and round it all the while, and keeps its head in
-- the middle. All of that is on this client only. Styled like the shop: see-through black, Roboto, square.
-- The agents are only their pictures; the kit beside them says who it is, what they are and what they carry.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityFx = require(Shared:WaitForChild("AbilityFx")) :: any -- with what AbilityLooksController adds to it
local AgentLooks = require(Shared:WaitForChild("AgentLooks"))
local Agents = require(Shared:WaitForChild("Agents"))
local Bots = require(Shared:WaitForChild("Bots"))
local EnemyFlames = require(Shared:WaitForChild("EnemyFlames"))
local Keybinds = require(Shared:WaitForChild("Keybinds"))
local Shop = require(Shared:WaitForChild("Shop"))
local Audio = require(Shared:WaitForChild("Audio"))
local Button = require(Shared:WaitForChild("UI"):WaitForChild("Button"))
local UI = require(Shared:WaitForChild("Utils"):WaitForChild("WhiteUI"))
local Components = script.Parent.Parent:WaitForChild("Components")
local New = require(Components:WaitForChild("New"))
local Parts = require(Components:WaitForChild("Parts"))
local CreditText = require(Components:WaitForChild("CreditText"))
local ItemIcon = require(Components:WaitForChild("ItemIcon"))
local AgentStand = require(script.Parent.AgentStand)
local Hud = require(script.Parent.Hud)
local GrenadeController = require(script.Parent.Parent.Parent.Controllers.GrenadeController)
local MatchController = require(script.Parent.Parent.Parent.Controllers.MatchController)
local MouseController = require(script.Parent.Parent.Parent.Controllers.MouseController)

local TILE = 96
local GAP = 8
local NEED = Vector2.new(1104, 630) -- the pixels it all takes, beside and under each other
local SHEER = 0.4 -- how see-through the black boxes are
local PANEL = 0.3 -- and the kit panel, which has more to read on it
local TINT = 0.3 -- how far the Character goes toward the agent's colour (BodyTintController's)
local SCENE = "CharacterSelect"
-- Where Workspace.CharacterSelect.Camera is, for when it hasn't streamed in yet.
local FALLBACK_VIEW = CFrame.new(-384.59, 40.77, 161.41) * CFrame.Angles(0, math.rad(-135), 0)
-- The camera: each click it eases out (OUT seconds) to PULL studs further back and ORBIT degrees round, then drifts in
-- to its place over IN seconds; it always sways SWAY degrees.
local FOLLOW = 4 -- how quickly it goes after the head
local OUT, IN = 0.7, 7
local PULL = 2
local ORBIT = 14
local SWAY = 1.5
local APPEAR = 0.2 -- seconds the Character takes to fade in

local FINAL_SECONDS = 5 -- the last of these seconds tick, with the timer red and jumping
local FINAL_TICK = "FinalTicksUI" -- in Assets.Sounds, as the round timer's

local FX = "AgentSelect" -- what our abilities' looks are called

local ABILITIES = false -- whether an agent shows one of their abilities as they are clicked; off for now: they only stand

-- The ability for each agent. Shows are its looks, each At that many seconds in; Clear takes them
-- away. They are given the Character, its place, and that place on the floor.
type Show = { At: number, Do: (character: Model, place: CFrame, floor: CFrame) -> () }
type Emote = { Shows: { Show }, Clear: (character: Model) -> () }
local function strikeBehind(at: CFrame, speed: number)
	GrenadeController:strikeBlast(at.Position, {}) -- without its sound, which is too loud here
	AbilityFx.sound(at.Position, "Explosions", 0.3, speed)
end

local EMOTES: { [string]: Emote } = {
	Fragger1 = { -- in front of a Voltage Rift, electricity on their arms
		Shows = {
			{ At = 0, Do = function(character, place)
				AbilityFx.riftPortal(FX, place * CFrame.new(0, 0, 5), 0)
				AbilityFx.sound((place * CFrame.new(0, 0, 5)).Position, "Glitch", 0.5, 1.2)
				CollectionService:AddTag(character, "RiftAiming")
			end },
		},
		Clear = function(character)
			AbilityFx.riftClose(FX)
			CollectionService:RemoveTag(character, "RiftAiming")
		end,
	},
	Fragger2 = { -- in Flame Armor
		Shows = {
			{ At = 0, Do = function(character)
				character:SetAttribute(EnemyFlames.Ours, true) -- orange, as yours will be: never the enemy's blue
				CollectionService:AddTag(character, "FireArmored")
			end },
		},
		Clear = function(character)
			CollectionService:RemoveTag(character, "FireArmored")
		end,
	},
	Scanner1 = { -- the ground shakes under them
		Shows = {
			{ At = 1, Do = function(_, _, floor)
				AbilityFx.mudLand(FX, floor.Position, nil)
				AbilityFx.sound(floor.Position, "RockBreak", 0.7, 0.8)
			end },
			{ At = 2.4, Do = function()
				AbilityFx.mudEnd(FX)
			end },
		},
		Clear = function()
			AbilityFx.mudEnd(FX)
		end,
	},
	Smokes1 = { -- over Soothe
		Shows = {
			{ At = 0, Do = function(character)
				AbilityFx.sootheOn(FX, character:FindFirstChild("HumanoidRootPart"))
			end },
			{ At = 1.6, Do = function() -- it is bright enough to hide their legs
				AbilityFx.sootheOff(FX)
			end },
		},
		Clear = function()
			AbilityFx.sootheOff(FX)
		end,
	},
	Anchor1 = { -- in front of Fire Crackers going off
		Shows = {
			{ At = 0, Do = function(_, _, floor)
				AbilityFx.crackersOn(FX, (floor * CFrame.new(0, 0, 7)).Position, nil)
			end },
			{ At = 0.35, Do = function(_, _, floor)
				AbilityFx.crackersPop(FX, false)
				AbilityFx.sound((floor * CFrame.new(0, 0, 7)).Position, "Explosions", 0.25, 1.5)
			end },
			{ At = 0.8, Do = function(_, _, floor)
				AbilityFx.crackersPop(FX, false)
				AbilityFx.sound((floor * CFrame.new(0, 0, 7)).Position, "Explosions", 0.25, 1.7)
			end },
			{ At = 1.4, Do = function(_, _, floor)
				AbilityFx.crackersPop(FX, true)
				AbilityFx.sound((floor * CFrame.new(0, 0, 7)).Position, "Explosions", 0.4, 1.3)
			end },
			{ At = 2.4, Do = function()
				AbilityFx.crackersOff(FX)
			end },
		},
		Clear = function()
			AbilityFx.crackersOff(FX)
		end,
	},
	Striker1 = { -- in front of an Airstrike coming down
		Shows = {
			{ At = 0.4, Do = function(_, _, floor)
				strikeBehind(floor * CFrame.new(-6, 0, 12), 1.5)
			end },
			{ At = 0.8, Do = function(_, _, floor)
				strikeBehind(floor * CFrame.new(6, 0, 12), 1.6)
			end },
			{ At = 1.3, Do = function(_, _, floor)
				strikeBehind(floor * CFrame.new(0, 0, 14), 1.2)
			end },
		},
		Clear = function() end,
	},
	Anchor2 = { Shows = {}, Clear = function() end }, -- (nothing made for these two yet)
	Smokes2 = { Shows = {}, Clear = function() end },
	Scanner2 = { Shows = {}, Clear = function() end },
}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AgentSelect = {}

local gui: ScreenGui, shade: ScreenGui
local small = false -- laid out for a phone (see arrange)
local timer: TextLabel, nameLabel: TextLabel, roleLabel: TextLabel, colorBar: Frame
local content: Frame, contentScale: UIScale, roster: Frame, heading: TextLabel, kit: Frame, kitScale: UIScale, kitHeading: TextLabel
local cardWidth = 176 -- of the team's cards
local kitList: Frame, lockButton: TextButton, lockStroke: UIStroke, teamRow: Frame
local tiles: { [string]: { button: TextButton, taken: TextLabel, stroke: UIStroke } } = {}
local timerScale: UIScale
local lastSecond = 0 -- the whole second the timer last showed, for ticking as it changes
local looking: string? = nil -- the agent we have clicked
local shownKit: string? = nil -- the agent whose kit is showing
local showing = false
local bodyColors: { [BasePart]: Color3 } = {} -- the scene's Character as it was made
-- the scene's Character while we are posing it: its root, where that, its head and the floor were, and its joints
type Actor = {
	model: Model,
	root: BasePart,
	head: BasePart,
	parts: { BasePart | Decal }, -- everything of it that can be seen
	home: CFrame,
	headHeight: number,
	floor: number,
	anchored: boolean,
	joints: { [string]: Motor6D },
}
local actor: Actor? = nil
-- who it is, for how many seconds, and how many of their Shows have been
local emote: { id: string, played: number, shown: number }? = nil
local follow: Vector3? = nil -- where the camera takes the head to be
local clicked = -math.huge -- os.clock() when the camera last started over
local pulledFrom = 1 -- how far out it was then, 0 to 1

local function takenBy(agent: string): Instance?
	for _, other in Bots.squad(MatchController:squad()) do
		if other ~= player and other:GetAttribute("Locked") and other:GetAttribute("Agent") == agent then
			return other
		end
	end
	return nil
end

local function scene(): Instance?
	return workspace:FindFirstChild(SCENE)
end

-- The scene's Character, a little the colour of `color` (nil: as it was made).
local function tintBody(color: Color3?)
	local folder = scene()
	local body = folder and folder:FindFirstChild("Character")
	if not body then
		return
	end
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			local original = bodyColors[part]
			if not original then
				original = part.Color
				bodyColors[part] = original
			end
			local want = if color then original:Lerp(color, TINT) else original
			if part.Color ~= want then
				part.Color = want
			end
		end
	end
end

local function view(): CFrame
	local folder = scene()
	local mark = folder and folder:FindFirstChild("Camera")
	return if mark and mark:IsA("BasePart") then mark.CFrame else FALLBACK_VIEW
end

local function findParts(body: Actor)
	table.clear(body.parts)
	for _, item in body.model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(body.parts, item)
		end
	end
end

-- How see-through the Character is: 1 is not there.
local function setGone(body: Actor, gone: number)
	for _, part in body.parts do
		if part.LocalTransparencyModifier ~= gone then
			part.LocalTransparencyModifier = gone
		end
	end
end

-- Ends what it is doing, and its ability's looks.
local function endEmote()
	local was = emote
	emote = nil
	if was and was.shown > 0 and actor then
		pcall(EMOTES[was.id].Clear, actor.model)
	end
end

-- Puts the Character back as it was.
local function dropActor()
	endEmote()
	local was = actor
	actor, follow = nil, nil
	if was then
		AgentStand.set(was.joints, nil)
		if AgentLooks.dress(was.model, nil) then
			findParts(was)
		end
		setGone(was, 0)
		if was.root.Parent then
			was.root.CFrame = was.home
			was.root.Anchored = was.anchored
		end
	end
end

-- The Character, held where it is. Nil until it has streamed in.
local function getActor(): Actor?
	local folder = scene()
	local body = folder and folder:FindFirstChild("Character")
	local root = body and body:FindFirstChild("HumanoidRootPart")
	local head = body and body:FindFirstChild("Head")
	local foot = body and body:FindFirstChild("LeftFoot")
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	if actor and actor.root == root and actor.head == head then
		return actor
	end
	if
		not (body and body:IsA("Model") and root and root:IsA("BasePart") and head and head:IsA("BasePart"))
		or not (foot and foot:IsA("BasePart") and humanoid)
	then
		return nil
	end
	local wanted = emote and emote.id
	dropActor()
	if wanted then -- asked for before it was here
		emote = { id = wanted, played = 0, shown = 0 }
	end
	local made: Actor = {
		model = body,
		root = root,
		head = head,
		parts = {},
		home = root.CFrame,
		headHeight = head.Position.Y,
		floor = foot.Position.Y - foot.Size.Y / 2,
		anchored = root.Anchored,
		joints = AgentStand.joints(body),
	}
	findParts(made)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- no "Character" over its head
	root.Anchored = true
	actor = made
	return made
end

-- How far out the camera is, 0 to 1: see OUT and IN.
local function pull(): number
	local since = os.clock() - clicked
	if since == math.huge then
		return 1
	elseif since < OUT then
		return pulledFrom + (1 - pulledFrom) * TweenService:GetValue(since / OUT, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
	local t = math.min((since - OUT) / IN, 1)
	return 1 - TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

-- Has the Character be agent `id`, with their ability from the start.
local function playEmote(id: string)
	if not EMOTES[id] or (not ABILITIES and emote and emote.id == id) then
		return -- (they are already standing there, with nothing to do again)
	end
	endEmote()
	emote = { id = id, played = 0, shown = 0 }
	pulledFrom = pull()
	clicked = os.clock()
end

-- Every frame: it fades in, sways, and shows as much of its ability as it is time for. Nobody is there before a click.
local function stepEmote(body: Actor, dt: number)
	local now = emote
	if not now then
		setGone(body, 1)
		return
	end
	if AgentLooks.dress(body.model, now.id) then
		findParts(body)
	end
	AgentStand.set(body.joints, os.clock()) -- the clock's, so the next agent stands just as the last one did
	setGone(body, 1 - math.clamp(now.played / APPEAR, 0, 1))
	now.played += dt
	if not ABILITIES then
		return
	end
	local info = EMOTES[now.id]
	while info.Shows[now.shown + 1] and now.played >= info.Shows[now.shown + 1].At do
		now.shown += 1
		local floor = body.home + Vector3.new(0, body.floor - body.home.Position.Y, 0)
		local ok, problem = pcall(info.Shows[now.shown].Do, body.model, body.home, floor)
		if not ok then
			warn(`Agent select: {now.id}'s ability didn't show: {problem}`)
		end
	end
end

-- Where the camera is: at the scene's Camera, moved sideways and up and down to keep the Character's head where it is
-- in the picture, in the middle, then round it and back from it as pull and the sway say.
local function followed(dt: number): CFrame
	local mark = view()
	local body = getActor()
	if not body then
		return mark
	end
	stepEmote(body, dt)
	local head = body.head.Position
	local from = follow or head
	local at = from:Lerp(head, 1 - math.exp(-FOLLOW * dt))
	follow = at
	local across = (at - mark.Position):Dot(mark.RightVector)
	local base = mark + mark.RightVector * across + Vector3.new(0, at.Y - body.headHeight, 0)
	local out = pull()
	local turn = math.rad(ORBIT * out + SWAY * math.sin(os.clock() * 0.4))
	return CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(-at) * base * CFrame.new(0, 0, PULL * out)
end

local function text(parent: Instance, value: string, size: number, spec: { [any]: any }?): TextLabel
	local made = spec or {}
	made.Text = value
	made.Parent = parent
	return Parts.shopText(size, made)
end

-- A box (black, unless `spec` says), see-through by `sheer`, with no corners.
local function box(parent: Instance, sheer: number, spec: { [any]: any }): Frame
	spec.BackgroundColor3 = spec.BackgroundColor3 or Parts.Black
	spec.BackgroundTransparency = sheer
	spec.Parent = parent
	return New "Frame" (spec)
end

-- A black text button like box.
local function boxButton(parent: Instance, value: string, size: number, spec: { [any]: any }): TextButton
	spec.Text = value
	spec.FontFace = Parts.Roboto
	spec.TextSize = size
	spec.TextColor3 = Parts.White
	spec.AutoButtonColor = false
	spec.BackgroundColor3 = Parts.Black
	spec.BackgroundTransparency = spec.BackgroundTransparency or SHEER
	spec.Parent = parent
	return New "TextButton" (spec)
end

local function outline(parent: Instance, thickness: number, transparency: number): UIStroke
	return New "UIStroke" {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Parts.White,
		LineJoinMode = Enum.LineJoinMode.Miter,
		Thickness = thickness,
		Transparency = transparency,
		Parent = parent,
	}
end

local function showKit(id: string)
	if id == shownKit then
		return
	end
	shownKit = id
	local agent = Agents.All[id]
	nameLabel.Text = string.upper(agent.Name)
	roleLabel.Text = string.upper(agent.Role)
	colorBar.BackgroundColor3 = agent.Color
	for _, child in kitList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	-- With `model` (a gun), a picture of it on the left; with `item` (a gadget or ability), its icon.
	local function row(order: number, left: string, middle: string, right: string, rightColor: Color3, model: Instance?, item: string?)
		local frame = box(kitList, 0.6, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, if model then 52 else 44) })
		local x = 10
		if model then
			UI.viewport(frame, model, 88 / 44, { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(88, 44) })
			x = 102
		elseif item then
			local icon = ItemIcon.new(UDim2.fromScale(0.5, 0.5), 1, 0, 0.8)
			icon.set(item, middle)
			New "Frame" {
				Name = "IconArea",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(6, 4),
				Size = UDim2.fromOffset(36, 36),
				Parent = frame,
				icon,
			}
			x = 50
		end
		local top = if model then 7 else 5
		text(frame, left, if small then 12 else 10, { Position = UDim2.fromOffset(x, top), TextColor3 = Parts.Muted, Size = UDim2.new(1, -x, 0, 13) })
		text(frame, middle, if model then 14 else 15, {
			Position = UDim2.fromOffset(x, top + 15),
			Size = UDim2.new(1, -x - 72, 0, 20),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		CreditText.put(text(frame, "", 14, {
			Position = UDim2.new(1, -72, 0, top + 15),
			Size = UDim2.new(0, 62, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = rightColor,
		}), right)
	end
	for index, entry in agent.Guns do
		local price = if entry.Price then "$" .. UI.credits(entry.Price) else "FREE"
		row(index, string.upper(entry.Kind), entry.Gun, price, if entry.Price then Parts.White else UI.Good, Shop.modelOf(entry.Gun))
	end
	for order, thing in { agent.Gadget, agent.Ability, agent.Expensive } do
		local kind = ({ "GADGET", "ABILITY", "SIGNATURE" })[order]
		if Keybinds.device() ~= "Touch" then
			kind ..= "  ·  " .. Keybinds.label(({ "Slot4", "AbilityQ", "AbilityE" })[order])
		end
		row(10 + order, kind, thing.Name, if thing.Taken then "" else "$" .. UI.credits(thing.Price), Parts.White, nil, thing.Item)
	end
	local passive = agent.Passive
	if passive then
		local frame = box(kitList, 0.6, { LayoutOrder = 20, Size = UDim2.new(1, 0, 0, 52) })
		text(frame, `PASSIVE  ·  {string.upper(passive.Name)}`, if small then 12 else 10, { Position = UDim2.fromOffset(10, 5), TextColor3 = Parts.Muted, Size = UDim2.new(1, -20, 0, 13) })
		text(frame, passive.Text, 13, { Position = UDim2.fromOffset(10, 19), Size = UDim2.new(1, -20, 0, 29), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	end
end

local function tick()
	Audio.play(FINAL_TICK)
end

-- Every frame: how long is left, with a warning as it runs out.
local function countDown()
	local state = MatchController.current
	if not state or not state.selectEnds then
		return
	end
	local left = state.selectEnds - workspace:GetServerTimeNow()
	timer.Text = UI.clock(left)
	local second = math.ceil(left)
	if second == lastSecond then
		return
	end
	lastSecond = second
	local final = second <= FINAL_SECONDS
	timer.TextColor3 = if final then UI.Theirs else Parts.White
	if final and second >= 1 then
		tick()
		timerScale.Scale = 1.35
		TweenService:Create(timerScale, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local function refresh()
	if not MatchController.current then
		return
	end
	local locked = player:GetAttribute("Locked") == true
	local mine = player:GetAttribute("Agent")
	if locked and mine then
		looking = mine
	end
	for id, tile in tiles do
		local by = takenBy(id)
		tile.taken.Visible = by ~= nil
		tile.button.BackgroundTransparency = if by then 0.75 else SHEER
		tile.stroke.Transparency = if id == looking then 0 else 0.8
		tile.stroke.Thickness = if id == looking then 3 else 1
	end
	if looking then
		showKit(looking)
		if not emote or emote.id ~= looking then -- given to us, not clicked
			playEmote(looking)
		end
	end
	tintBody(if looking then Agents.All[looking].Color else nil)
	local blocked = looking == nil or takenBy(looking) ~= nil
	lockButton.Text = if locked then "LOCKED IN" elseif blocked then "PICK AN AGENT" else "LOCK IN"
	local ready = not locked and not blocked
	lockButton.BackgroundColor3 = if ready then Parts.White else Parts.Black
	lockButton.BackgroundTransparency = if ready then 0 else SHEER
	lockButton.TextColor3 = if ready then Parts.Black elseif locked then Parts.White else Parts.Muted
	lockStroke.Transparency = if locked then 0 else 0.8

	for _, child in teamRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, other in Bots.squad(MatchController:squad()) do
		local agentId = other:GetAttribute("Agent")
		local agent = agentId and Agents.All[agentId]
		local isLocked = other:GetAttribute("Locked") == true
		local card = box(teamRow, SHEER, { LayoutOrder = index, Size = UDim2.fromOffset(cardWidth, 50) })
		if other == player then
			outline(card, 1, 0.6)
		end
		-- their agent's picture (faint while they are only looking at it), or a ? before they have one
		local face = box(card, 0.6, { Name = "Agent", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(38, 38) })
		if agent and agent.Icon then
			New "ImageLabel" {
				Image = agent.Icon,
				ImageTransparency = if isLocked then 0 else 0.55,
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromScale(1, 1),
				Parent = face,
			}
		else
			text(face, if agent then agent.Short else "?", 16, {
				Size = UDim2.fromScale(1, 1),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Parts.Muted,
			})
		end
		text(card, Bots.nameOf(other), if small then 15 else 13, { Position = UDim2.fromOffset(52, 8), Size = UDim2.new(1, -58, 0, 17), TextTruncate = Enum.TextTruncate.AtEnd })
		text(card, if isLocked then "LOCKED IN" else "PICKING...", if small then 13 else 11, {
			Position = UDim2.fromOffset(52, 27),
			Size = UDim2.new(1, -58, 0, 15),
			TextColor3 = if isLocked then Parts.White else Parts.Muted,
		})
	end
end

local function setShowing(show: boolean)
	if show == showing then
		return
	end
	showing = show
	gui.Enabled = show
	shade.Enabled = show
	MouseController:setFree(show) -- to click
	Hud.cover(show)
	if show then
		looking = nil
		shownKit = nil
		clicked, pulledFrom = -math.huge, 1
		lastSecond = 0
		task.spawn(function() -- the scene may be far from where we are, so ask for it
			pcall(player.RequestStreamAroundAsync, player, view().Position, 5)
		end)
		RunService:BindToRenderStep("AgentSelectCamera", Enum.RenderPriority.Last.Value + 5, function(dt)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = followed(dt)
			countDown()
		end)
		task.spawn(function()
			while showing do
				refresh()
				task.wait(0.2)
			end
		end)
	else
		RunService:UnbindFromRenderStep("AgentSelectCamera")
		camera.CameraType = Enum.CameraType.Custom
		dropActor()
		tintBody(nil)
	end
end

-- Where `part` goes, by its top left corner, wherever its anchor is (Button.animate moves a button's to the middle).
local function put(part: GuiObject, x: number, y: number, width: number, height: number)
	part.Size = UDim2.fromOffset(width, height)
	part.Position = UDim2.fromOffset(x + width * part.AnchorPoint.X, y + height * part.AnchorPoint.Y)
end

-- Lays it out for the screen. On a phone the agents are three to a row, the timer is up beside Roblox's own buttons, the kit
-- goes from the top to the team, and there are no headings.
local function arrange()
	local was = small
	small = Parts.compact()
	local screen = workspace.CurrentCamera.ViewportSize
	local size = if small then 1 else Parts.pixels(NEED)
	contentScale.Scale = size
	content.Size = UDim2.fromScale(1 / size, 1 / size)

	local columns, tile, gap = 3, TILE, GAP
	local rows = math.ceil(#Agents.Order / columns)
	local left, top, under, lockHeight = 40, 110, 34 + GAP, 52
	local teamHeight, teamUp, teamScale = 50, 30, 1
	if small then
		left, top, under, gap, lockHeight = 12, 62, 0, 6, 44
		teamHeight, teamUp, teamScale = 40, 8, 0.8
		local room = screen.Y - top - teamUp - teamHeight - lockHeight - gap * 2
		tile = math.floor(math.min(88, (room - (rows - 1) * gap) / rows))
	end
	local width, height = columns * tile + (columns - 1) * gap, under + rows * tile + (rows - 1) * gap
	put(roster, left, top, width, height)
	local header = roster:FindFirstChild("Header") :: GuiObject
	header.Visible = not small
	for index, id in Agents.Order do
		put(tiles[id].button, (index - 1) % columns * (tile + gap), under + (index - 1) // columns * (tile + gap), tile, tile)
	end
	put(lockButton, left, top + height + (if small then gap else 10), width, lockHeight)

	kitScale.Scale = if small then math.min(0.85, (screen.Y - 8 - teamHeight - teamUp * 2) / 416) else 1
	kit.Position = if small then UDim2.new(1, -12, 0, 8) else UDim2.new(1, -40, 0, 110)
	kit.Size = UDim2.fromOffset(360, if small then 416 else 486)
	kitHeading.Visible = not small
	nameLabel.TextSize = if small then 24 else 30
	nameLabel.Position = UDim2.fromOffset(16, if small then 4 else 12)
	nameLabel.Size = UDim2.new(if small then 0.6 else 1, -32, 0, if small then 32 else 36)
	roleLabel.TextSize = if small then 14 else 12
	roleLabel.TextXAlignment = if small then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	roleLabel.Position = UDim2.fromOffset(16, if small then 14 else 50)
	colorBar.Position = UDim2.fromOffset(16, if small then 37 else 72)
	kitList.Position = UDim2.fromOffset(16, if small then 45 else 104)
	kitList.Size = UDim2.new(1, -32, 1, if small then -49 else -116)

	-- in the middle, or on a phone of what is left between the buttons at the top left and the kit
	local middle = UDim.new(0.5, 0)
	heading.Visible = true
	if small then
		local from, to = Parts.topLeft(), screen.X - 12 - 360 * kitScale.Scale
		middle = UDim.new(0, (from + to) / 2)
		heading.Visible = to - from > 130 -- (the kit says to pick one too)
	end
	timer.TextSize = if small then 32 else 40
	timer.Position = UDim2.new(middle, UDim.new(0, if small then 0 else 26))
	heading.TextSize = if small then 12 else 14
	heading.Position = UDim2.new(middle, UDim.new(0, if small then 40 else 74))

	local teamSize = teamRow:FindFirstChildOfClass("UIScale") :: UIScale
	teamSize.Scale = teamScale
	teamRow.Position = UDim2.new(0.5, 0, 1, -teamUp)
	teamRow.Size = UDim2.new(1 / teamScale, -80, 0, 50)
	cardWidth = if small then math.min(176, ((screen.X - left * 2) / teamScale - 4 * 8) / 5) else 176
	if small ~= was and shownKit then -- its words are another size
		local id = shownKit
		shownKit = nil
		showKit(id)
	end
end

local function build()
	gui = UI.gui("AgentSelect", 29, player:WaitForChild("PlayerGui"))
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- clear of a phone's notch
	gui.Enabled = false
	-- the dark is a screen of its own, so that it reaches the edges
	shade = UI.gui("AgentSelectShade", 28, player:WaitForChild("PlayerGui"))
	shade.ScreenInsets = Enum.ScreenInsets.None
	shade.Enabled = false
	-- dark at the sides, where the boxes are, and clear in the middle, where the Character stands
	New "Frame" {
		Name = "Page",
		BackgroundColor3 = Parts.Black,
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = shade,
		New "UIGradient" { Transparency = Parts.fade(0, 0.35, 0.3, 0.85, 0.5, 1, 0.7, 0.85, 1, 0.35) },
	}
	-- over the Character: clicking it shows the ability again (ABILITIES)
	local again = New "TextButton" {
		Name = "Character",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0.3, 0.7),
		ZIndex = 0, -- under everything else that can be clicked
		Parent = gui,
	}
	again.Activated:Connect(function()
		if looking then
			playEmote(looking)
		end
	end)
	contentScale = New "UIScale" {}
	content = New "Frame" {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
		contentScale,
	}

	-- the top: what this is, and how long is left
	timer = text(content, "", 40, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(220, 46),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.7,
	})
	timerScale = New "UIScale" { Parent = timer }
	heading = text(content, "CHOOSE YOUR AGENT", 14, {
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(300, 16),
		TextTransparency = 0.15,
		TextStrokeTransparency = 0.6,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	-- (where everything is, and how big, is up to arrange)
	-- the agents, under a header like the shop's
	roster = New "Frame" {
		Name = "Agents",
		BackgroundTransparency = 1,
		Parent = content,
	}
	local header = box(roster, PANEL, { Name = "Header", Size = UDim2.new(1, 0, 0, 34) })
	text(header, "AGENTS", 16, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0) })
	box(header, 0, { Name = "Underline", BackgroundColor3 = Parts.White, Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(0.3, 0, 0, 2) })
	for _, id in Agents.Order do
		local agent = Agents.All[id]
		local button = boxButton(roster, "", 1, {
			Name = id,
		})
		local stroke = outline(button, 1, 0.8)
		if agent.Icon then -- just their picture: the name is on the kit
			New "ImageLabel" {
				Name = "AgentIcon",
				Image = agent.Icon,
				ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -16, 1, -16),
				Parent = button,
			}
		else
			text(button, agent.Short, 30, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
		end
		local taken = text(button, "TAKEN", 14, { -- over all of it
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0.25,
			BackgroundColor3 = Parts.Black,
			TextColor3 = Parts.Muted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 2,
		})
		Button.animate(button)
		button.Activated:Connect(function()
			if player:GetAttribute("Locked") or takenBy(id) then
				return
			end
			looking = id
			playEmote(id)
			MatchController:send("hover", id)
			refresh()
		end)
		tiles[id] = { button = button, taken = taken, stroke = stroke }
	end

	-- the one we are looking at, and its kit
	kit = box(content, PANEL, {
		Name = "Kit",
		AnchorPoint = Vector2.new(1, 0),
	})
	kitScale = New "UIScale" { Parent = kit }
	outline(kit, 1, 0.85)
	nameLabel = text(kit, "PICK AN AGENT", 30, { Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 36), TextTruncate = Enum.TextTruncate.AtEnd })
	roleLabel = text(kit, "", 12, { Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 15), TextColor3 = Parts.Muted })
	colorBar = box(kit, 0, { Name = "Color", BackgroundColor3 = Parts.Muted, Position = UDim2.fromOffset(16, 72), Size = UDim2.fromOffset(90, 3) })
	kitHeading = text(kit, "KIT", 11, { Position = UDim2.fromOffset(16, 86), Size = UDim2.new(1, -32, 0, 14), TextColor3 = Parts.Muted })
	kitList = New "Frame" {
		Name = "List",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 104),
		Size = UDim2.new(1, -32, 1, -116),
		Parent = kit,
		New "UIListLayout" { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
	}

	-- under the agents, to keep the Character clear
	lockButton = boxButton(content, "PICK AN AGENT", 18, {
		Name = "LockIn",
	})
	lockStroke = outline(lockButton, 2, 0.8)
	Button.animate(lockButton)
	lockButton.Activated:Connect(function()
		if looking and not player:GetAttribute("Locked") and not takenBy(looking) then
			MatchController:send("lock")
		end
	end)

	teamRow = New "Frame" {
		Name = "Team",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = content,
		New "UIScale" {},
		New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
	Parts.onScreen(gui, arrange)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
end

function AgentSelect.start(_self)
	if not MatchController.networker then
		return -- no matches
	end
	build()
	MatchController:onChanged(function(state)
		setShowing(state.phase == "select" and state.me ~= nil)
	end)
end

return AgentSelect
