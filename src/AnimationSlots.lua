--!strict
--[[
	AnimationSlots
	Paste animation IDs into slots (item -> view -> action) and play them by name.

	Config shape:
	{
		Pistol = {
			FirstPerson = { Idle = 0, Fire = 0, Reload = 0 }, -- paste your IDs here
			ThirdPerson = { Idle = 0, Fire = 0, Reload = 0 },
		},
	}

	Empty slots (0, "" or "rbxassetid://0") are skipped with one warning each.
]]

export type SlotId = string | number
export type Config = { [string]: { [string]: { [string]: SlotId } } }

local AnimationSlots = {}
AnimationSlots.__index = AnimationSlots

export type AnimationSlots = typeof(setmetatable(
	{} :: {
		_animator: Animator,
		_config: Config,
		_tracks: { [string]: AnimationTrack },
		_warned: { [string]: boolean },
	},
	AnimationSlots
))

local function toAssetId(id: SlotId): string?
	if typeof(id) == "number" then
		if id <= 0 then
			return nil
		end
		return "rbxassetid://" .. tostring(id)
	end
	local s = id :: string
	if s == "" or s == "rbxassetid://0" then
		return nil
	end
	if string.match(s, "^%d+$") then
		return "rbxassetid://" .. s
	end
	return s
end

function AnimationSlots.new(animator: Animator, config: Config): AnimationSlots
	local self = setmetatable({
		_animator = animator,
		_config = config,
		_tracks = {},
		_warned = {},
	}, AnimationSlots)
	return self
end

function AnimationSlots._warnOnce(self: AnimationSlots, key: string, message: string)
	if not self._warned[key] then
		self._warned[key] = true
		warn("[AnimationSlots] " .. message)
	end
end

-- Returns the loaded track for a slot, or nil if the slot is missing/empty.
function AnimationSlots.Get(self: AnimationSlots, item: string, view: string, action: string): AnimationTrack?
	local key = item .. "/" .. view .. "/" .. action
	local cached = self._tracks[key]
	if cached then
		return cached
	end

	local itemSlots = self._config[item]
	local viewSlots = itemSlots and itemSlots[view]
	local rawId = viewSlots and viewSlots[action]
	if rawId == nil then
		self:_warnOnce(key, "No slot for " .. key)
		return nil
	end

	local assetId = toAssetId(rawId)
	if not assetId then
		self:_warnOnce(key, "Slot " .. key .. " is empty - paste an animation ID")
		return nil
	end

	local animation = Instance.new("Animation")
	animation.AnimationId = assetId
	local track = self._animator:LoadAnimation(animation)
	self._tracks[key] = track
	return track
end

function AnimationSlots.Play(
	self: AnimationSlots,
	item: string,
	view: string,
	action: string,
	fadeTime: number?
): AnimationTrack?
	local track = self:Get(item, view, action)
	if track then
		track:Play(fadeTime or 0.1)
	end
	return track
end

-- Stops every playing track that belongs to one item (all views and actions).
function AnimationSlots.StopItem(self: AnimationSlots, item: string, fadeTime: number?)
	local prefix = item .. "/"
	for key, track in self._tracks do
		if string.sub(key, 1, #prefix) == prefix and track.IsPlaying then
			track:Stop(fadeTime or 0.1)
		end
	end
end

-- Stops and unloads everything (e.g. on character removal).
function AnimationSlots.Destroy(self: AnimationSlots)
	for _, track in self._tracks do
		track:Stop(0)
		track:Destroy()
	end
	table.clear(self._tracks)
end

return AnimationSlots
