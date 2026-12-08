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
		warning = "O portal do boss diário abre em %d minutos! Boss de hoje: %s.",
		opened = "O portal do boss diário está aberto! %s aparece na arena em %d minutos.",
		bossSpawned = "%s apareceu na arena do boss diário!",
		bossDefeated = "%s foi derrotado! O portal do boss diário fecha em %d segundos.",
		closed = "O portal do boss diário fechou. Até amanhã!",
	},
}
