-- Reads a KeyframeSequence (raw animation data) and works out the pose of each
-- body part at any moment. This lets us play animations that haven't been
-- published to Roblox, by moving the character's joints ourselves.
local KeyframeAnimation = {}

export type Key = { time: number, cframe: CFrame }
export type Clip = { length: number, tracks: { [string]: { Key } } }

function KeyframeAnimation.load(sequence: Instance): Clip
	local tracks: { [string]: { Key } } = {}
	local length = 0
	for _, keyframe in sequence:GetChildren() do
		if keyframe:IsA("Keyframe") then
			local time = (keyframe :: any).Time
			length = math.max(length, time)
			for _, pose in keyframe:GetDescendants() do
				-- Weight 0 means "this part isn't animated" (the root part).
				if pose:IsA("Pose") and (pose :: any).Weight > 0 then
					local track = tracks[pose.Name]
					if not track then
						track = {}
						tracks[pose.Name] = track
					end
					table.insert(track, { time = time, cframe = (pose :: any).CFrame })
				end
			end
		end
	end
	for _, track in tracks do
		table.sort(track, function(a, b)
			return a.time < b.time
		end)
	end
	return { length = length, tracks = tracks }
end

-- Pose of one body part at time t (seconds, 0 to clip.length).
function KeyframeAnimation.sample(clip: Clip, partName: string, t: number): CFrame?
	local track = clip.tracks[partName]
	if not track or #track == 0 then
		return nil
	end
	if t <= track[1].time then
		return track[1].cframe
	end
	local last = track[#track]
	if t >= last.time then
		return last.cframe
	end
	-- Binary search for the two keys around t.
	local low, high = 1, #track
	while high - low > 1 do
		local mid = (low + high) // 2
		if track[mid].time <= t then
			low = mid
		else
			high = mid
		end
	end
	local a, b = track[low], track[high]
	local span = b.time - a.time
	if span <= 0 then
		return b.cframe
	end
	return a.cframe:Lerp(b.cframe, (t - a.time) / span)
end

return KeyframeAnimation
