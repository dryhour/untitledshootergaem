"""Turns layout.py into build.luau (the solid small Oilrig, run in Studio's Edit mode), look/fronts.json and look/rows.json (for look/rig.py),
and check.png, the plan by height. It is the big rig's own builder (art/oilrig/build.py) run over this layout, with what is fixed to the big
map's places put elsewhere. python3 build.py"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)) + '/'; B = H + '../oilrig/'; sys.path.insert(0, H)
def subs(s, *pairs):
    for a, b in pairs:
        assert s.count(a) == 1, (s.count(a), a[:80]); s = s.replace(a, b)
    return s
def line(s, start, new):      # the whole line that starts so
    a = s.index('\n' + start) + 1; assert s.count('\n' + start) == 1, start
    return s[:a] + new + s[s.index('\n', a):]
s = open(B + 'build.py').read()
s = subs(s,
    # stairs along y as well: "S" is high at the bottom of the plan
    ('for x0, y0, x1, y1, foot, high, side in L.STAIRS:\n', '''for x0, y0, x1, y1, foot, high, side in L.STAIRS:
    long, up = (y1 - y0) * S, high - foot; run = math.hypot(long, up); a = math.atan2(up, long); assert side == "S"
    add("Ramps", "Stairs", "Q", "grate", X((x0 + x1) / 2), FLOOR + (foot + high) / 2 - 0.4 * math.cos(a), Z((y0 + y1) / 2) + 0.4 * math.sin(a), (x1 - x0) * S, 0.8, run, math.degrees(a)); continue
'''),
    ('outside = y0 >= 490 or x1 <= 226 or x0 >= 798 or (x0 >= 758 and y0 >= 464)', 'outside = x0 >= 780 or x1 <= 332'),
    # a hair thicker or lower than what is bolted to the walls beside them, so that no two faces lie in one plane
    ('for r in L.STUBS: block("Walls", "Building", "wall", r, 0, TOP)', 'for r in L.STUBS: block("Walls", "Building", "wall", r, 0, TOP - .06)'),
    ('for *r, base in L.OPEN: block("Walls", "Bulwark", "wall", r, 0,', 'for *r, base in L.OPEN: block("Walls", "Bulwark", "wall", (r[0] - .1, r[1], r[2] + .1, r[3]) if r[2] - r[0] < r[3] - r[1] else (r[0], r[1] - .1, r[2], r[3] + .1), 0,'),
    ('(x0, y0, x1, y1), FLOOR + base + 11, TOP)', '(x0, y0 - .1, x1, y1 + .1) if way == "NS" else (x0 - .1, y0, x1 + .1, y1), FLOOR + base + 11, TOP - .06)'),
    ('X(215), 19, Z(184) + 0.12', 'X(437), 22, Z(212) + 0.52'), ('X(838), 17, Z(184) + 0.12', 'X(696), 22.6, Z(224) + 0.52'),
    ('Image.open(os.path.join(here, "layout_from_user.png")).convert("RGB")', 'Image.new("RGB", (1165, 640), (255, 255, 255))'), ('L.SCALE', '1'),
    ('.crop((220, 60, 1930, 1230))', '.crop((560, 120, 1664, 1170))'), ('Image.blend(pic, plan, 0.6)', 'plan'),
    ('open(os.path.join(here, "build_template.luau")).read()', 'TEMPLATE'),
    ('json.dump(rows, open(', '''for team, x0, y0, x1, y1, base in L.SPAWN_AREAS: block("SpawnAreas", team, "", (x0, y0, x1, y1), FLOOR + base - 0.5, FLOOR + base + 0.5)
# what stops people at things no higher than their hips (2.72 studs), where a body begins: Shared/CharacterCollider, art/smalltown/ledges.luau
for *r, base in L.LOWBOX: block("Ledges", "Ledge", "", (r[0] + .1, r[1] + .1, r[2] - .1, r[3] - .1), FLOOR + base, FLOOR + base + 3.15)
for *r, base in L.PARAPETS: block("Ledges", "Ledge", "", r, FLOOR + base, FLOOR + base + 3.15)
json.dump(rows, open('''),
)
s = line(s, 'block("RoofBarriers", "Edge", "", (156, 439.5', ''); s = line(s, 'block("RoofBarriers", "Edge", "", (745,', '')
t = subs(open(B + 'build_template.luau').read(),
    ('-- Made by art/oilrig/build.py: builds the map --NAME--. Only touches ReplicatedStorage.Assets.Maps.--NAME--.', '-- Made by art/smallrig/build.py: builds the small --NAME--. Only touches ServerStorage.SmallMaps.--NAME--.'),
    ('local Maps = game:GetService("ReplicatedStorage").Assets.Maps\n', 'local Big = game:GetService("ReplicatedStorage").Assets.Maps["--NAME--"]\nlocal Maps = game:GetService("ServerStorage").SmallMaps\nassert(not Big:GetAttribute("Small"))\n'),
    ('old:GetAttribute("MadeBy") == "art/oilrig"', 'old:GetAttribute("MadeBy") == "art/smallrig"'),
    ('map:SetAttribute("MadeBy", "art/oilrig")\n', 'map:SetAttribute("MadeBy", "art/smallrig")\nmap:SetAttribute("Small", true) -- Shared/SmallMaps\n'),
    ('local roofs = Maps.Chorus.RoofBarriers:Clone()', 'local roofs = Instance.new("Model")\nroofs.Name = "RoofBarriers"\nBig.RoofBarriers.Roofs:Clone().Parent = roofs'),
    ('Maps.Chorus.TeamWalls', 'Big.TeamWalls'), ('Maps.Chorus.Spawns', 'Big.Spawns'), ('Maps.Tutorial.Signs', 'Big.Signs'), ('Maps.Chorus.Callouts', 'Big.Callouts'),
    ('	elseif kind == "P" or kind == "W" then\n', '''	elseif kind == "Q" then -- the same, along z
		part = Instance.new("Part")
		at = CFrame.new(at.Position) * CFrame.Angles(math.rad(-n[7]), 0, 0)
	elseif folder.Name == "Ledges" or folder.Name == "SpawnAreas" then
		local ledge = folder.Name == "Ledges"
		part = Instance.new("Part")
		part.Transparency, part.CastShadow, part.CanTouch, part.CanQuery = 1, false, false, ledge
		part.CanCollide, part.AudioCanCollide = ledge, false
		if ledge then -- paths go by what is there already
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
	elseif kind == "P" or kind == "W" then
'''),
    ('Maps["Nuked Town"].LoadingCamera', 'Big.LoadingCamera'), ('MIDDLE + Vector3.new(-190, 150, 215), MIDDLE + Vector3.new(-10, 0, -5)', 'MIDDLE + Vector3.new(-150, 125, 185), MIDDLE + Vector3.new(0, 0, 0)'),
    ('{ old, Maps:FindFirstChild("Oil Rig") }', '{ old }'),
    ("\tpart.Parent = folder\nend\n", """\tpart.Parent = folder
	if kind == "C" then -- a wedge on its side wears its rust sideways: a thin upright plate over its slanted face
		local w, d = math.abs(size.Y), math.abs(size.Z)
		local a, b = at.YVector, -at.ZVector -- away from the right angle
		local out = (a * d + b * w).Unit
		local plate = Instance.new("Part")
		plate.Name, plate.Anchored, plate.Size = name, true, Vector3.new(math.sqrt(w * w + d * d) - 1, size.X - 0.1, 0.2)
		plate.CFrame = CFrame.lookAt(at.Position - Vector3.yAxis * 0.05 - out * 0.05, at.Position - Vector3.yAxis * 0.05 - out)
		plate.Color, plate.Material, plate.MaterialVariant = part.Color, part.Material, part.MaterialVariant
		plate.TopSurface, plate.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		plate.Parent = folder
	end
end
"""),
)
a, b = t.index('local sea = Instance.new("Folder")'), t.index('for _, before in')
TEMPLATE = t[:a] + 'Big.Sea:Clone().Parent = map -- the same sea, which is far bigger than either\nif old and old:FindFirstChild("Look") then -- the look stays until look/install.luau puts in a new one\n	old.Look.Parent = map\nend\n' + t[b:]
exec(compile(s, B + 'build.py', 'exec'))
