local AUTOSAVE_INTERVAL_MILLIS = 5 * 60 * 1000
local DELAY_BETWEEN_SAVES_MILLIS = 150

local function saveOnlinePlayer(playerId)
	local player = Player(playerId)
	if not player then
		return
	end

	player:save()
end

local playerAutosave = GlobalEvent("PlayerAutosave")

function playerAutosave.onThink(interval)
	local onlinePlayers = Game.getPlayers()
	for playerIndex, player in ipairs(onlinePlayers) do
		addEvent(saveOnlinePlayer, playerIndex * DELAY_BETWEEN_SAVES_MILLIS, player:getId())
	end
	return true
end

playerAutosave:interval(AUTOSAVE_INTERVAL_MILLIS)
playerAutosave:register()
