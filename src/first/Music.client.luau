-- The soundtrack: starts as soon as you load in after the start menu, then plays
-- on a loop for good (and starts itself again if it ever stops). It lives in
-- SoundService, so it keeps going when you respawn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

-- The settings are in ReplicatedStorage, which arrives a moment after this script starts.
local shared = ReplicatedStorage:WaitForChild("Shared", 30)
local configModule = shared and shared:WaitForChild("Config", 30)
if not configModule then
	return
end
local Config = require(configModule)

local id = Config.Sounds.MusicId
if not id then
	return
end

-- Wait for the start menu to close. The menu marks the player "InMenu" while it's up
-- and clears it when the game begins. (If the menu never appears, don't wait forever.)
local player = Players.LocalPlayer
local waited = 0
while player:GetAttribute("InMenu") == nil and waited < 10 do
	task.wait(0.2)
	waited += 0.2
end
while player:GetAttribute("InMenu") == true do
	task.wait(0.2)
end

local sound = Instance.new("Sound")
sound.Name = "Soundtrack"
sound.SoundId = "rbxassetid://" .. tostring(id)
sound.Looped = true
sound.Volume = Config.Sounds.MusicVolume
sound.Parent = SoundService
sound:Play()
print("[Music] Started audio " .. tostring(id) .. " (volume " .. tostring(sound.Volume) .. ")")

-- Report what Roblox did with it. This shows in the Output window during a playtest.
task.spawn(function()
	local ok, problem = pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({ sound }, function(contentId, status)
			print("[Music] Load result for " .. tostring(contentId) .. ": " .. tostring(status))
		end)
	end)
	if not ok then
		warn("[Music] Couldn't check the audio: " .. tostring(problem))
	end
	print("[Music] loaded=" .. tostring(sound.IsLoaded) .. ", length=" .. tostring(sound.TimeLength) .. " s, playing=" .. tostring(sound.IsPlaying))
end)

-- Keep it going: if the track ever stops (after a hiccup, for instance), start it again.
local lastCheck = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastCheck < 2 then
		return
	end
	lastCheck = now
	if sound.IsLoaded and not sound.IsPlaying then
		sound:Play()
	end
end)

-- If it hasn't loaded after a while, say why (usually the audio isn't allowed in this experience).
task.delay(20, function()
	if not sound.IsLoaded then
		warn("[Music] The soundtrack (audio " .. tostring(id) .. ") hasn't loaded. Check that the audio is yours and is available to this experience.")
	end
end)
