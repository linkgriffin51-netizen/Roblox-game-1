-- Crouching for classic (R6) characters: lowers the body and bends the legs
-- by moving the joints. Used by both the server and the player's own script.
local Crouch = {}

local originals: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function findMotor(character: Model, partName: string): Motor6D?
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Part1 and descendant.Part1.Name == partName then
			return descendant
		end
	end
	return nil
end

-- Remember the standing pose. Call once when the character spawns.
function Crouch.remember(character: Model)
	for _, name in { "Torso", "Left Leg", "Right Leg" } do
		local motor = findMotor(character, name)
		if motor and not originals[motor] then
			originals[motor] = motor.C0
		end
	end
end

function Crouch.isSupported(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6 and findMotor(character, "Torso") ~= nil
end

function Crouch.apply(character: Model, crouched: boolean, drop: number)
	if not Crouch.isSupported(character) then
		return
	end
	Crouch.remember(character)
	local root = findMotor(character, "Torso")
	local leftHip = findMotor(character, "Left Leg")
	local rightHip = findMotor(character, "Right Leg")
	if not root or not leftHip or not rightHip then
		return
	end
	if not crouched then
		root.C0 = originals[root]
		leftHip.C0 = originals[leftHip]
		rightHip.C0 = originals[rightHip]
		return
	end

	-- Lower the torso.
	root.C0 = CFrame.new(0, -drop, 0) * originals[root]

	-- Pull the legs up into a kneel: left knee forward, right leg back.
	local function bend(motor: Motor6D, angle: number)
		local original = originals[motor]
		local hip = original.Position
		motor.C0 = CFrame.new(0, drop * 0.5, 0)
			* CFrame.new(hip)
			* CFrame.Angles(math.rad(angle), 0, 0)
			* CFrame.new(-hip)
			* original
	end
	bend(leftHip, 50)
	bend(rightHip, -50)
end

return Crouch
