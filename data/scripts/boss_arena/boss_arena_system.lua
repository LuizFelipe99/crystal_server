local json = dofile("data/libs/dkjson.lua")
local arenaConfig = dofile("data/scripts/boss_arena/boss_arena_config.lua")

local LEVER_SESSION_SECONDS = 120
local ROUND_WATCH_INTERVAL_MS = 2000
local LEVER_LEFT_ITEM_ID = 9110
local LEVER_RIGHT_ITEM_ID = 9111

local requestThrottle = RequestThrottle.new(500)
local roundByArenaId = {}
local arenaIdByMonsterId = {}
local leverSessionByPlayerGuid = {}
local nextRoundToken = 0

local function findDifficulty(difficultyKey)
	for _, difficulty in ipairs(arenaConfig.difficulties) do
		if difficulty.key == difficultyKey then
			return difficulty
		end
	end
	return nil
end

local function findArena(arenaId)
	for _, arena in ipairs(arenaConfig.arenas) do
		if arena.id == arenaId then
			return arena
		end
	end
	return nil
end

local function offsetPosition(basePosition, offset)
	return Position(basePosition.x + offset.x, basePosition.y + offset.y, basePosition.z)
end

local function isInsideArea(position, area)
	return position:isInRange(area.from, area.to)
end

local function sendToPlayer(player, payload)
	player:sendExtendedOpcode(arenaConfig.opcode, json.encode(payload))
end

local function sendFailure(player, message)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
	sendToPlayer(player, { action = "failure", message = message })
end

local function hasPremiumAccount(player)
	return (player:getPremiumDays() or 0) > 0
end

local function bypassesRestrictions(player)
	return player:getAccountType() >= ACCOUNT_TYPE_GAMEMASTER
end

local function getArenaCreatures(arena)
	local rangeX = math.max(arena.center.x - arena.from.x, arena.to.x - arena.center.x)
	local rangeY = math.max(arena.center.y - arena.from.y, arena.to.y - arena.center.y)
	local creatures = {}
	for _, spectator in ipairs(Game.getSpectators(arena.center, false, false, rangeX, rangeX, rangeY, rangeY)) do
		if isInsideArea(spectator:getPosition(), arena) then
			creatures[#creatures + 1] = spectator
		end
	end
	return creatures
end

local function getArenaPlayers(arena)
	local players = {}
	for _, creature in ipairs(getArenaCreatures(arena)) do
		local player = creature:getPlayer()
		if player then
			players[#players + 1] = player
		end
	end
	return players
end

local function isArenaFree(arena)
	return roundByArenaId[arena.id] == nil and #getArenaPlayers(arena) == 0
end

local function findFreeArena()
	for _, arena in ipairs(arenaConfig.arenas) do
		if isArenaFree(arena) then
			return arena
		end
	end
	return nil
end

local function buildArenaStatus()
	local arenaStatus = {}
	for _, arena in ipairs(arenaConfig.arenas) do
		arenaStatus[#arenaStatus + 1] = { id = arena.id, occupied = not isArenaFree(arena) }
	end
	return arenaStatus
end

local function bossCooldownSeconds(bossName)
	local bossLever = BossLever[bossName:lower()]
	if type(bossLever) == "table" and bossLever.timeToFightAgain then
		return bossLever.timeToFightAgain
	end
	return configManager.getNumber(configKeys.BOSS_DEFAULT_TIME_TO_FIGHT_AGAIN)
end

local function remainingCooldownSeconds(player, bossName)
	if bypassesRestrictions(player) then
		return 0
	end
	local cooldownEndsAt = tonumber(player:getBossCooldown(bossName)) or 0
	return math.max(0, cooldownEndsAt - os.time())
end

local function isOnLeverTile(player, difficulty)
	return player:getPosition() == difficulty.playerTiles[1]
end

local function findPlayerOnTile(position)
	local tile = Tile(position)
	if not tile then
		return nil
	end

	for _, creature in ipairs(tile:getCreatures() or {}) do
		local player = creature:getPlayer()
		if player then
			return player
		end
	end
	return nil
end

local function collectGroup(player, difficulty)
	local group = { player }
	for tileIndex = 2, #difficulty.playerTiles do
		local tilePlayer = findPlayerOnTile(difficulty.playerTiles[tileIndex])
		if tilePlayer and tilePlayer:getId() ~= player:getId() then
			group[#group + 1] = tilePlayer
		end
	end
	return group
end

local function findMissingRequiredBosses(player, bossName)
	if bossName:lower() ~= "bakragore" or not RottenBloodBakragoreRequirement or bypassesRestrictions(player) then
		return {}
	end
	return RottenBloodBakragoreRequirement.getMissingBosses(player)
end

local function describeBossBlocks(group, bossName)
	local bossBlocks = {}
	for _, member in ipairs(group) do
		local missingBosses = findMissingRequiredBosses(member, bossName)
		local remainingSeconds = remainingCooldownSeconds(member, bossName)
		if #missingBosses > 0 then
			bossBlocks[#bossBlocks + 1] = { name = member:getName(), missing = missingBosses }
		elseif remainingSeconds > 0 then
			bossBlocks[#bossBlocks + 1] = { name = member:getName(), seconds = remainingSeconds }
		end
	end
	return bossBlocks
end

local function describeBossOutfit(bossName)
	local outfit = MonsterType(bossName):outfit()
	return {
		type = outfit.lookType,
		auxType = outfit.lookTypeEx,
		head = outfit.lookHead,
		body = outfit.lookBody,
		legs = outfit.lookLegs,
		feet = outfit.lookFeet,
		addons = outfit.lookAddons,
	}
end

local function maxBossesFor(player)
	if hasPremiumAccount(player) then
		return arenaConfig.maxBossesPerRound.vip
	end
	return arenaConfig.maxBossesPerRound.free
end

local function collectGroupNames(group)
	local groupNames = {}
	for _, member in ipairs(group) do
		groupNames[#groupNames + 1] = member:getName()
	end
	return groupNames
end

local PRESET_SLOT_COUNT = 3
local PRESET_NAME_MAX_LENGTH = 12

local function presetStore(player)
	return player:kv():scoped("boss-arena-presets")
end

local function loadPresets(player, difficultyKey)
	local storedPresets = presetStore(player):get(difficultyKey)
	if type(storedPresets) ~= "string" then
		return {}
	end

	local presets = json.decode(storedPresets)
	if type(presets) ~= "table" then
		return {}
	end
	return presets
end

local function storePresets(player, difficultyKey, presets)
	presetStore(player):set(difficultyKey, json.encode(presets))
end

local function describePresets(player, difficulty)
	if not hasPremiumAccount(player) then
		return {}
	end

	local presets = loadPresets(player, difficulty.key)
	local presetList = {}
	for slot = 1, PRESET_SLOT_COUNT do
		local preset = presets[tostring(slot)]
		if type(preset) == "table" then
			presetList[#presetList + 1] = { slot = slot, name = preset.name, bosses = preset.bosses }
		end
	end
	return presetList
end

local function sendBossList(player, difficulty)
	local group = collectGroup(player, difficulty)
	local bosses = {}
	for _, bossName in ipairs(difficulty.bosses) do
		local monsterType = MonsterType(bossName)
		if monsterType then
			bosses[#bosses + 1] = {
				name = bossName,
				displayName = monsterType:name(),
				outfit = describeBossOutfit(bossName),
				cooldownSeconds = bossCooldownSeconds(bossName),
				blockedBy = describeBossBlocks(group, bossName),
			}
		end
	end

	sendToPlayer(player, {
		action = "open",
		difficulty = difficulty.key,
		title = difficulty.label,
		isVip = hasPremiumAccount(player),
		maxSelection = maxBossesFor(player),
		presetSlotCount = PRESET_SLOT_COUNT,
		presets = describePresets(player, difficulty),
		secondsPerWave = arenaConfig.secondsPerWave,
		secondsBetweenWaves = arenaConfig.secondsBetweenWaves,
		secondsToLeave = arenaConfig.secondsToLeaveAfterRound,
		hazardIntervalSeconds = arenaConfig.hazard.markIntervalSeconds,
		hazardWarningSeconds = arenaConfig.hazard.warningSeconds,
		hazardDamagePercent = arenaConfig.hazard.damagePercent,
		hazardLethalSeconds = arenaConfig.hazard.lethalWindowSeconds,
		waveSize = arenaConfig.waveSize,
		group = collectGroupNames(group),
		arenas = buildArenaStatus(),
		bosses = bosses,
	})
end

local function sendRoundMessage(arena, message)
	for _, player in ipairs(getArenaPlayers(arena)) do
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, message)
	end
end

local function getActiveRound(arenaId, roundToken)
	local round = roundByArenaId[arenaId]
	if not round or round.token ~= roundToken then
		return nil
	end
	return round
end

local function removeArenaMonsters(arena)
	for _, creature in ipairs(getArenaCreatures(arena)) do
		local monster = creature:getMonster()
		if monster and not monster:getMaster() then
			arenaIdByMonsterId[monster:getId()] = nil
			monster:remove()
		end
	end
end

local function sendPlayerToExit(player, exitPosition)
	player:teleportTo(exitPosition)
	exitPosition:sendMagicEffect(CONST_ME_TELEPORT)
end

local function isMonsterCorpse(item)
	return ItemType(item:getId()):isCorpse() and not item:hasAttribute(ITEM_ATTRIBUTE_DESCRIPTION)
end

local function clearMonsterCorpses(arena)
	for x = arena.from.x, arena.to.x do
		for y = arena.from.y, arena.to.y do
			local tile = Tile(Position(x, y, arena.center.z))
			if tile then
				local corpses = {}
				for _, item in ipairs(tile:getItems() or {}) do
					if isMonsterCorpse(item) then
						corpses[#corpses + 1] = item
					end
				end
				for _, corpse in ipairs(corpses) do
					corpse:remove()
				end
			end
		end
	end
end

local function countAliveBosses(round)
	local aliveCount = 0
	for _ in pairs(round.aliveMonsterIds) do
		aliveCount = aliveCount + 1
	end
	return aliveCount
end

local function countRemainingBosses(round)
	local pendingCount = math.max(0, #round.bossQueue - round.nextBossIndex + 1)
	return countAliveBosses(round) + pendingCount
end

local function buildRoundPanel(round)
	local nowSeconds = os.time()
	return {
		action = "roundPanel",
		totalBosses = #round.bossQueue,
		remainingBosses = countRemainingBosses(round),
		elapsedSeconds = nowSeconds - round.startedAtSeconds,
		waveSecondsLeft = round.waveEndsAtSeconds and math.max(0, round.waveEndsAtSeconds - nowSeconds) or nil,
		finished = round.finished or nil,
	}
end

local function hideRoundPanelForName(playerName)
	local player = Player(playerName)
	if player then
		sendToPlayer(player, { action = "roundPanelHide" })
	end
end

local function syncRoundPanel(arena, round)
	local panel = buildRoundPanel(round)
	local playerNamesInArena = {}
	for _, player in ipairs(getArenaPlayers(arena)) do
		local playerName = player:getName()
		playerNamesInArena[playerName] = true
		round.panelPlayerNames[playerName] = true
		sendToPlayer(player, panel)
	end

	for playerName in pairs(round.panelPlayerNames) do
		if not playerNamesInArena[playerName] then
			round.panelPlayerNames[playerName] = nil
			hideRoundPanelForName(playerName)
		end
	end
end

local function hideRoundPanel(round)
	for playerName in pairs(round.panelPlayerNames) do
		hideRoundPanelForName(playerName)
	end
	round.panelPlayerNames = {}
end

local function closeArena(arenaId, roundToken, closingMessage)
	local round = getActiveRound(arenaId, roundToken)
	if not round then
		return
	end

	local arena = findArena(arenaId)
	if closingMessage then
		sendRoundMessage(arena, closingMessage)
	end

	hideRoundPanel(round)

	removeArenaMonsters(arena)
	clearMonsterCorpses(arena)
	for _, player in ipairs(getArenaPlayers(arena)) do
		sendPlayerToExit(player, round.exit)
	end
	roundByArenaId[arenaId] = nil
end

local function applyBossCooldown(arena, bossName)
	local cooldownEndsAt = os.time() + bossCooldownSeconds(bossName)
	for _, player in ipairs(getArenaPlayers(arena)) do
		player:setBossCooldown(bossName, cooldownEndsAt)
	end
end

local function hasAliveBosses(round)
	return next(round.aliveMonsterIds) ~= nil
end

local function hasPendingBosses(round)
	return round.bossQueue[round.nextBossIndex] ~= nil
end

local function finishRound(arenaId, roundToken)
	local round = getActiveRound(arenaId, roundToken)
	if not round then
		return
	end

	round.finished = true
	round.waveEndsAtSeconds = nil
	syncRoundPanel(findArena(arenaId), round)
	sendRoundMessage(findArena(arenaId), string.format("Round finished! Your loot is in the reward chest. Leaving the arena in %d seconds.", arenaConfig.secondsToLeaveAfterRound))
	addEvent(closeArena, arenaConfig.secondsToLeaveAfterRound * 1000, arenaId, roundToken, "The boss arena is closing.")
end

local function takeNextWave(round)
	local wave = {}
	while #wave < arenaConfig.waveSize and hasPendingBosses(round) do
		wave[#wave + 1] = round.bossQueue[round.nextBossIndex]
		round.nextBossIndex = round.nextBossIndex + 1
	end
	return wave
end

local spawnNextWave

local function scheduleNextWave(arenaId, roundToken, delaySeconds)
	addEvent(spawnNextWave, delaySeconds * 1000, arenaId, roundToken)
end

local function removeAliveBosses(round)
	for monsterId in pairs(round.aliveMonsterIds) do
		arenaIdByMonsterId[monsterId] = nil
		local monster = Monster(monsterId)
		if monster then
			monster:getPosition():sendMagicEffect(CONST_ME_POFF)
			monster:remove()
		end
	end
	round.aliveMonsterIds = {}
end

local function onWaveTimeout(arenaId, roundToken, waveNumber)
	local round = getActiveRound(arenaId, roundToken)
	if not round or round.waveNumber ~= waveNumber or not hasAliveBosses(round) then
		return
	end

	local arena = findArena(arenaId)
	removeAliveBosses(round)
	round.waveEndsAtSeconds = nil
	syncRoundPanel(arena, round)
	if hasPendingBosses(round) then
		sendRoundMessage(arena, string.format("Time is up! The remaining bosses vanished. The next bosses arrive in %d seconds.", arenaConfig.secondsBetweenWaves))
		scheduleNextWave(arenaId, roundToken, arenaConfig.secondsBetweenWaves)
		return
	end

	sendRoundMessage(arena, "Time is up! The remaining bosses vanished.")
	finishRound(arenaId, roundToken)
end

local function spawnWaveBoss(round, arena, bossName, spawnSlot)
	local spawnPosition = offsetPosition(arena.center, arenaConfig.bossSpawnOffsets[spawnSlot])
	local monster = Game.createMonster(bossName, spawnPosition, true, true)
	if not monster then
		logger.warn("[BossArena] Could not spawn {} in arena {}", bossName, arena.id)
		return nil
	end

	monster:registerEvent("BossArenaBossDeath")
	round.aliveMonsterIds[monster:getId()] = true
	arenaIdByMonsterId[monster:getId()] = arena.id
	spawnPosition:sendMagicEffect(CONST_ME_TELEPORT)
	applyBossCooldown(arena, bossName)
	return monster
end

spawnNextWave = function(arenaId, roundToken)
	local round = getActiveRound(arenaId, roundToken)
	if not round or round.finished then
		return
	end

	local arena = findArena(arenaId)
	clearMonsterCorpses(arena)
	local wave = takeNextWave(round)
	local spawnedNames = {}
	for spawnSlot, bossName in ipairs(wave) do
		local monster = spawnWaveBoss(round, arena, bossName, spawnSlot)
		if monster then
			spawnedNames[#spawnedNames + 1] = monster:getName()
		end
	end

	if #spawnedNames == 0 then
		if hasPendingBosses(round) then
			scheduleNextWave(arenaId, roundToken, 1)
			return
		end
		finishRound(arenaId, roundToken)
		return
	end

	round.waveNumber = round.waveNumber + 1
	round.waveEndsAtSeconds = os.time() + arenaConfig.secondsPerWave
	syncRoundPanel(arena, round)
	sendRoundMessage(arena, string.format("Wave %d: %s. You have %s.", round.waveNumber, table.concat(spawnedNames, " and "), Game.getTimeInWords(arenaConfig.secondsPerWave)))
	addEvent(onWaveTimeout, arenaConfig.secondsPerWave * 1000, arenaId, roundToken, round.waveNumber)
end

local function watchRound(arenaId, roundToken)
	local round = getActiveRound(arenaId, roundToken)
	if not round then
		return
	end

	local arena = findArena(arenaId)
	if #getArenaPlayers(arena) == 0 then
		closeArena(arenaId, roundToken)
		return
	end

	syncRoundPanel(arena, round)
	addEvent(watchRound, ROUND_WATCH_INTERVAL_MS, arenaId, roundToken)
end

local function isWithinMarkArea(position, markCenter)
	return position.z == markCenter.z and math.abs(position.x - markCenter.x) <= 1 and math.abs(position.y - markCenter.y) <= 1
end

local function removeMagicFields(tilePosition)
	local tile = Tile(tilePosition)
	if not tile then
		return
	end

	local magicFields = {}
	for _, item in ipairs(tile:getItems() or {}) do
		if ItemType(item:getId()):isMagicField() then
			magicFields[#magicFields + 1] = item
		end
	end
	for _, magicField in ipairs(magicFields) do
		magicField:remove()
	end
end

local function createHazardMark(arena, center, nowMilliseconds)
	local hazardConfig = arenaConfig.hazard
	local markTiles = {}
	for offsetX = -1, 1 do
		for offsetY = -1, 1 do
			local tilePosition = Position(center.x + offsetX, center.y + offsetY, center.z)
			if isInsideArea(tilePosition, arena) and Tile(tilePosition) then
				markTiles[#markTiles + 1] = tilePosition
				removeMagicFields(tilePosition)
				tilePosition:sendMagicEffect(hazardConfig.warningEffect)
			end
		end
	end
	return { center = Position(center.x, center.y, center.z), tiles = markTiles, explodeAt = nowMilliseconds + hazardConfig.warningSeconds * 1000 }
end

local function applyHazardDamage(round, player, nowMilliseconds)
	local hazardConfig = arenaConfig.hazard
	local playerGuid = player:getGuid()
	local lastHitAt = round.hazard.lastHitAtByGuid[playerGuid]
	round.hazard.lastHitAtByGuid[playerGuid] = nowMilliseconds

	if lastHitAt and nowMilliseconds - lastHitAt <= hazardConfig.lethalWindowSeconds * 1000 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You were caught by the arena explosion twice!")
		local lethalDamage = player:getHealth() + player:getMaxHealth()
		doTargetCombatHealth(0, player, COMBAT_UNDEFINEDDAMAGE, -lethalDamage, -lethalDamage, CONST_ME_NONE, ORIGIN_NONE)
		return
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Watch the marked ground! Another hit within %d seconds is lethal.", hazardConfig.lethalWindowSeconds))
	local damage = math.floor(player:getMaxHealth() * hazardConfig.damagePercent / 100)
	doTargetCombatHealth(0, player, COMBAT_UNDEFINEDDAMAGE, -damage, -damage, CONST_ME_NONE, ORIGIN_NONE)
end

local function explodeHazardMark(round, mark, arenaPlayers, hitPlayerGuids, nowMilliseconds)
	for _, tilePosition in ipairs(mark.tiles) do
		tilePosition:sendMagicEffect(arenaConfig.hazard.explosionEffect)
	end
	for _, player in ipairs(arenaPlayers) do
		local playerGuid = player:getGuid()
		if not hitPlayerGuids[playerGuid] and isWithinMarkArea(player:getPosition(), mark.center) then
			hitPlayerGuids[playerGuid] = true
			applyHazardDamage(round, player, nowMilliseconds)
		end
	end
end

local function isHazardActive(round)
	return not round.finished and hasAliveBosses(round)
end

local function scheduleHazardMarks(round, arena, arenaPlayers, nowMilliseconds)
	local hazardConfig = arenaConfig.hazard
	local intervalMilliseconds = hazardConfig.markIntervalSeconds * 1000
	for _, player in ipairs(arenaPlayers) do
		local playerGuid = player:getGuid()
		local nextMarkAt = round.hazard.nextMarkAtByGuid[playerGuid]
		if not nextMarkAt then
			round.hazard.nextMarkAtByGuid[playerGuid] = nowMilliseconds + math.random(hazardConfig.firstMarkMinDelaySeconds * 1000, intervalMilliseconds)
		elseif nowMilliseconds >= nextMarkAt then
			round.hazard.pendingMarks[#round.hazard.pendingMarks + 1] = createHazardMark(arena, player:getPosition(), nowMilliseconds)
			round.hazard.nextMarkAtByGuid[playerGuid] = nowMilliseconds + intervalMilliseconds
		end
	end
end

local function processHazardMarks(round, arenaPlayers, nowMilliseconds)
	local hazardConfig = arenaConfig.hazard
	local refreshEveryTicks = hazardConfig.warningEffectEveryTicks or 0
	local shouldRefreshWarning = refreshEveryTicks > 0 and round.hazard.tickCount % refreshEveryTicks == 0
	local hitPlayerGuids = {}
	local remainingMarks = {}
	for _, mark in ipairs(round.hazard.pendingMarks) do
		if nowMilliseconds >= mark.explodeAt then
			explodeHazardMark(round, mark, arenaPlayers, hitPlayerGuids, nowMilliseconds)
		else
			remainingMarks[#remainingMarks + 1] = mark
			if shouldRefreshWarning then
				for _, tilePosition in ipairs(mark.tiles) do
					tilePosition:sendMagicEffect(hazardConfig.warningEffect)
				end
			end
		end
	end
	round.hazard.pendingMarks = remainingMarks
end

local function resetHazard(round)
	round.hazard.pendingMarks = {}
	round.hazard.nextMarkAtByGuid = {}
end

local function hazardTick(arenaId, roundToken)
	local round = getActiveRound(arenaId, roundToken)
	if not round then
		return
	end

	round.hazard.tickCount = round.hazard.tickCount + 1
	if isHazardActive(round) then
		local arena = findArena(arenaId)
		local arenaPlayers = getArenaPlayers(arena)
		local nowMilliseconds = systemTime()
		scheduleHazardMarks(round, arena, arenaPlayers, nowMilliseconds)
		processHazardMarks(round, arenaPlayers, nowMilliseconds)
	else
		resetHazard(round)
	end
	addEvent(hazardTick, arenaConfig.hazard.tickMilliseconds, arenaId, roundToken)
end

local function startRound(arena, difficulty, group, bossQueue)
	nextRoundToken = nextRoundToken + 1
	local round = {
		token = nextRoundToken,
		difficultyKey = difficulty.key,
		exit = difficulty.exit,
		bossQueue = bossQueue,
		nextBossIndex = 1,
		waveNumber = 0,
		aliveMonsterIds = {},
		participantGuids = {},
		finished = false,
		startedAtSeconds = os.time(),
		waveEndsAtSeconds = nil,
		panelPlayerNames = {},
		hazard = { pendingMarks = {}, nextMarkAtByGuid = {}, lastHitAtByGuid = {}, tickCount = 0 },
	}
	roundByArenaId[arena.id] = round

	removeArenaMonsters(arena)
	clearMonsterCorpses(arena)
	local entryPosition = offsetPosition(arena.center, arenaConfig.playerEntryOffset)
	for _, member in ipairs(group) do
		round.participantGuids[member:getGuid()] = true
		member:teleportTo(entryPosition)
	end
	entryPosition:sendMagicEffect(CONST_ME_TELEPORT)
	syncRoundPanel(arena, round)

	sendRoundMessage(arena, string.format("Arena %d is now occupied by your group. %d boss(es) are coming, %d at a time.", arena.id, #bossQueue, arenaConfig.waveSize))
	scheduleNextWave(arena.id, round.token, arenaConfig.secondsBeforeFirstWave)
	addEvent(watchRound, ROUND_WATCH_INTERVAL_MS, arena.id, round.token)
	addEvent(hazardTick, arenaConfig.hazard.tickMilliseconds, arena.id, round.token)
end

local function shuffleInPlace(values)
	for currentIndex = #values, 2, -1 do
		local swapIndex = math.random(currentIndex)
		values[currentIndex], values[swapIndex] = values[swapIndex], values[currentIndex]
	end
end

local function indexBossesByName(difficulty)
	local bossIndexByName = {}
	for bossIndex, bossName in ipairs(difficulty.bosses) do
		bossIndexByName[bossName] = bossIndex
	end
	return bossIndexByName
end

local function resolveBossQueue(player, difficulty, requestedBosses)
	if type(requestedBosses) ~= "table" or #requestedBosses == 0 then
		return nil, "Select at least one boss."
	end

	local maxBosses = maxBossesFor(player)
	if #requestedBosses > maxBosses then
		return nil, string.format("You can select up to %d bosses per round.", maxBosses)
	end

	local bossIndexByName = indexBossesByName(difficulty)
	local alreadySelected = {}
	local bossQueue = {}
	for _, bossName in ipairs(requestedBosses) do
		if type(bossName) ~= "string" or not bossIndexByName[bossName] or alreadySelected[bossName] then
			return nil, "Invalid boss selection."
		end
		alreadySelected[bossName] = true
		bossQueue[#bossQueue + 1] = bossName
	end

	if not hasPremiumAccount(player) then
		shuffleInPlace(bossQueue)
	end
	return bossQueue
end

local function describeBlockConflict(block, bossName)
	if block.missing then
		return string.format("%s still needs to defeat %s to face %s.", block.name, table.concat(block.missing, ", "), bossName)
	end
	return string.format("%s has to wait %s to face %s again.", block.name, Game.getTimeInWords(block.seconds), bossName)
end

local function findBossConflict(group, bossQueue)
	for _, bossName in ipairs(bossQueue) do
		local bossBlocks = describeBossBlocks(group, bossName)
		if #bossBlocks > 0 then
			return describeBlockConflict(bossBlocks[1], bossName)
		end
	end
	return nil
end

local function findActiveLeverSession(player)
	local session = leverSessionByPlayerGuid[player:getGuid()]
	if not session or session.expiresAt < os.time() then
		return nil
	end
	return session
end

local function sanitizePresetName(presetName, slot)
	local defaultName = "Preset " .. slot
	if type(presetName) ~= "string" then
		return defaultName
	end

	local allowedCharacters = presetName:gsub("[^%w%s%-_]", "")
	local cleanName = allowedCharacters:match("^%s*(.-)%s*$"):sub(1, PRESET_NAME_MAX_LENGTH)
	if cleanName == "" then
		return defaultName
	end
	return cleanName
end

local function resolvePresetRequest(player, data)
	local difficulty = findDifficulty(data.difficulty)
	local slot = tonumber(data.slot)
	if not difficulty or not slot or slot ~= math.floor(slot) or slot < 1 or slot > PRESET_SLOT_COUNT then
		return nil
	end

	if not hasPremiumAccount(player) then
		sendFailure(player, "Boss presets are available for premium accounts.")
		return nil
	end
	return difficulty, slot
end

local function sendPresets(player, difficulty, resultMessage)
	sendToPlayer(player, { action = "presets", difficulty = difficulty.key, presets = describePresets(player, difficulty), message = resultMessage })
end

local function handleSavePreset(player, data)
	local difficulty, slot = resolvePresetRequest(player, data)
	if not difficulty then
		return
	end

	local bossQueue, selectionError = resolveBossQueue(player, difficulty, data.bosses)
	if not bossQueue then
		sendFailure(player, selectionError)
		return
	end

	local presets = loadPresets(player, difficulty.key)
	presets[tostring(slot)] = { name = sanitizePresetName(data.name, slot), bosses = bossQueue }
	storePresets(player, difficulty.key, presets)
	sendPresets(player, difficulty, "saved")
end

local function handleResetPreset(player, data)
	local difficulty, slot = resolvePresetRequest(player, data)
	if not difficulty then
		return
	end

	local presets = loadPresets(player, difficulty.key)
	presets[tostring(slot)] = nil
	storePresets(player, difficulty.key, presets)
	sendPresets(player, difficulty, "reset")
end

local function handleStart(player, requestedBosses)
	local session = findActiveLeverSession(player)
	if not session then
		sendFailure(player, "Use the lever again to choose your bosses.")
		return
	end

	local difficulty = findDifficulty(session.difficultyKey)
	if not isOnLeverTile(player, difficulty) then
		sendFailure(player, "You must stand on the tile next to the lever to start the arena.")
		return
	end

	local bossQueue, selectionError = resolveBossQueue(player, difficulty, requestedBosses)
	if not bossQueue then
		sendFailure(player, selectionError)
		return
	end

	local group = collectGroup(player, difficulty)
	local bossConflict = findBossConflict(group, bossQueue)
	if bossConflict then
		sendFailure(player, bossConflict)
		sendBossList(player, difficulty)
		return
	end

	local arena = findFreeArena()
	if not arena then
		sendFailure(player, "All boss arenas are occupied right now. Try again in a moment.")
		sendBossList(player, difficulty)
		return
	end

	leverSessionByPlayerGuid[player:getGuid()] = nil
	sendToPlayer(player, { action = "started", arenaId = arena.id })
	startRound(arena, difficulty, group, bossQueue)
end

local function toggleLeverItem(item)
	if item:getId() == LEVER_LEFT_ITEM_ID then
		item:transform(LEVER_RIGHT_ITEM_ID)
		return
	end
	if item:getId() == LEVER_RIGHT_ITEM_ID then
		item:transform(LEVER_LEFT_ITEM_ID)
	end
end

local function registerLever(difficulty)
	local leverAction = Action()
	function leverAction.onUse(player, item, fromPosition, target, toPosition, isHotkey)
		if not isOnLeverTile(player, difficulty) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Stand on the tile next to the lever to use it.")
			return true
		end

		toggleLeverItem(item)
		leverSessionByPlayerGuid[player:getGuid()] = { difficultyKey = difficulty.key, expiresAt = os.time() + LEVER_SESSION_SECONDS }
		sendBossList(player, difficulty)
		return true
	end
	leverAction:position(difficulty.lever)
	leverAction:register()
end

for _, difficulty in ipairs(arenaConfig.difficulties) do
	registerLever(difficulty)
end

local bossListValidation = GlobalEvent("BossArenaBossListValidation")

function bossListValidation.onStartup()
	for _, difficulty in ipairs(arenaConfig.difficulties) do
		for _, bossName in ipairs(difficulty.bosses) do
			if not MonsterType(bossName) then
				logger.warn("[BossArena] Unknown boss {} in {} list", bossName, difficulty.key)
			end
		end
	end
	return true
end

bossListValidation:register()

local bossDeathEvent = CreatureEvent("BossArenaBossDeath")

function bossDeathEvent.onDeath(creature)
	local monsterId = creature:getId()
	local arenaId = arenaIdByMonsterId[monsterId]
	if not arenaId then
		return true
	end

	arenaIdByMonsterId[monsterId] = nil
	local round = roundByArenaId[arenaId]
	if not round then
		return true
	end

	round.aliveMonsterIds[monsterId] = nil
	local arena = findArena(arenaId)
	if hasAliveBosses(round) then
		syncRoundPanel(arena, round)
		return true
	end

	round.waveEndsAtSeconds = nil
	syncRoundPanel(arena, round)

	if hasPendingBosses(round) then
		sendRoundMessage(arena, string.format("Wave cleared! The next bosses arrive in %d seconds.", arenaConfig.secondsBetweenWaves))
		scheduleNextWave(arenaId, round.token, arenaConfig.secondsBetweenWaves)
		return true
	end

	finishRound(arenaId, round.token)
	return true
end

bossDeathEvent:register()

local opcodeEvent = CreatureEvent("BossArenaOpcode")
opcodeEvent:type("extendedopcode")

function opcodeEvent.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= arenaConfig.opcode then
		return true
	end

	local data = json.decode(buffer)
	if type(data) ~= "table" or requestThrottle:isThrottled(player) then
		return true
	end

	if data.action == "start" then
		handleStart(player, data.bosses)
		return true
	end

	if data.action == "savePreset" then
		handleSavePreset(player, data)
		return true
	end

	if data.action == "resetPreset" then
		handleResetPreset(player, data)
		return true
	end

	if data.action == "close" then
		leverSessionByPlayerGuid[player:getGuid()] = nil
	end
	return true
end

opcodeEvent:register()

local function findArenaAtPosition(position)
	for _, arena in ipairs(arenaConfig.arenas) do
		if isInsideArea(position, arena) then
			return arena
		end
	end
	return nil
end

local loginEvent = CreatureEvent("BossArenaLogin")

function loginEvent.onLogin(player)
	player:registerEvent("BossArenaOpcode")

	local arena = findArenaAtPosition(player:getPosition())
	if not arena then
		return true
	end

	local round = roundByArenaId[arena.id]
	if round and round.participantGuids[player:getGuid()] then
		return true
	end

	player:teleportTo(player:getTown():getTemplePosition())
	return true
end

loginEvent:register()
