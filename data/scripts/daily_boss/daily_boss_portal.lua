local json = dofile("data/libs/dkjson.lua")
local dailyBossConfig = dofile("data/scripts/daily_boss/daily_boss_config.lua")

local SECONDS_PER_MINUTE = 60
local BOSS_DEATH_EVENT_NAME = "DailyBossDeath"
local WEEKDAY_KEYS = { "sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday" }

local dailyBossState = {
	lastOpenedDayKey = nil,
	announcedWarnings = {},
	closeEventId = nil,
	spawnEventId = nil,
	bossCreatureId = nil,
}

local function loadSchedule()
	local scheduleFile = io.open(dailyBossConfig.scheduleFilePath, "r")
	if not scheduleFile then
		logger.error("[DailyBoss] Schedule file {} not found.", dailyBossConfig.scheduleFilePath)
		return nil
	end
	local scheduleContent = scheduleFile:read("*a")
	scheduleFile:close()
	local schedule = json.decode(scheduleContent)
	if type(schedule) ~= "table" or type(schedule.bossesByWeekday) ~= "table" then
		logger.error("[DailyBoss] Schedule file {} is invalid.", dailyBossConfig.scheduleFilePath)
		return nil
	end
	return schedule
end

local dailyBossSchedule = loadSchedule()

local function currentEventClock()
	return os.date("!*t", os.time() + dailyBossConfig.timezoneOffsetSeconds)
end

local function buildDayKey(eventClock)
	return string.format("%04d-%02d-%02d", eventClock.year, eventClock.month, eventClock.day)
end

local function minutesUntilOpen(eventClock)
	local currentMinuteOfDay = eventClock.hour * SECONDS_PER_MINUTE + eventClock.min
	local openMinuteOfDay = dailyBossSchedule.openHour * SECONDS_PER_MINUTE + dailyBossSchedule.openMinute
	return openMinuteOfDay - currentMinuteOfDay
end

local function bossNameForDay(eventClock)
	return dailyBossSchedule.bossesByWeekday[WEEKDAY_KEYS[eventClock.wday]]
end

local function findDailyBoss()
	if not dailyBossState.bossCreatureId then
		return nil
	end
	return Monster(dailyBossState.bossCreatureId)
end

local function findPortalItem()
	local portalTile = Tile(dailyBossConfig.portalPosition)
	if not portalTile then
		return nil
	end
	for _, tileItem in ipairs(portalTile:getItems() or {}) do
		if tileItem:getId() == dailyBossConfig.portalItemId and tileItem:getActionId() == dailyBossConfig.portalActionId then
			return tileItem
		end
	end
	return nil
end

local function removePortal()
	dailyBossState.closeEventId = nil
	local portalItem = findPortalItem()
	if not portalItem then
		return false
	end
	portalItem:remove()
	dailyBossConfig.portalPosition:sendMagicEffect(CONST_ME_POFF)
	Game.broadcastMessage(dailyBossConfig.messages.closed, MESSAGE_EVENT_ADVANCE)
	return true
end

local function scheduleCloseAfterBossDeath(bossName)
	if dailyBossState.closeEventId then
		return
	end
	local secondsToClose = dailyBossConfig.secondsToClosePortalAfterBossDeath
	Game.broadcastMessage(string.format(dailyBossConfig.messages.bossDefeated, bossName, secondsToClose), MESSAGE_EVENT_ADVANCE)
	dailyBossState.closeEventId = addEvent(removePortal, secondsToClose * 1000)
end

local function spawnDailyBoss(bossName)
	dailyBossState.spawnEventId = nil
	if findDailyBoss() then
		return
	end
	local dailyBoss = Game.createMonster(bossName, dailyBossConfig.bossSpawnPosition, false, true)
	if not dailyBoss then
		logger.error("[DailyBoss] Could not spawn {} at the configured position.", bossName)
		return
	end
	dailyBoss:registerEvent(BOSS_DEATH_EVENT_NAME)
	dailyBossState.bossCreatureId = dailyBoss:getId()
	Game.broadcastMessage(string.format(dailyBossConfig.messages.bossSpawned, bossName), MESSAGE_EVENT_ADVANCE)
end

local function scheduleBossSpawn(bossName)
	if dailyBossState.spawnEventId or findDailyBoss() then
		return
	end
	dailyBossState.spawnEventId = addEvent(spawnDailyBoss, dailyBossSchedule.bossSpawnDelayMinutes * SECONDS_PER_MINUTE * 1000, bossName)
end

local function removeDailyBoss()
	if dailyBossState.spawnEventId then
		stopEvent(dailyBossState.spawnEventId)
		dailyBossState.spawnEventId = nil
	end
	local dailyBoss = findDailyBoss()
	dailyBossState.bossCreatureId = nil
	if dailyBoss then
		dailyBoss:remove()
	end
end

local function openPortal()
	if not dailyBossSchedule or findPortalItem() then
		return false
	end
	local bossName = bossNameForDay(currentEventClock())
	if not bossName then
		logger.error("[DailyBoss] No boss configured for today.")
		return false
	end
	local portalItem = Game.createItem(dailyBossConfig.portalItemId, 1, dailyBossConfig.portalPosition)
	if not portalItem then
		logger.error("[DailyBoss] Could not create the portal at the configured position.")
		return false
	end
	portalItem:setActionId(dailyBossConfig.portalActionId)
	portalItem:setDestination(dailyBossConfig.arenaEntryPosition)
	dailyBossConfig.portalPosition:sendMagicEffect(CONST_ME_TELEPORT)
	scheduleBossSpawn(bossName)
	Game.broadcastMessage(string.format(dailyBossConfig.messages.opened, bossName, dailyBossSchedule.bossSpawnDelayMinutes), MESSAGE_EVENT_ADVANCE)
	return true
end

local function announcePendingWarning(eventClock, dayKey)
	local remainingMinutes = minutesUntilOpen(eventClock)
	for _, warningMinutes in ipairs(dailyBossConfig.warningMinutesBeforeOpen) do
		local warningKey = dayKey .. "-" .. warningMinutes
		if remainingMinutes == warningMinutes and not dailyBossState.announcedWarnings[warningKey] then
			dailyBossState.announcedWarnings[warningKey] = true
			Game.broadcastMessage(string.format(dailyBossConfig.messages.warning, warningMinutes, bossNameForDay(eventClock) or "?"), MESSAGE_EVENT_ADVANCE)
		end
	end
end

local dailyBossDeath = CreatureEvent(BOSS_DEATH_EVENT_NAME)

function dailyBossDeath.onDeath(creature)
	dailyBossState.bossCreatureId = nil
	scheduleCloseAfterBossDeath(creature:getName())
	return true
end

dailyBossDeath:register()

local dailyBossClock = GlobalEvent("DailyBossPortalClock")

function dailyBossClock.onThink()
	if not dailyBossSchedule then
		return true
	end
	local eventClock = currentEventClock()
	local dayKey = buildDayKey(eventClock)
	announcePendingWarning(eventClock, dayKey)

	if minutesUntilOpen(eventClock) ~= 0 or dailyBossState.lastOpenedDayKey == dayKey then
		return true
	end

	dailyBossState.lastOpenedDayKey = dayKey
	openPortal()
	return true
end

dailyBossClock:interval(dailyBossConfig.checkIntervalMilliseconds)
dailyBossClock:register()

local dailyBossCommand = TalkAction("/dailyboss")

function dailyBossCommand.onSay(player, words, param)
	if not dailyBossSchedule then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Daily boss schedule is missing or invalid. Check the server console.")
		return true
	end
	local command = param:lower():gsub("^%s+", ""):gsub("%s+$", "")
	if command == "open" then
		local opened = openPortal()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, opened and "Daily boss portal opened." or "The daily boss portal is already open.")
		return true
	end
	if command == "close" then
		if dailyBossState.closeEventId then
			stopEvent(dailyBossState.closeEventId)
		end
		removeDailyBoss()
		local closed = removePortal()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, closed and "Daily boss portal closed." or "The daily boss portal is not open.")
		return true
	end
	if command == "status" then
		local eventClock = currentEventClock()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Portal open: %s. Boss alive: %s. Today's boss: %s. Event clock: %02d:%02d. Opens daily at %02d:%02d.", findPortalItem() and "yes" or "no", findDailyBoss() and "yes" or "no", bossNameForDay(eventClock) or "none", eventClock.hour, eventClock.min, dailyBossSchedule.openHour, dailyBossSchedule.openMinute))
		return true
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Usage: /dailyboss open | close | status")
	return true
end

dailyBossCommand:separator(" ")
dailyBossCommand:groupType("god")
dailyBossCommand:register()
