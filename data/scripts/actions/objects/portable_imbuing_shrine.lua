local PORTABLE_IMBUING_SHRINE_ITEM_ID = 60145

local portableImbuingShrine = Action()

function portableImbuingShrine.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	player:openImbuementWindow()
	return true
end

portableImbuingShrine:id(PORTABLE_IMBUING_SHRINE_ITEM_ID)
portableImbuingShrine:register()
