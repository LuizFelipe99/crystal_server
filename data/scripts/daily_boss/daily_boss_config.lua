return {
	openHour = 21,
	openMinute = 0,
	timezoneOffsetSeconds = -3 * 60 * 60,
	warningMinutesBeforeOpen = { 15, 5 },
	checkIntervalMilliseconds = 15 * 1000,

	portalItemId = 25048,
	portalActionId = 48210,
	portalPosition = Position(32343, 32219, 7),
	arenaEntryPosition = Position(31540, 34024, 5),
	secondsToClosePortalAfterBossDeath = 30,

	bossName = nil,
	bossSpawnPosition = nil,

	messages = {
		warning = "O portal do boss diário abre em %d minutos!",
		opened = "O portal do boss diário está aberto! Ele fica ativo até o boss morrer.",
		bossDefeated = "%s foi derrotado! O portal do boss diário fecha em %d segundos.",
		closed = "O portal do boss diário fechou. Até amanhã!",
	},
}
