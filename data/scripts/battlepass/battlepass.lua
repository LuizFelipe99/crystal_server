local json = dofile("data/libs/dkjson.lua")

local DAILY_UNLOCK_HOUR = 0
local NEXT_DAY_UNLOCK_KEY = "next-day-unlock"
local SEASON_ID_KEY = "season-id"
local PRO_CLAIMS_MIGRATED_KEY = "pro-claims-migrated"
local STORAGE_MIGRATED_KEY = "storage-migrated"
local LEGACY_DAYS_SHARED_WITH_OTHER_SYSTEMS = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true }
local requestThrottle = RequestThrottle.new(300)
local selectedDayByPlayerId = {}

local function battlePassStore(player)
    return player:kv():scoped("battlepass")
end

local function calculateNextUnlockTimestamp()
    local now = os.time()
    local unlockMoment = os.date("*t", now)
    unlockMoment.hour = DAILY_UNLOCK_HOUR
    unlockMoment.min = 0
    unlockMoment.sec = 0
    local unlockTimestamp = os.time(unlockMoment)
    if unlockTimestamp <= now then
        unlockMoment.day = unlockMoment.day + 1
        unlockTimestamp = os.time(unlockMoment)
    end
    return unlockTimestamp
end

local function secondsUntilNextDay(player)
    local unlockTimestamp = battlePassStore(player):get(NEXT_DAY_UNLOCK_KEY) or 0
    return math.max(0, unlockTimestamp - os.time())
end

local function isWaitingForNextDay(player)
    return secondsUntilNextDay(player) > 0
end

local function describeWaitTime(remainingSeconds)
    local hours = math.floor(remainingSeconds / 3600)
    local minutes = math.ceil((remainingSeconds % 3600) / 60)
    if minutes == 60 then
        hours = hours + 1
        minutes = 0
    end
    if hours == 0 then
        return minutes .. "m"
    end
    return hours .. "h " .. minutes .. "m"
end

local function proClaimKey(dayNumber)
    return "pro-claimed-" .. dayNumber
end

local function isProRewardClaimed(player, dayNumber)
    return battlePassStore(player):get(proClaimKey(dayNumber)) == true
end

local function markProRewardClaimed(player, dayNumber)
    battlePassStore(player):set(proClaimKey(dayNumber), true)
end

local function resetSeasonProgress(player)
    local store = battlePassStore(player)
    for dayNumber = 1, BattlePassConfig.season.totalDays do
        store:remove(proClaimKey(dayNumber))
    end
    store:remove(PRO_CLAIMS_MIGRATED_KEY)
    BattlePassProgress.clear(player)
    store:remove(NEXT_DAY_UNLOCK_KEY)
end

local function resolveMigratedDayStatus(player, dayNumber, currentDay)
    if dayNumber < currentDay then
        return BATTLEPASS_STATUS_CLAIMED
    end
    if dayNumber > currentDay or LEGACY_DAYS_SHARED_WITH_OTHER_SYSTEMS[dayNumber] then
        return BATTLEPASS_STATUS_PENDING
    end
    local legacyStatus = player:getStorageValue(BattlePassLegacyStorage.dayStatus(dayNumber))
    if legacyStatus == BATTLEPASS_STATUS_DELIVERED then
        return BATTLEPASS_STATUS_DELIVERED
    end
    return BATTLEPASS_STATUS_PENDING
end

local function releaseLegacyBattlePassStorages(player)
    player:setStorageValue(BattlePassLegacyStorage.currentDay, -1)
    player:setStorageValue(BattlePassLegacyStorage.isVip, -1)
    for dayNumber = 1, BattlePassConfig.season.totalDays do
        if not LEGACY_DAYS_SHARED_WITH_OTHER_SYSTEMS[dayNumber] then
            local legacyStorage = BattlePassLegacyStorage.dayStatus(dayNumber)
            local legacyValue = player:getStorageValue(legacyStorage)
            if legacyValue >= BATTLEPASS_STATUS_PENDING and legacyValue <= BATTLEPASS_STATUS_CLAIMED then
                player:setStorageValue(legacyStorage, -1)
            end
        end
    end
end

local function migrateLegacyStorages(player)
    local store = battlePassStore(player)
    if store:get(STORAGE_MIGRATED_KEY) == true then
        return
    end

    store:set(STORAGE_MIGRATED_KEY, true)
    local legacyCurrentDay = player:getStorageValue(BattlePassLegacyStorage.currentDay)
    if legacyCurrentDay < 1 and player:getStorageValue(BattlePassLegacyStorage.isVip) ~= 1 then
        return
    end

    local currentDay = math.max(1, legacyCurrentDay)
    BattlePassProgress.setCurrentDay(player, currentDay)
    if player:getStorageValue(BattlePassLegacyStorage.isVip) == 1 then
        BattlePassProgress.setProActive(player)
    end
    for dayNumber = 1, BattlePassConfig.season.totalDays do
        BattlePassProgress.setDayStatus(player, dayNumber, resolveMigratedDayStatus(player, dayNumber, currentDay))
    end
    releaseLegacyBattlePassStorages(player)
end

local function ensureCurrentSeason(player)
    local store = battlePassStore(player)
    local currentSeasonId = BattlePassConfig.season.id
    local playerSeasonId = store:get(SEASON_ID_KEY)
    if playerSeasonId == currentSeasonId then
        return
    end

    if playerSeasonId ~= nil then
        resetSeasonProgress(player)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "A new Battle Pass season has started: " .. BattlePassConfig.season.name .. "!")
    end

    store:set(SEASON_ID_KEY, currentSeasonId)
end

local function migrateLegacyProClaims(player)
    local store = battlePassStore(player)
    if store:get(PRO_CLAIMS_MIGRATED_KEY) == true then
        return
    end

    store:set(PRO_CLAIMS_MIGRATED_KEY, true)
    if not BattlePassProgress.isProActive(player) then
        return
    end

    for dayNumber = 1, BattlePassConfig.season.totalDays do
        if BattlePassProgress.getDayStatus(player, dayNumber) >= BATTLEPASS_STATUS_CLAIMED then
            markProRewardClaimed(player, dayNumber)
        end
    end
end

local function completeCurrentDay(player, currentDay)
    BattlePassProgress.setDayStatus(player, currentDay, BATTLEPASS_STATUS_CLAIMED)
    BattlePassProgress.setCurrentDay(player, math.min(currentDay + 1, BattlePassConfig.season.totalDays))
    if currentDay >= BattlePassConfig.season.totalDays then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Day " .. currentDay .. " completed! You finished the battle pass.")
        return
    end

    battlePassStore(player):set(NEXT_DAY_UNLOCK_KEY, calculateNextUnlockTimestamp())
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Day " .. currentDay .. " completed! The next day unlocks tomorrow.")
end

local function mapRewardsToPayload(rewards)
    local payload = {}
    for index, reward in ipairs(rewards) do
        payload[index] = { itemId = reward.itemId, amount = reward.amount, name = reward.label }
    end
    return payload
end

local function grantRewardList(player, rewards)
    if not RewardBackpack.deliver(player, rewards) then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Battle Pass: you had no room, so your reward backpack was sent to your depot inbox.")
    end
end

local function describeRewardList(rewards)
    local labels = {}
    for _, reward in ipairs(rewards) do
        labels[#labels + 1] = reward.label
    end
    return table.concat(labels, ", ")
end

local function resolveRawDayStatus(player, day)
    return BattlePassProgress.getDayStatus(player, day)
end

local function resolveFreeRewardStatus(isCurrentDay, dayStatus, canDeliver)
    if not isCurrentDay then
        return dayStatus >= BATTLEPASS_STATUS_CLAIMED and "Claimed" or "Locked"
    end
    if dayStatus == BATTLEPASS_STATUS_PENDING then
        return canDeliver and "Deliver" or "Locked"
    end
    return "Claimed"
end

local function isProRewardAvailable(dayStatus, proClaimed)
    if proClaimed then
        return false
    end
    return dayStatus == BATTLEPASS_STATUS_DELIVERED or dayStatus >= BATTLEPASS_STATUS_CLAIMED
end

local function resolveProRewardStatus(isVip, dayStatus, proClaimed)
    if not isVip then
        return "Be VIP"
    end
    if proClaimed then
        return "Claimed"
    end
    if isProRewardAvailable(dayStatus, proClaimed) then
        return "Claim"
    end
    return "Locked"
end

local function resolveDayStatusText(isCurrentDay, selectedDay, currentDay, canDeliver, canClaimPro, dayStatus, waitSeconds)
    if canClaimPro then
        return "Claim Pro Reward"
    end
    if not isCurrentDay then
        return selectedDay > currentDay and "Complete previous days first" or "Completed"
    end
    if waitSeconds > 0 and dayStatus == BATTLEPASS_STATUS_PENDING then
        return "Unlocks in " .. describeWaitTime(waitSeconds)
    end
    if canDeliver then
        return "Deliver items"
    end
    if canClaimPro then
        return "Claim Pro Reward"
    end
    if dayStatus == BATTLEPASS_STATUS_CLAIMED then
        return "Completed"
    end
    return "Collect the required items"
end

local function resolvePrimaryAction(canDeliver, canClaimPro)
    if canClaimPro then
        return "deliverPro"
    end
    if canDeliver then
        return "deliver"
    end
    return nil
end

local function resolveDayLabel(selectedDay, currentDay)
    if selectedDay == currentDay then
        return "DAY " .. selectedDay .. " (CURRENT)"
    end
    if selectedDay < currentDay then
        return "DAY " .. selectedDay .. " (DONE)"
    end
    return "DAY " .. selectedDay .. " (LOCKED)"
end

local function buildDayPreview(player, currentDay, selectedDay, isVip)
    local mission      = BattlePassConfig.missions[selectedDay]
    local isCurrentDay = selectedDay == currentDay

    if not mission then
        return nil
    end

    local dayStatus   = resolveRawDayStatus(player, selectedDay)
    local waitSeconds = secondsUntilNextDay(player)
    local itemCount   = isCurrentDay and player:getItemCount(mission.itemId) or 0
    local canDeliver  = isCurrentDay and dayStatus == BATTLEPASS_STATUS_PENDING and itemCount >= mission.amount and waitSeconds == 0
    local proClaimed  = isProRewardClaimed(player, selectedDay)
    local canClaimPro = isVip and isProRewardAvailable(dayStatus, proClaimed)

    return {
        selectedDayLabel   = resolveDayLabel(selectedDay, currentDay),
        missionItemId      = mission.itemId,
        missionDescription = mission.description,
        missionProgress    = isCurrentDay
            and ("You have: " .. itemCount .. "/" .. mission.amount)
            or  ("Required: " .. mission.amount),
        freeRewards        = mapRewardsToPayload(mission.freeRewards),
        freeRewardStatus   = resolveFreeRewardStatus(isCurrentDay, dayStatus, canDeliver),
        proRewards         = mapRewardsToPayload(mission.proRewards),
        proRewardStatus    = resolveProRewardStatus(isVip, dayStatus, proClaimed),
        dayStatusText      = resolveDayStatusText(isCurrentDay, selectedDay, currentDay, canDeliver, canClaimPro, dayStatus, waitSeconds),
        missionItemCount   = itemCount,
        missionAmount      = mission.amount,
        canDeliver         = canDeliver,
        canClaimPro        = canClaimPro,
        primaryAction      = resolvePrimaryAction(canDeliver, canClaimPro),
    }
end

local function resolveDayCardLabel(player, dayNumber, currentDay, dayStatus, isVip)
    if isVip and dayStatus >= BATTLEPASS_STATUS_CLAIMED and not isProRewardClaimed(player, dayNumber) then
        return "PRO"
    end
    if dayStatus >= BATTLEPASS_STATUS_CLAIMED then
        return "Done"
    end
    return dayNumber == currentDay and "Current" or "-"
end

local function buildDayList(player, currentDay, selectedDay)
    local dayList = {}
    local isVip = BattlePassProgress.isProActive(player)

    for dayNumber = 1, BattlePassConfig.season.totalDays do
        local mission = BattlePassConfig.missions[dayNumber]
        if mission then
            local dayStatus = resolveRawDayStatus(player, dayNumber)
            dayList[#dayList + 1] = {
                number    = dayNumber,
                itemId    = mission.itemId,
                isCurrent = dayNumber == currentDay,
                isDone    = dayStatus >= BATTLEPASS_STATUS_CLAIMED,
                label     = resolveDayCardLabel(player, dayNumber, currentDay, dayStatus, isVip)
            }
        end
    end

    return dayList
end

local function buildPlayerState(player, selectedDay)
    local currentDay = BattlePassProgress.getCurrentDay(player)
    local isVip      = BattlePassProgress.isProActive(player)

    selectedDay = selectedDay or currentDay

    if selectedDay < 1 or selectedDay > BattlePassConfig.season.totalDays then
        selectedDay = currentDay
    end

    local dayPreview = buildDayPreview(player, currentDay, selectedDay, isVip)

    if not dayPreview then
        return nil
    end

    local completedDays = currentDay - 1

    return {
        action             = "data",
        seasonName         = BattlePassConfig.season.name,
        dateRange          = BattlePassConfig.season.startDate .. " - " .. BattlePassConfig.season.endDate,
        currentDay         = currentDay,
        totalDays          = BattlePassConfig.season.totalDays,
        completedMissions  = completedDays,
        totalMissions      = BattlePassConfig.season.totalDays,
        progressPct        = math.floor((completedDays / BattlePassConfig.season.totalDays) * 100),
        freeProgress       = completedDays .. "/" .. BattlePassConfig.season.totalDays,
        proProgress        = completedDays .. "/" .. BattlePassConfig.season.totalDays,
        days               = buildDayList(player, currentDay, selectedDay),
        finalRewardItemId  = BattlePassConfig.finalReward.itemId,
        finalRewardLabel   = BattlePassConfig.finalReward.label,
        dayCounterText     = currentDay .. "/" .. BattlePassConfig.season.totalDays .. " Days",
        isVip              = isVip,
        selectedDay        = selectedDay,
        selectedDayLabel   = dayPreview.selectedDayLabel,
        missionItemId      = dayPreview.missionItemId,
        missionDescription = dayPreview.missionDescription,
        missionProgress    = dayPreview.missionProgress,
        freeRewards        = dayPreview.freeRewards,
        freeRewardStatus   = dayPreview.freeRewardStatus,
        proRewards         = dayPreview.proRewards,
        proRewardStatus    = dayPreview.proRewardStatus,
        dayStatusText      = dayPreview.dayStatusText,
        missionItemCount   = dayPreview.missionItemCount,
        missionAmount      = dayPreview.missionAmount,
        canDeliver         = dayPreview.canDeliver,
        canClaimPro        = dayPreview.canClaimPro,
        primaryAction      = dayPreview.primaryAction,
    }
end

local function sendStateToPlayer(player, selectedDay)
    local state = buildPlayerState(player, selectedDay)
    if not state then
        return
    end
    player:sendExtendedOpcode(BattlePassConfig.opcode, json.encode(state))
end

local function handleRequest(player, selectedDay)
    selectedDayByPlayerId[player:getId()] = tonumber(selectedDay)
    sendStateToPlayer(player, selectedDay)
end

local function handleDeliver(player)
    local currentDay = BattlePassProgress.getCurrentDay(player)
    local mission    = BattlePassConfig.missions[currentDay]
    local isVip      = BattlePassProgress.isProActive(player)

    if not mission then
        return
    end

    local dayStatus = resolveRawDayStatus(player, currentDay)

    if dayStatus ~= BATTLEPASS_STATUS_PENDING then
        return
    end

    if isWaitingForNextDay(player) then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Day " .. currentDay .. " unlocks in " .. describeWaitTime(secondsUntilNextDay(player)) .. ".")
        sendStateToPlayer(player, currentDay)
        return
    end

    if player:getItemCount(mission.itemId) < mission.amount then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You don't have enough items.")
        return
    end

    player:removeItem(mission.itemId, mission.amount)
    grantRewardList(player, mission.freeRewards)
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Free reward granted: " .. describeRewardList(mission.freeRewards))

    if not isVip then
        completeCurrentDay(player, currentDay)
    else
        BattlePassProgress.setDayStatus(player, currentDay, BATTLEPASS_STATUS_DELIVERED)
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You can now claim your Pro reward!")
    end

    sendStateToPlayer(player, currentDay)
end

local function handleClaimPro(player, requestedDay)
    local currentDay = BattlePassProgress.getCurrentDay(player)
    local claimDay   = tonumber(requestedDay) or selectedDayByPlayerId[player:getId()] or currentDay
    local mission    = BattlePassConfig.missions[claimDay]
    local isVip      = BattlePassProgress.isProActive(player)

    if not mission then
        return
    end

    if not isVip then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need VIP to claim Pro rewards.")
        return
    end

    local dayStatus = resolveRawDayStatus(player, claimDay)

    if not isProRewardAvailable(dayStatus, isProRewardClaimed(player, claimDay)) then
        return
    end

    markProRewardClaimed(player, claimDay)
    grantRewardList(player, mission.proRewards)
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Pro reward granted: " .. describeRewardList(mission.proRewards))

    if dayStatus == BATTLEPASS_STATUS_DELIVERED then
        completeCurrentDay(player, claimDay)
    end

    sendStateToPlayer(player, claimDay)
end

local function onExtendedOpcodeReceived(player, opcode, buffer)
    if opcode ~= BattlePassConfig.opcode then
        return true
    end

    local data, _, err = json.decode(buffer)

    if err or not data or not data.action then
        return true
    end

    if requestThrottle:isThrottled(player) then
        return true
    end

    migrateLegacyStorages(player)
    ensureCurrentSeason(player)
    migrateLegacyProClaims(player)

    if data.action == "request" then
        handleRequest(player, data.day)
    elseif data.action == "deliver" then
        handleDeliver(player)
    elseif data.action == "deliverPro" then
        handleClaimPro(player, data.day)
    end

    return true
end

local battlepassOpcodeEvent = CreatureEvent("BattlePassOpcode")
battlepassOpcodeEvent:type("extendedopcode")
battlepassOpcodeEvent:onExtendedOpcode(onExtendedOpcodeReceived)
battlepassOpcodeEvent:register()

local battlepassLoginEvent = CreatureEvent("BattlePassLogin")
battlepassLoginEvent:type("login")

battlepassLoginEvent:onLogin(function(player)
    migrateLegacyStorages(player)
    ensureCurrentSeason(player)
    migrateLegacyProClaims(player)
    player:registerEvent("BattlePassOpcode")
    return true
end)

battlepassLoginEvent:register()