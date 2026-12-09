local json = dofile("data/libs/dkjson.lua")

local BOSS_HEALTH_BAR_OPCODE = 27
local BOSS_HEALTH_EVENT_NAME = "BossHealthBarHealth"
local BOSS_DEATH_EVENT_NAME = "BossHealthBarDeath"
local BROADCAST_DELAY_MS = 150
local VIEW_RANGE_X = 9
local VIEW_RANGE_Y = 7

local pendingBroadcastByMonsterId = {}

local function isBossMonsterType(monsterType)
	if monsterType:isRewardBoss() then
		return true
	end
	return (monsterType:bossRaceId() or 0) > 0
end

local function sendToNearbyPlayers(position, payload)
	local encodedPayload = json.encode(payload)
	for _, spectator in ipairs(Game.getSpectators(position, false, true, VIEW_RANGE_X, VIEW_RANGE_X, VIEW_RANGE_Y, VIEW_RANGE_Y)) do
		spectator:sendExtendedOpcode(BOSS_HEALTH_BAR_OPCODE, encodedPayload)
	end
end

local function broadcastBossHealth(monsterId)
	pendingBroadcastByMonsterId[monsterId] = nil
	local monster = Monster(monsterId)
	if not monster then
		return
	end

	sendToNearbyPlayers(monster:getPosition(), {
		action = "update",
		id = monsterId,
		name = monster:getName(),
		health = monster:getHealth(),
		maxHealth = monster:getMaxHealth(),
	})
end

local function scheduleBroadcast(monsterId)
	if pendingBroadcastByMonsterId[monsterId] then
		return
	end
	pendingBroadcastByMonsterId[monsterId] = true
	addEvent(broadcastBossHealth, BROADCAST_DELAY_MS, monsterId)
end

local bossHealthEvent = CreatureEvent(BOSS_HEALTH_EVENT_NAME)

function bossHealthEvent.onHealthChange(creature, attacker, primaryDamage, primaryType, secondaryDamage, secondaryType, origin)
	scheduleBroadcast(creature:getId())
	return primaryDamage, primaryType, secondaryDamage, secondaryType
end

bossHealthEvent:register()

local bossDeathEvent = CreatureEvent(BOSS_DEATH_EVENT_NAME)

function bossDeathEvent.onDeath(creature)
	local monsterId = creature:getId()
	pendingBroadcastByMonsterId[monsterId] = nil
	sendToNearbyPlayers(creature:getPosition(), { action = "remove", id = monsterId })
	return true
end

bossDeathEvent:register()

local registerBossHealthBar = GlobalEvent("RegisterBossHealthBar")

function registerBossHealthBar.onStartup()
	local registeredCount = 0
	for _, monsterType in pairs(Game.getMonsterTypes()) do
		if isBossMonsterType(monsterType) then
			monsterType:registerEvent(BOSS_HEALTH_EVENT_NAME)
			monsterType:registerEvent(BOSS_DEATH_EVENT_NAME)
			registeredCount = registeredCount + 1
		end
	end
	logger.info("[BossHealthBar] Health bar enabled for {} boss types", registeredCount)
	return true
end

registerBossHealthBar:register()
