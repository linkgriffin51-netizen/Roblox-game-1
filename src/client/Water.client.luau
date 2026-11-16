-- Starts the water engine on this device: moving lake surfaces, the fountain
-- and the pouring spout. See src/shared/Water/init.luau for how it works.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Water = require(ReplicatedStorage.Shared.Water)

Water.Settings.Quality = Config.Water.Quality
Water.start()
