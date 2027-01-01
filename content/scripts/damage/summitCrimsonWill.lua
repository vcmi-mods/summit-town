local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARK = "SUMMIT_CRIMSON_WILL"
local CAP = 20

function Script:getCrimsonWillFactor(info)
	if info.shooting then return 0 end
	local value = self:getBonusValueOfType(info.attacker, info.attackerBonuses, MARK)
	if value <= 0 then return 0 end

	local side = info.attacker:getSide()
	local own, enemy = 0, 0
	local units = info.battle:getUnitsIf(function(unit)
		return unit:isAlive() and not unit:isTurret()
	end)
	for _, unit in ipairs(units) do
		if unit:getSide() == side then
			own = own + unit:getAvailableHealth()
		else
			enemy = enemy + unit:getAvailableHealth()
		end
	end
	if own >= enemy then return 0 end

	return math.min(value, CAP) / 100
end

Script:declareBonus(MARK)
Script:addDamageFactor("getCrimsonWillFactor")

return Script
