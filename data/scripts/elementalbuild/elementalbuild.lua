local json = dofile("data/libs/dkjson.lua")
dofile("data/scripts/elementalbuild/elementalbuild_config.lua")

local ELEMENTALBUILD_OPCODE = ElementalBuildConfig.opcode
local ELEMENTAL_BUILD_CAP = ElementalBuildConfig.pointsCap
local ELEMENTAL_BUILD_DAMAGE_RATIO = ElementalBuildConfig.damageRatio

local VALID_COMBAT_TYPES = ElementalBuildConfig.validCombatTypes
local requestThrottle = RequestThrottle.new(300)
local missionDetailThrottle = RequestThrottle.new(50)
local itemSearchThrottle = RequestThrottle.new(150)
local ITEM_SEARCH_MINIMUM_LENGTH = 2
local ITEM_SEARCH_MAXIMUM_RESULTS = 20

local function buildElementsPayload()
    local elementsPayload = {}

    for _, element in ipairs(ElementalBuildConfig.elements) do
        elementsPayload[#elementsPayload + 1] = {
            combatType  = element.combatType,
            key         = element.key,
            name        = element.name,
            description = element.description,
        }
    end

    return elementsPayload
end

local function buildInvestedPointsPayload(player)
    local investedPoints = {}

    for combatType in pairs(VALID_COMBAT_TYPES) do
        investedPoints[tostring(combatType)] = player:getElementalBuildPoints(combatType)
    end

    return investedPoints
end

local function applyElementalBonuses(player)
    for combatType in pairs(VALID_COMBAT_TYPES) do
        local points = player:getElementalBuildPoints(combatType)
        player:setElementalDamageBonus(combatType, math.floor(points * ELEMENTAL_BUILD_DAMAGE_RATIO))
    end
end

local function isMissionCompleted(player, missionId)
    return player:getStorageValue(ElementalBuildStorage.missionStatus(missionId)) == ELEMENTALBUILD_MISSION_COMPLETED
end

local function markMissionCompleted(player, missionId)
    player:setStorageValue(ElementalBuildStorage.missionStatus(missionId), ELEMENTALBUILD_MISSION_COMPLETED)
end

local function missionGoldCost(missionId)
    return missionId * ElementalBuildConfig.goldCostPerMission
end

local function playerTotalGold(player)
    return player:getMoney() + player:getBankBalance()
end

local function deliveredItemKey(missionId, itemIndex)
    local cycleKey = ElementalBuildConfig.cycle.year * 100 + ElementalBuildConfig.cycle.month
    return string.format("elementalbuild-delivered-%d-%d-%d", cycleKey, missionId, itemIndex)
end

local function getDeliveredAmount(player, missionId, itemIndex)
    return tonumber(player:kv():get(deliveredItemKey(missionId, itemIndex))) or 0
end

local function setDeliveredAmount(player, missionId, itemIndex, amount)
    player:kv():set(deliveredItemKey(missionId, itemIndex), amount)
end

local function getMissingAmount(player, missionId, itemIndex, item)
    return math.max(0, item.amount - getDeliveredAmount(player, missionId, itemIndex))
end

local function isMissionFullyDelivered(player, missionId, mission)
    for itemIndex, item in ipairs(mission.items) do
        if getMissingAmount(player, missionId, itemIndex, item) > 0 then
            return false
        end
    end
    return true
end

local function countEquippedItems(player, itemId)
    local equippedCount = 0
    for slot = CONST_SLOT_FIRST, CONST_SLOT_LAST do
        local slotItem = player:getSlotItem(slot)
        if slotItem and slotItem:getId() == itemId then
            equippedCount = equippedCount + slotItem:getCount()
        end
    end
    return equippedCount
end

local function countDeliverableItems(player, itemId)
    return math.max(0, player:getItemCount(itemId) - countEquippedItems(player, itemId))
end

local function deliverAvailableItems(player, missionId, mission)
    local deliveredSomething = false
    for itemIndex, item in ipairs(mission.items) do
        local deliverableAmount = math.min(countDeliverableItems(player, item.itemId), getMissingAmount(player, missionId, itemIndex, item))
        if deliverableAmount > 0 and player:removeItem(item.itemId, deliverableAmount, -1, true) then
            setDeliveredAmount(player, missionId, itemIndex, getDeliveredAmount(player, missionId, itemIndex) + deliverableAmount)
            deliveredSomething = true
        end
    end
    return deliveredSomething
end

local function buildMissionItemsPayload(player, mission, missionId)
    local completed = isMissionCompleted(player, missionId)
    local itemsPayload = {}

    for itemIndex, item in ipairs(mission.items) do
        local deliveredAmount = completed and item.amount or math.min(getDeliveredAmount(player, missionId, itemIndex), item.amount)
        local availableAmount = completed and 0 or math.min(countDeliverableItems(player, item.itemId), item.amount - deliveredAmount)
        itemsPayload[#itemsPayload + 1] = {
            clientId  = item.clientId,
            name      = item.name,
            progress  = deliveredAmount,
            available = availableAmount,
            total     = item.amount,
        }
    end

    local goldCost = missionGoldCost(missionId)
    itemsPayload[#itemsPayload + 1] = {
        clientId = ElementalBuildConfig.goldDisplayClientId,
        name     = "Gold (backpack + bank)",
        progress = completed and goldCost or math.min(playerTotalGold(player), goldCost),
        total    = goldCost,
        isGold   = true,
    }

    return itemsPayload
end

local function buildCurrentMissionId(player)
    for missionId, _ in ipairs(ElementalBuildConfig.missions) do
        if not isMissionCompleted(player, missionId) then
            return missionId
        end
    end
    return nil
end

local function countDeliveredMissionItems(player, missionId, mission)
    local deliveredCount = 0
    for itemIndex, item in ipairs(mission.items) do
        if getMissingAmount(player, missionId, itemIndex, item) == 0 then
            deliveredCount = deliveredCount + 1
        end
    end
    if playerTotalGold(player) >= missionGoldCost(missionId) then
        deliveredCount = deliveredCount + 1
    end
    return deliveredCount
end

local function buildMissionSummary(player, missionId, currentMissionId)
    local mission = ElementalBuildConfig.missions[missionId]
    local completed = isMissionCompleted(player, missionId)
    local isCurrent = missionId == currentMissionId
    local summary = {
        id        = missionId,
        name      = mission.name,
        itemCount = #mission.items + 1,
        completed = completed,
        isCurrent = isCurrent,
        isLocked  = not completed and not isCurrent,
    }

    if not completed then
        summary.deliveredCount = countDeliveredMissionItems(player, missionId, mission)
    end
    return summary
end

local function buildMissionListPayload(player)
    local missionList    = {}
    local completedCount = 0
    local currentMissionId = buildCurrentMissionId(player)

    for missionId in ipairs(ElementalBuildConfig.missions) do
        local summary = buildMissionSummary(player, missionId, currentMissionId)
        if summary.completed then
            completedCount = completedCount + 1
        end
        missionList[#missionList + 1] = summary
    end

    return missionList, completedCount
end

local MAX_DROP_SOURCES_PER_ITEM = 4
local MAX_CATALOG_SOURCES_PER_ITEM = 8
local LOOT_CHANCE_SCALE = 1000
local cachedDropSources = nil
local cachedRankedSourcesByItemId = nil
local cachedTeleportMonsterNames = nil
local cachedItemCatalog = nil

local function collectMissionItemIds()
    local missionItemIds = {}
    for _, mission in ipairs(ElementalBuildConfig.missions) do
        for _, item in ipairs(mission.items) do
            missionItemIds[item.itemId] = true
        end
    end
    return missionItemIds
end

local function isRegularCreature(monsterType)
    if monsterType:raceId() == 0 then
        return false
    end
    if monsterType:isRewardBoss() then
        return false
    end
    if monsterType:bossRace() ~= nil then
        return false
    end
    return monsterType:bossRaceId() == 0
end

local function isInsideHub(position, hub)
    return position.z == hub.fromPosition.z
        and position.x >= hub.fromPosition.x and position.x <= hub.toPosition.x
        and position.y >= hub.fromPosition.y and position.y <= hub.toPosition.y
end

local function collectHubDestinations(hub)
    local destinations = {}
    local seenDestinations = {}
    for x = hub.fromPosition.x, hub.toPosition.x do
        for y = hub.fromPosition.y, hub.toPosition.y do
            local tile = Tile(Position(x, y, hub.fromPosition.z))
            for _, tileItem in ipairs(tile and tile:getItems() or {}) do
                local destination = tileItem.getDestination and tileItem:getDestination()
                if destination and destination.x > 0 and not isInsideHub(destination, hub) then
                    local destinationKey = destination.x .. ":" .. destination.y .. ":" .. destination.z
                    if not seenDestinations[destinationKey] then
                        seenDestinations[destinationKey] = true
                        destinations[#destinations + 1] = destination
                    end
                end
            end
        end
    end
    return destinations
end

local function buildTeleportMonsterNames()
    if cachedTeleportMonsterNames then
        return cachedTeleportMonsterNames
    end

    cachedTeleportMonsterNames = {}
    local hub = ElementalBuildConfig.teleportHub
    if not hub then
        return cachedTeleportMonsterNames
    end

    local destinations = collectHubDestinations(hub)
    for _, destination in ipairs(destinations) do
        local nearbyCreatures = Game.getSpectators(destination, true, false, hub.huntRadius, hub.huntRadius, hub.huntRadius, hub.huntRadius)
        for _, creature in ipairs(nearbyCreatures) do
            if creature:isMonster() and not creature:getMaster() then
                cachedTeleportMonsterNames[creature:getName():lower()] = true
            end
        end
    end

    local reachableCount = 0
    for _ in pairs(cachedTeleportMonsterNames) do
        reachableCount = reachableCount + 1
    end
    logger.info("[ElementalBuild] {} hunt teleports found, {} monster types reachable by teleport", #destinations, reachableCount)
    return cachedTeleportMonsterNames
end

local function hasHuntTeleport(monsterName)
    return buildTeleportMonsterNames()[monsterName:lower()] == true
end

local function registerLootChances(lootList, missionItemIds, monsterName, sourcesByItemId)
    for _, lootEntry in ipairs(lootList) do
        if missionItemIds[lootEntry.itemId] and lootEntry.chance > 0 then
            local itemSources = sourcesByItemId[lootEntry.itemId] or {}
            local previousChance = itemSources[monsterName] or 0
            itemSources[monsterName] = math.max(previousChance, lootEntry.chance)
            sourcesByItemId[lootEntry.itemId] = itemSources
        end
        registerLootChances(lootEntry.childLoot or {}, missionItemIds, monsterName, sourcesByItemId)
    end
end

local function formatLootChance(chance)
    local percent = string.format("%.2f", chance / LOOT_CHANCE_SCALE):gsub("0+$", ""):gsub("%.$", "")
    return percent .. "%"
end

local function rankDropSources(itemSources)
    local rankedSources = {}
    for monsterName, chance in pairs(itemSources) do
        rankedSources[#rankedSources + 1] = { name = monsterName, chance = chance, teleport = hasHuntTeleport(monsterName) }
    end
    table.sort(rankedSources, function(left, right)
        if left.teleport ~= right.teleport then
            return left.teleport
        end
        if left.chance == right.chance then
            return left.name < right.name
        end
        return left.chance > right.chance
    end)
    return rankedSources
end

local function formatDropSources(rankedSources)
    local formattedSources = {}
    for index = 1, math.min(MAX_DROP_SOURCES_PER_ITEM, #rankedSources) do
        local source = rankedSources[index]
        local teleportSuffix = source.teleport and " - teleport" or ""
        formattedSources[index] = source.name .. " (" .. formatLootChance(source.chance) .. ")" .. teleportSuffix
    end
    return formattedSources
end

local function buildCatalogSources(rankedSources)
    local catalogSources = {}
    for index = 1, math.min(MAX_CATALOG_SOURCES_PER_ITEM, #(rankedSources or {})) do
        local source = rankedSources[index]
        catalogSources[index] = { name = source.name, chance = formatLootChance(source.chance), teleport = source.teleport }
    end
    return catalogSources
end

local function buildDropSources()
    if cachedDropSources then
        return cachedDropSources
    end

    local missionItemIds = collectMissionItemIds()
    local sourcesByItemId = {}
    for _, monsterType in pairs(Game.getMonsterTypes()) do
        if isRegularCreature(monsterType) then
            registerLootChances(monsterType:getLoot() or {}, missionItemIds, monsterType:name(), sourcesByItemId)
        end
    end

    cachedDropSources = {}
    cachedRankedSourcesByItemId = {}
    for itemId, itemSources in pairs(sourcesByItemId) do
        local rankedSources = rankDropSources(itemSources)
        cachedRankedSourcesByItemId[itemId] = rankedSources
        cachedDropSources[tostring(itemId)] = formatDropSources(rankedSources)
    end
    return cachedDropSources
end

local function buildItemCatalog()
    if cachedItemCatalog then
        return cachedItemCatalog
    end

    buildDropSources()
    cachedItemCatalog = {}
    for missionId, mission in ipairs(ElementalBuildConfig.missions) do
        for _, item in ipairs(mission.items) do
            cachedItemCatalog[#cachedItemCatalog + 1] = {
                itemId = item.itemId,
                clientId = item.clientId,
                name = item.name,
                missionId = missionId,
                missionName = mission.name,
                sources = buildCatalogSources(cachedRankedSourcesByItemId[item.itemId]),
            }
        end
    end
    return cachedItemCatalog
end

local function catalogEntryMatches(catalogEntry, searchText)
    if catalogEntry.name:lower():find(searchText, 1, true) then
        return true
    end

    for _, source in ipairs(catalogEntry.sources) do
        if source.name:lower():find(searchText, 1, true) then
            return true
        end
    end
    return false
end

local function sendItemSearchResults(player, rawQuery)
    local query = tostring(rawQuery or "")
    local searchText = query:lower():gsub("^%s+", ""):gsub("%s+$", "")
    local matchingItems = {}

    if #searchText >= ITEM_SEARCH_MINIMUM_LENGTH then
        for _, catalogEntry in ipairs(buildItemCatalog()) do
            if #matchingItems >= ITEM_SEARCH_MAXIMUM_RESULTS then
                break
            end
            if catalogEntryMatches(catalogEntry, searchText) then
                matchingItems[#matchingItems + 1] = catalogEntry
            end
        end
    end

    player:sendExtendedOpcode(ELEMENTALBUILD_OPCODE, json.encode({
        action = "itemSearch",
        query = query,
        items = matchingItems,
    }))
end

local function sendFullState(player)
    local missionList, completedCount = buildMissionListPayload(player)

    player:sendExtendedOpcode(ELEMENTALBUILD_OPCODE, json.encode({
        action          = "data",
        pointsCap       = ELEMENTAL_BUILD_CAP,
        damageRatio     = ELEMENTAL_BUILD_DAMAGE_RATIO,
        elements        = buildElementsPayload(),
        availablePoints = player:getElementalBuildAvailablePoints(),
        investedPoints  = buildInvestedPointsPayload(player),
        missions        = missionList,
        completedCount  = completedCount,
        totalCount      = #ElementalBuildConfig.missions,
    }))
end

local function buildMissionDropSources(mission)
    local allDropSources = buildDropSources()
    local missionDropSources = {}
    for _, item in ipairs(mission.items) do
        local itemKey = tostring(item.clientId)
        missionDropSources[itemKey] = allDropSources[tostring(item.itemId)]
    end
    return missionDropSources
end

local function sendMissionDetail(player, missionId)
    local mission = ElementalBuildConfig.missions[missionId]
    if not mission then
        return
    end

    local detail = buildMissionSummary(player, missionId, buildCurrentMissionId(player))
    detail.description = mission.description
    detail.points = mission.points
    detail.items = buildMissionItemsPayload(player, mission, missionId)

    player:sendExtendedOpcode(ELEMENTALBUILD_OPCODE, json.encode({
        action      = "missionDetail",
        mission     = detail,
        dropSources = buildMissionDropSources(mission),
    }))
end

local function sendInvestResult(player, success)
    player:sendExtendedOpcode(ELEMENTALBUILD_OPCODE, json.encode({
        action          = "investResult",
        success         = success,
        availablePoints = player:getElementalBuildAvailablePoints(),
        investedPoints  = buildInvestedPointsPayload(player),
    }))
end

local function sendMissionResult(player, success, missionId)
    local missionList, completedCount = buildMissionListPayload(player)

    player:sendExtendedOpcode(ELEMENTALBUILD_OPCODE, json.encode({
        action          = "missionResult",
        success         = success,
        missionId       = missionId,
        missions        = missionList,
        completedCount  = completedCount,
        totalCount      = #ElementalBuildConfig.missions,
        availablePoints = player:getElementalBuildAvailablePoints(),
    }))
end

local function handleRequest(player)
    sendFullState(player)
end

local function validateInvestPayload(player, pointsPayload)
    if type(pointsPayload) ~= "table" then
        return false
    end

    local totalPoints = 0

    for combatTypeStr, points in pairs(pointsPayload) do
        local combatType = tonumber(combatTypeStr)

        if not combatType or not VALID_COMBAT_TYPES[combatType] then
            return false
        end

        if type(points) ~= "number" or points < 0 or points > ELEMENTAL_BUILD_CAP then
            return false
        end

        totalPoints = totalPoints + points
    end

    if totalPoints > player:getElementalBuildAvailablePoints() then
        return false
    end

    return true
end

local function handleInvest(player, pointsPayload)
    if not validateInvestPayload(player, pointsPayload) then
        sendInvestResult(player, false)
        return
    end

    for combatType in pairs(VALID_COMBAT_TYPES) do
        player:setElementalBuildPoints(combatType, 0)
    end

    for combatTypeStr, points in pairs(pointsPayload) do
        player:setElementalBuildPoints(tonumber(combatTypeStr), points)
    end

    applyElementalBonuses(player)
    sendInvestResult(player, true)
end

local function findOpenMission(player, missionId)
    local mission = ElementalBuildConfig.missions[missionId]
    if not mission or isMissionCompleted(player, missionId) then
        return nil
    end
    return mission
end

local function handleDeliverItems(player, missionId)
    local mission = findOpenMission(player, missionId)
    if not mission then
        sendMissionResult(player, false, missionId)
        return
    end

    if not deliverAvailableItems(player, missionId, mission) then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You have no missing mission items to deliver. Equipped items are not delivered.")
        sendMissionResult(player, false, missionId)
        sendMissionDetail(player, missionId)
        return
    end

    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Items delivered to the mission.")
    sendMissionResult(player, true, missionId)
    sendMissionDetail(player, missionId)
end

local function handleDeliver(player, missionId)
    local mission = findOpenMission(player, missionId)
    if not mission then
        sendMissionResult(player, false, missionId)
        return
    end

    local currentMissionId = buildCurrentMissionId(player)
    if currentMissionId ~= missionId then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You must complete mission " .. currentMissionId .. " first to claim this mission's points.")
        sendMissionResult(player, false, missionId)
        return
    end

    deliverAvailableItems(player, missionId, mission)
    if not isMissionFullyDelivered(player, missionId, mission) then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You still need to deliver some mission items.")
        sendMissionResult(player, false, missionId)
        sendMissionDetail(player, missionId)
        return
    end

    local goldCost = missionGoldCost(missionId)
    if playerTotalGold(player) < goldCost then
        player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need " .. FormatNumber(goldCost) .. " gold (backpack + bank) to complete this mission.")
        sendMissionResult(player, false, missionId)
        return
    end

    if not player:removeMoneyBank(goldCost) then
        sendMissionResult(player, false, missionId)
        return
    end

    player:setElementalBuildAvailablePoints(player:getElementalBuildAvailablePoints() + mission.points)
    markMissionCompleted(player, missionId)
    player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Mission completed! You earned " .. mission.points .. " elemental build points.")
    sendMissionResult(player, true, missionId)
end

local elementalBuildEvent = CreatureEvent("ElementalBuildOpcode")
elementalBuildEvent:type("extendedopcode")

elementalBuildEvent:onExtendedOpcode(function(player, opcode, buffer)
    if opcode ~= ELEMENTALBUILD_OPCODE then
        return true
    end

    local data, _, err = json.decode(buffer)

    if err or not data or not data.action then
        return true
    end

    if data.action == "itemSearch" then
        if not itemSearchThrottle:isThrottled(player) then
            sendItemSearchResults(player, data.query)
        end
        return true
    end

    if data.action == "missionDetail" then
        if not missionDetailThrottle:isThrottled(player) then
            sendMissionDetail(player, tonumber(data.missionId))
        end
        return true
    end

    if requestThrottle:isThrottled(player) then
        return true
    end

    if data.action == "request" then
        handleRequest(player)
    elseif data.action == "invest" then
        handleInvest(player, data.points)
    elseif data.action == "deliver" then
        handleDeliver(player, tonumber(data.missionId))
    elseif data.action == "deliverItems" then
        handleDeliverItems(player, tonumber(data.missionId))
    end

    return true
end)

elementalBuildEvent:register()

local elementalBuildLoginEvent = CreatureEvent("ElementalBuildLogin")
elementalBuildLoginEvent:type("login")

elementalBuildLoginEvent:onLogin(function(player)
    player:registerEvent("ElementalBuildOpcode")
    return true
end)

elementalBuildLoginEvent:register()