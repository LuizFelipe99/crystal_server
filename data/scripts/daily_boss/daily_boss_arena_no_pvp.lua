local dailyBossConfig = dofile("data/scripts/daily_boss/daily_boss_config.lua")

local arenaFrom = dailyBossConfig.arenaArea.from
local arenaTo = dailyBossConfig.arenaArea.to

local function isInsideDailyBossArena(position)
	return position.x >= arenaFrom.x and position.x <= arenaTo.x
		and position.y >= arenaFrom.y and position.y <= arenaTo.y
		and position.z >= arenaFrom.z and position.z <= arenaTo.z
end

local function isCreatureValue(value)
	return value ~= nil and type(value.isCreature) == "function" and value:isCreature() == true
end

local function resolveControllingPlayer(creature)
	if not isCreatureValue(creature) then
		return nil
	end
	if creature:isPlayer() then
		return creature
	end
	local master = creature:getMaster()
	if master and master:isPlayer() then
		return master
	end
	return nil
end

local dailyBossArenaNoPvp = EventCallback("DailyBossArenaNoPvp")

function dailyBossArenaNoPvp.creatureOnTargetCombat(creature, target)
	if not isCreatureValue(target) then
		return RETURNVALUE_NOERROR
	end

	local attackingPlayer = resolveControllingPlayer(creature)
	local targetPlayer = resolveControllingPlayer(target)
	if not attackingPlayer or not targetPlayer or attackingPlayer:getId() == targetPlayer:getId() then
		return RETURNVALUE_NOERROR
	end
	if not isInsideDailyBossArena(attackingPlayer:getPosition()) and not isInsideDailyBossArena(targetPlayer:getPosition()) then
		return RETURNVALUE_NOERROR
	end
	if target:isPlayer() then
		return RETURNVALUE_YOUMAYNOTATTACKTHISPLAYER
	end
	return RETURNVALUE_YOUMAYNOTATTACKTHISCREATURE
end

dailyBossArenaNoPvp:register()
