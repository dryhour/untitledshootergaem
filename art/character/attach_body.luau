-- Tried in Studio on 2026-12-23 (Edit mode, copies of StarterCharacter): works, not used by the game yet.
-- Models: textures/asset_ids.json (game_model, pieces_model). Skin on Head and Hands, uniform on Shirt, Trousers, Belt
-- and Boots (SurfaceAppearance); the eyes use a plain TextureID. The pieces model is welded limb by limb instead.
-- Holding a gun (degrees about X, minus = curl): right fingers -45 -60 -40 (index half), left -35 -57 -42,
-- right thumb_02/03 -15, left -5; empty hands -12 -15 -10. Right hand bone moved (0.145, -0.015, -0.084) in the hand
-- part's space for rifles; pistols need less lift (about (0.14, -0.04, -0.04), not tried).
-- Eyes: turn about the bone's Z to look sideways.
-- How the fitted body goes on the game's own R15 body (trial version of the step 3 script).
local SCALE = 3.483333
local LIMB = {pelvis="LowerTorso",spine_01="LowerTorso",spine_02="UpperTorso",spine_03="UpperTorso",neck_01="Head",head="Head",eye_l="Head",eye_r="Head",clavicle_l="UpperTorso",upperarm_l="LeftUpperArm",lowerarm_l="LeftLowerArm",hand_l="LeftHand",thumb_01_l="LeftHand",thumb_02_l="LeftHand",thumb_03_l="LeftHand",index_01_l="LeftHand",index_02_l="LeftHand",index_03_l="LeftHand",middle_01_l="LeftHand",middle_02_l="LeftHand",middle_03_l="LeftHand",ring_01_l="LeftHand",ring_02_l="LeftHand",ring_03_l="LeftHand",pinky_01_l="LeftHand",pinky_02_l="LeftHand",pinky_03_l="LeftHand",lowerarm_twist_01_l="LeftLowerArm",clavicle_r="UpperTorso",upperarm_r="RightUpperArm",lowerarm_r="RightLowerArm",hand_r="RightHand",thumb_01_r="RightHand",thumb_02_r="RightHand",thumb_03_r="RightHand",index_01_r="RightHand",index_02_r="RightHand",index_03_r="RightHand",middle_01_r="RightHand",middle_02_r="RightHand",middle_03_r="RightHand",ring_01_r="RightHand",ring_02_r="RightHand",ring_03_r="RightHand",pinky_01_r="RightHand",pinky_02_r="RightHand",pinky_03_r="RightHand",lowerarm_twist_01_r="RightLowerArm",thigh_l="LeftUpperLeg",calf_l="LeftLowerLeg",foot_l="LeftFoot",ball_l="LeftFoot",thigh_r="RightUpperLeg",calf_r="RightLowerLeg",foot_r="RightFoot",ball_r="RightFoot"}
local PLACE = {
	LowerTorso = CFrame.new(0.0,0.0,0.05,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0),
	UpperTorso = CFrame.new(0.0,0.0,0.05,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0),
	Head = CFrame.new(0.0,0.0,0.05,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0),
	LeftUpperArm = CFrame.new(2.09551,0.83628,0.38082,0.89516,-0.43565,-0.09437,0.4387,0.89854,0.01329,0.079,-0.0533,0.99545),
	LeftLowerArm = CFrame.new(2.83048,1.81064,0.58403,0.75363,-0.655,-0.05486,0.65506,0.74156,0.14487,-0.0542,-0.14512,0.98793),
	LeftHand = CFrame.new(2.77293,1.64794,0.57309,0.78508,-0.61919,-0.01583,0.60692,0.76392,0.21924,-0.12366,-0.18173,0.97554),
	LeftUpperLeg = CFrame.new(0.19469,0.0242,0.17326,0.99908,-0.04296,0.0,0.04288,0.99716,0.06187,-0.00266,-0.06181,0.99808),
	LeftLowerLeg = CFrame.new(0.12594,0.00381,0.04305,0.99996,-0.0086,0.0,0.0086,0.99996,-0.00355,3e-05,0.00355,0.99999),
	LeftFoot = CFrame.new(0.12243,0.00178,0.04449,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0),
	RightUpperArm = CFrame.new(-2.09551,0.83628,0.38082,0.89516,0.43565,0.09437,-0.4387,0.89854,0.01329,-0.079,-0.0533,0.99545),
	RightLowerArm = CFrame.new(-2.83047,1.81064,0.58403,0.75363,0.655,0.05486,-0.65506,0.74156,0.14487,0.0542,-0.14512,0.98793),
	RightHand = CFrame.new(-2.77293,1.64794,0.57309,0.78508,0.61919,0.01583,-0.60692,0.76392,0.21924,0.12366,-0.18173,0.97554),
	RightUpperLeg = CFrame.new(-0.19469,0.0242,0.17326,0.99908,0.04296,-0.0,-0.04288,0.99716,0.06187,0.00266,-0.06181,0.99808),
	RightLowerLeg = CFrame.new(-0.12594,0.00381,0.04305,0.99996,0.0086,0.0,-0.0086,0.99996,-0.00355,-3e-05,0.00355,0.99999),
	RightFoot = CFrame.new(-0.12243,0.00178,0.04449,1.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,1.0),
}

-- `floor`: the point between the body's feet, facing its way. The body must be standing at rest.
local function attach(body: Model, fitted: Model, floor: CFrame, curls: { [string]: { number } }?)
	fitted:ScaleTo(SCALE)
	local origin = (fitted:FindFirstChild("RootPart") :: BasePart).CFrame
	local rest, bones = {}, {}
	for _, bone in fitted:GetDescendants() do
		if bone:IsA("Bone") and LIMB[bone.Name] then
			bones[bone.Name] = bone
			rest[bone.Name] = origin:ToObjectSpace(bone.WorldCFrame)
		end
	end
	for name, bone in bones do
		local limb = LIMB[name]
		local parent = bone.Parent
		if parent:IsA("Bone") and LIMB[parent.Name] == limb then
			continue -- goes with the bone it is on
		end
		local part = body:FindFirstChild(limb) :: BasePart
		bone.CFrame = part.CFrame:ToObjectSpace(floor * PLACE[limb] * rest[name])
		bone.Parent = part
	end
	for name, turn in curls or {} do
		if bones[name] then
			bones[name].CFrame *= CFrame.Angles(math.rad(turn[1]), math.rad(turn[2] or 0), math.rad(turn[3] or 0))
		end
	end
	local hold = body:FindFirstChild("LowerTorso") :: BasePart
	for _, mesh in fitted:GetChildren() do
		if mesh:IsA("MeshPart") then
			for _, joint in mesh:GetChildren() do
				if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
					joint:Destroy()
				end
			end
			mesh.CFrame = floor * origin:ToObjectSpace(mesh.CFrame)
			mesh.Anchored, mesh.CanCollide, mesh.CanQuery, mesh.CanTouch, mesh.Massless = false, false, false, false, true
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = hold, mesh, hold.CFrame:ToObjectSpace(mesh.CFrame)
			weld.Parent = mesh
			mesh.Parent = hold
		end
	end
	for limb in PLACE do
		(body:FindFirstChild(limb) :: BasePart).Transparency = 1
	end
	fitted:Destroy()
end
