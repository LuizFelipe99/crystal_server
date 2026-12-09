local talkaction = TalkAction("/resetboss")

local function isBossType(monsterType)
	return monsterType:isRewardBoss() or (monsterType:bossRaceId() or 0) > 0
end

local function resetAllBossCooldowns(target)
	local currentTime = os.time()
	local visitedRaceIds = {}
	local resetBossNames = {}
	for _, monsterType in pairs(Game.getMonsterTypes()) do
		local raceId = monsterType:raceId()
		if raceId > 0 and not visitedRaceIds[raceId] and isBossType(monsterType) then
			visitedRaceIds[raceId] = true
			local cooldownEndsAt = target:getBossCooldown(monsterType:name())
			if type(cooldownEndsAt) == "number" and cooldownEndsAt > currentTime then
				target:setBossCooldown(monsterType:name(), 0)
				resetBossNames[#resetBossNames + 1] = monsterType:name()
			end
		end
	end
	return resetBossNames
end

local function handleResetAll(player, target)
	local resetBossNames = resetAllBossCooldowns(target)
	if #resetBossNames == 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Player " .. target:getName() .. " has no boss on cooldown.")
		return
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Reset %d boss cooldown(s) for player %s.", #resetBossNames, target:getName()))
	target:sendTextMessage(MESSAGE_EVENT_ADVANCE, "All your boss cooldowns have been reset.")
end

function talkaction.onSay(player, words, param)
	local usage = "Usage: /resetboss <player>,<boss name|all>"
	if not param or param == "" then
		player:sendCancelMessage(usage)
		return false
	end

	local split = param:split(",")
	if #split < 2 then
		player:sendCancelMessage(usage)
		return false
	end

	local targetName = string.trimSpace(split[1])
	local bossName = string.trimSpace(split[2])

	for i = 3, #split do
		bossName = bossName .. ", " .. string.trimSpace(split[i])
	end

	local target = Player(targetName)
	if not target then
		player:sendCancelMessage("Player " .. targetName .. " not found.")
		return true
	end

	if target:isInGhostMode() and target:getGroup():getId() > player:getGroup():getId() then
		player:sendCancelMessage("Player " .. targetName .. " not found.")
		return true
	end

	if bossName:lower() == "all" then
		handleResetAll(player, target)
		return true
	end

	local mType = MonsterType(bossName)
	if not mType then
		player:sendCancelMessage("Boss '" .. bossName .. "' not found. Use the exact monster name.")
		return true
	end

	target:setBossCooldown(bossName, 0)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Reset boss cooldown [" .. bossName .. "] for player " .. target:getName())
	target:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Your cooldown for boss '" .. bossName .. "' has been reset.")

	return true
end

talkaction:separator(" ")
talkaction:groupType("god")
talkaction:register()
