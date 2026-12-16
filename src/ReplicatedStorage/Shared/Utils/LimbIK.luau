-- Two-bone IK for R15 arms and legs: with the hand or foot already placed, finds the elbow or knee
-- and places both segments. Names are an arm's; for a leg read hip, knee, ankle and foot.
local LimbIK = {}

local FRONT = Vector3.new(0, 0, -1)

-- A limb's joints, each in its own part's space, and the length of its two segments.
export type Limb = {
	shoulderA: Vector3, -- on the upper arm
	elbowA: Vector3,
	elbowB: Vector3, -- on the lower arm
	wristB: Vector3,
	wristC: Vector3, -- on the hand
	upperLength: number,
	lowerLength: number,
}

local function perpendicular(v: Vector3): Vector3
	local p = v:Cross(Vector3.xAxis)
	if p.Magnitude < 1e-3 then
		p = v:Cross(Vector3.yAxis)
	end
	return p.Unit
end

-- A rotation with its Y axis along `axis` and its Z axis leaning toward `ref`
-- (or toward `fallback` when `ref` runs along `axis`).
local function basis(axis: Vector3, ref: Vector3, fallback: Vector3): CFrame
	local z = ref - axis * ref:Dot(axis)
	if z.Magnitude < 1e-3 then
		z = fallback - axis * fallback:Dot(axis)
	end
	z = if z.Magnitude < 1e-3 then perpendicular(axis) else z.Unit
	return CFrame.fromMatrix(Vector3.zero, axis:Cross(z), axis, z)
end

-- Where a part goes so its local point `a` sits on `wa` and its local point `b` lies toward `wb`,
-- rolled so that its front faces `refWorld`.
local function placeSegment(a: Vector3, b: Vector3, wa: Vector3, wb: Vector3, refWorld: Vector3, fallback: Vector3): CFrame
	local rest = basis((b - a).Unit, FRONT, FRONT)
	local pose = basis((wb - wa).Unit, refWorld, fallback)
	return CFrame.new(wa) * pose * rest:Inverse() * CFrame.new(-a)
end

-- Returns where the upper and lower arm go. The elbow bends toward `pole`. A hand out of reach
-- pulls the shoulder along rather than slipping off what it holds. `isLeg`: a knee has the front of
-- the thigh on the outside of the bend, where an elbow has the front of the upper arm inside it.
function LimbIK.solve(arm: Limb, hand: CFrame, shoulder: Vector3, pole: Vector3, isLeg: boolean?): (CFrame, CFrame)
	local wrist = hand * arm.wristC
	local upperLength, lowerLength = arm.upperLength, arm.lowerLength

	local toWrist = wrist - shoulder
	local distance = toWrist.Magnitude
	local reach = (upperLength + lowerLength) * 0.999
	local closest = math.abs(upperLength - lowerLength) + 0.05
	if distance > reach then
		shoulder = wrist - toWrist.Unit * reach
		distance = reach
	elseif distance < closest then
		local away = if distance > 1e-3 then toWrist.Unit else FRONT
		shoulder = wrist - away * closest
		distance = closest
	end

	local direction = (wrist - shoulder) / distance
	local cosAngle = math.clamp((upperLength ^ 2 + distance ^ 2 - lowerLength ^ 2) / (2 * upperLength * distance), -1, 1)
	local sinAngle = math.sqrt(1 - cosAngle ^ 2)
	local bend = pole - direction * pole:Dot(direction)
	bend = if bend.Magnitude < 1e-3 then perpendicular(direction) else bend.Unit
	local elbow = shoulder + direction * (cosAngle * upperLength) + bend * (sinAngle * upperLength)

	local front = if isLeg then bend else -bend
	return placeSegment(arm.shoulderA, arm.elbowA, shoulder, elbow, front, front),
		placeSegment(arm.elbowB, arm.wristB, elbow, wrist, hand:VectorToWorldSpace(FRONT), bend)
end

return LimbIK
