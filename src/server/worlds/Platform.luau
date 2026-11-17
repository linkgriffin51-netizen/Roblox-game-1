-- The setting: a plain gray platform floating in the sky. 30 studs long and
-- wide (about 30 feet, give or take: one stud is about 0.9 ft), 2 studs thick,
-- with its top at height 0. Nothing else is in the world.
return function(Kit, Worlds, parent: Instance, _terrain: Terrain?)
	local world = Worlds.get("Platform")
	local O = world.Origin
	local folder = Kit.folder(parent, "Platform")

	local SIZE, THICKNESS = 30, 2
	Kit.part(
		folder,
		"Platform",
		Vector3.new(SIZE, THICKNESS, SIZE),
		CFrame.new(O + Vector3.new(0, -THICKNESS / 2, 0)),
		Color3.fromRGB(128, 130, 136),
		Enum.Material.Concrete
	)

	return {
		arrival = CFrame.lookAt(O + Vector3.new(0, 3, 0), O + Vector3.new(0, 3, 10)),
	}
end
