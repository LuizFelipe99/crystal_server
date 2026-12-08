local dailyBossConfig = dofile("data/scripts/daily_boss/daily_boss_config.lua")

local SECONDS_PER_MINUTE = 60
local BOSS_DEATH_EVENT_NAME = "DailyBossDeath"

local dailyBossState = {
	isPortalOpen = false,
	lastOpenedDayKey = nil,
	announcedWarnings = {},
	closeEventId = nil,
}

local function currentEventClock()
	return os.date("!*t", os.time() + dailyBossConfig.timezoneOffsetSeconds)
end

local function buildDayKey(eventClock)
	return string.format("%04d-%02d-%02d", eventClock.year, eventClock.month, eventClock.day)
end

local function minutesUntilOpen(eventClock)
	local currentMinuteOfDay = eventClock.hour * SECONDS_PER_MINUTE + eventClock.min
	local openMinuteOfDay = dailyBossConfig.openHour * SECONDS_PER_MINUTE + dailyBossConfig.openMinute
	return openMinuteOfDay - currentMinuteOfDay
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
	dailyBossState.isPortalOpen = false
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

local function spawnDailyBoss()
	if not dailyBossConfig.bossName or not dailyBossConfig.bossSpawnPosition then
		return
	end
	local dailyBoss = Game.createMonster(dailyBossConfig.bossName, dailyBossConfig.bossSpawnPosition, false, true)
	if not dailyBoss then
		logger.error("[DailyBoss] Could not spawn {} at the configured position.", dailyBossConfig.bossName)
		return
	end
	dailyBoss:registerEvent(BOSS_DEATH_EVENT_NAME)
end

local function openPortal()
	if findPortalItem() then
		dailyBossState.isPortalOpen = true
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
	dailyBossState.isPortalOpen = true
	spawnDailyBoss()
	Game.broadcastMessage(dailyBossConfig.messages.opened, MESSAGE_EVENT_ADVANCE)
	return true
end

local function announcePendingWarning(eventClock, dayKey)
	local remainingMinutes = minutesUntilOpen(eventClock)
	for _, warningMinutes in ipairs(dailyBossConfig.warningMinutesBeforeOpen) do
		local warningKey = dayKey .. "-" .. warningMinutes
		if remainingMinutes == warningMinutes and not dailyBossState.announcedWarnings[warningKey] then
			dailyBossState.announcedWarnings[warningKey] = true
			Game.broadcastMessage(string.format(dailyBossConfig.messages.warning, warningMinutes), MESSAGE_EVENT_ADVANCE)
		end
	end
end

local dailyBossDeath = CreatureEvent(BOSS_DEATH_EVENT_NAME)

function dailyBossDeath.onDeath(creature)
	scheduleCloseAfterBossDeath(creature:getName())
	return true
end

dailyBossDeath:register()

local dailyBossClock = GlobalEvent("DailyBossPortalClock")

function dailyBossClock.onThink()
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
		local closed = removePortal()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, closed and "Daily boss portal closed." or "The daily boss portal is not open.")
		return true
	end
	if command == "status" then
		local eventClock = currentEventClock()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Portal open: %s. Event clock: %02d:%02d. Opens daily at %02d:%02d.", findPortalItem() and "yes" or "no", eventClock.hour, eventClock.min, dailyBossConfig.openHour, dailyBossConfig.openMinute))
		return true
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Usage: /dailyboss open | close | status")
	return true
end

dailyBossCommand:separator(" ")
dailyBossCommand:groupType("god")
dailyBossCommand:register()
