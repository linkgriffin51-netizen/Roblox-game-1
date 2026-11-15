-- Small helpers for supporting both mouse/keyboard and controllers (PS5, Xbox).
local UserInputService = game:GetService("UserInputService")

local Input = {}

local GAMEPADS = {
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

-- True when the last thing the player touched was a controller.
function Input.usingGamepad(): boolean
	return GAMEPADS[UserInputService:GetLastInputType()] == true
end

-- Where the player is aiming in the world. With a mouse that's under the
-- cursor; with a controller it's the middle of the screen (the crosshair).
function Input.getAimPoint(mouse: Mouse, ignore: { Instance }): Vector3
	if not Input.usingGamepad() then
		return mouse.Hit.Position
	end
	local camera = workspace.CurrentCamera
	local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	return if result then result.Position else ray.Origin + ray.Direction * 1000
end

return Input
