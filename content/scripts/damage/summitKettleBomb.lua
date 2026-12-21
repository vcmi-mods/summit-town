local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARK = "SUMMIT_KETTLE_BOMB"

function Script:getKettleBombFactor(info)
	if not info.shooting then return 0 end
	if not self:hasBonusOfType(info.defenderBonuses, MARK) then return 0 end
	local id = info.attacker:unitID() + 1
	local marks = info.defender:getBonuses({ type = MARK }):filter(function(b) return b:getVal() == id end)
	if marks:size() == 0 then return 0 end
	return -0.5
end

Script:declareBonus(MARK)
Script:addDamageFactor("getKettleBombFactor")

return Script
