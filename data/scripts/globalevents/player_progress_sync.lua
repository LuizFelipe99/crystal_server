local PROGRESS_SYNC_INTERVAL_MILLIS = 5 * 60 * 1000
local DELAY_BETWEEN_PLAYERS_MILLIS = 50

local SKILL_COLUMNS = {
	{ skill = SKILL_FIST, column = "skill_fist" },
	{ skill = SKILL_CLUB, column = "skill_club" },
	{ skill = SKILL_SWORD, column = "skill_sword" },
	{ skill = SKILL_AXE, column = "skill_axe" },
	{ skill = SKILL_DISTANCE, column = "skill_dist" },
	{ skill = SKILL_SHIELD, column = "skill_shielding" },
	{ skill = SKILL_FISHING, column = "skill_fishing" },
}

local function buildProgressUpdateQuery(player)
	local assignments = {
		string.format("`level` = %d", player:getLevel()),
		string.format("`experience` = %.0f", player:getExperience()),
		string.format("`vocation` = %d", player:getVocation():getId()),
		string.format("`maglevel` = %d", player:getBaseMagicLevel()),
		string.format("`manaspent` = %.0f", player:getManaSpent()),
	}
	for _, skillColumn in ipairs(SKILL_COLUMNS) do
		table.insert(assignments, string.format("`%s` = %d", skillColumn.column, player:getSkillLevel(skillColumn.skill)))
		table.insert(assignments, string.format("`%s_tries` = %.0f", skillColumn.column, player:getSkillTries(skillColumn.skill)))
	end
	return string.format("UPDATE `players` SET %s WHERE `id` = %d", table.concat(assignments, ", "), player:getGuid())
end

local function syncPlayerProgress(playerId)
	local player = Player(playerId)
	if not player then
		return
	end

	db.asyncQuery(buildProgressUpdateQuery(player))
end

local playerProgressSync = GlobalEvent("PlayerProgressSync")

function playerProgressSync.onThink(interval)
	for playerIndex, player in ipairs(Game.getPlayers()) do
		addEvent(syncPlayerProgress, playerIndex * DELAY_BETWEEN_PLAYERS_MILLIS, player:getId())
	end
	return true
end

playerProgressSync:interval(PROGRESS_SYNC_INTERVAL_MILLIS)
playerProgressSync:register()
