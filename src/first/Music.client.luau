-- The soundtrack: plays on a loop from the moment the game starts (including
-- the start menu) and never stops. It lives in SoundService, so it keeps going
-- when you respawn. Runs from ReplicatedFirst so it starts before anything else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

-- If it hasn't loaded after a while, say why (usually the audio isn't allowed in this experience).
task.delay(20, function()
	if not sound.IsLoaded then
		warn("[Music] The soundtrack (audio " .. tostring(id) .. ") hasn't loaded. Check that the audio is yours and is available to this experience.")
	end
end)
