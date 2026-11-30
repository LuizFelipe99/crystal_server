local function rewardInquisitionOutfit(player)
	if player:getStorageValue(Storage.Quest.U12_20.GraveDanger.Bosses.InquisitionOutfitReceived) == -1 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Congratulations you received the Hand of the Inquisition Outfit.")
		player:addOutfit(1244, 0)
		player:addOutfit(1243, 0)
		player:setStorageValue(Storage.Quest.U12_20.GraveDanger.Bosses.InquisitionOutfitReceived, 1)
	end
	player:addAchievement("Inquisition's Hand")
end

local KingzelosDeath = CreatureEvent("zelosDeath")

function KingzelosDeath.onPrepareDeath(creature)
	for attackerId in pairs(creature:getDamageMap()) do
		local attackerPlayer = Player(attackerId)
		if attackerPlayer then
			rewardInquisitionOutfit(attackerPlayer)
		end
	end

	return true
end

KingzelosDeath:register()
