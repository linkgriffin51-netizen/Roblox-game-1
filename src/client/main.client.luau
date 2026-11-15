-- Runs on each player's device. Shows up under StarterPlayerScripts > Client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Hello = require(ReplicatedStorage.Shared.Hello)

print("[Client] " .. Hello.greet(Players.LocalPlayer.Name))
