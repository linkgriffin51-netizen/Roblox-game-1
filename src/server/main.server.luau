-- Runs on the server. Shows up in Studio under ServerScriptService > Server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Hello = require(ReplicatedStorage.Shared.Hello)

print("[Server] Rojo is working!")

Players.PlayerAdded:Connect(function(player)
	print("[Server] " .. Hello.greet(player.Name))
end)
