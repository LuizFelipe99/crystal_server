return {
	scheduleFilePath = "data/json/dailyboss/schedule.json",
	timezoneOffsetSeconds = -3 * 60 * 60,
	warningMinutesBeforeOpen = { 15, 5 },
	checkIntervalMilliseconds = 15 * 1000,

	portalItemId = 25048,
	portalActionId = 48210,
	portalPosition = Position(32343, 32219, 7),
	arenaEntryPosition = Position(31540, 34024, 5),
	bossSpawnPosition = Position(31536, 34056, 6),
	arenaArea = {
		from = Position(31507, 34012, 5),
		to = Position(31564, 34070, 6),
	},
	secondsToClosePortalAfterBossDeath = 30,

	messages = {
		warning = "The daily boss portal opens in %d minutes! Today's boss: %s.",
		opened = "The daily boss portal is open! %s appears in the arena in %d minutes.",
		bossSpawned = "%s has appeared in the daily boss arena!",
		bossDefeated = "%s has been defeated! The daily boss portal closes in %d seconds.",
		closed = "The daily boss portal has closed. See you tomorrow!",
	},
}
