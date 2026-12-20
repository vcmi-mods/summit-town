local Base = require("core:battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARK = "SUMMIT_KETTLE_BOMB"
local WIDTH = 17

local function code(hex)
	return hex:getY() * WIDTH + hex:getX()
end

local function blastArea(target)
	local area = {}
	local hexes = target:getHexes()
	for j = 1, hexes:size() do
		local hex = hexes:at(j)
		area[code(hex)] = true
		for _, n in ipairs({
			hex:copyToEast(),
			hex:copyToSouthEast(),
			hex:copyToSouthWest(),
			hex:copyToWest(),
			hex:copyToNorthWest(),
			hex:copyToNorthEast()
		}) do
			if n:isValid() then
				area[code(n)] = true
			end
		end
	end
	return area
end

local function inArea(unit, area)
	local hexes = unit:getHexes()
	for j = 1, hexes:size() do
		if area[code(hexes:at(j))] then return true end
	end
	return false
end

local function clearMarks(server, battle, shooter)
	local id = shooter:unitID() + 1
	for _, u in ipairs(battle:getUnitsIf(function(x) return x:hasBonuses({ type = MARK }) end)) do
		local marks = u:getBonuses({ type = MARK }):filter(function(b) return b:getVal() == id end)
		if marks:size() > 0 then
			server:removeUnitBonuses(battle, u, marks)
		end
	end
end

function Script:onBeforeAttack(server, battle, unit, other, payload)
	if not unit:isAlive() or not other then return end
	clearMarks(server, battle, unit)
	local area = blastArea(other)
	local targetId = other:unitID()
	local shooterId = unit:unitID()
	for _, u in ipairs(battle:getUnitsIf(function(x)
		return x:isAlive() and x:unitID() ~= targetId and x:unitID() ~= shooterId
	end)) do
		if inArea(u, area) then
			server:addUnitBonus(battle, u, {
				type       = MARK,
				val        = shooterId + 1,
				duration   = "N_TURNS",
				turns      = 1,
				hidden     = true,
				sourceType = "OTHER"
			}, false)
		end
	end
end

function Script:onAfterAttack(server, battle, unit)
	clearMarks(server, battle, unit)
end

function Script:onActionFinished(server, battle, unit)
	clearMarks(server, battle, unit)
end

return Script
