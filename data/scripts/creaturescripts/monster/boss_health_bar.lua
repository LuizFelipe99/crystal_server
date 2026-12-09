local json = dofile("data/libs/dkjson.lua")

local BOSS_HEALTH_BAR_OPCODE = 27
local BOSS_HEALTH_EVENT_NAME = "BossHealthBarHealth"
local BOSS_DEATH_EVENT_NAME = "BossHealthBarDeath"
local BROADCAST_DELAY_MS = 150
local VIEW_RANGE_X = 9
local VIEW_RANGE_Y = 7

local RESISTANCE_ELEMENTS = {
	{ combatType = COMBAT_PHYSICALDAMAGE, name = "physical" },
	{ combatType = COMBAT_FIREDAMAGE, name = "fire" },
	{ combatType = COMBAT_ICEDAMAGE, name = "ice" },
	{ combatType = COMBAT_EARTHDAMAGE, name = "earth" },
	{ combatType = COMBAT_ENERGYDAMAGE, name = "energy" },
	{ combatType = COMBAT_HOLYDAMAGE, name = "holy" },
	{ combatType = COMBAT_DEATHDAMAGE, name = "death" },
}

local pendingBroadcastByMonsterId = {}
local resistancesByMonsterTypeName = {}

local function describeResistances(monsterType)
	local typeName = monsterType:name()
	local cachedResistances = resistancesByMonsterTypeName[typeName]
	if cachedResistances then
		return cachedResistances
	end

	local percentByCombatType = monsterType:getElementList() or {}
	local resistances = {}
	for _, element in ipairs(RESISTANCE_ELEMENTS) do
		local percent = percentByCombatType[element.combatType] or 0
		if percent > 0 then
			resistances[#resistances + 1] = { element = element.name, percent = percent }
		end
	end
	resistancesByMonsterTypeName[typeName] = resistances
	return resistances
end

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
		resistances = describeResistances(monster:getType()),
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
