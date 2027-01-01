local Base = require("core:spells/spellEffect")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function targetUnit(battle, target)
	for _, dest in ipairs(target) do
		if dest.unit then return dest.unit end
		if dest.hex and dest.hex:isValid() then
			local u = battle:getUnitByPos(dest.hex, true)
			if u ~= nil then return u end
		end
	end
	return nil
end

function Script:apply(mechanics, server, target)
	local battle = mechanics:getBattle()
	local unit = targetUnit(battle, target)
	if unit == nil or not unit:isAlive() then return end
	local caster = mechanics:getUnitCaster()
	if caster == nil then return end

	local spellKey = mechanics:getSpell():getJsonKey()
	local old = unit:getBonuses({}):filter(function(b) return b:getStacking() == spellKey end)
	if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
	server:addUnitBonus(battle, unit, {
		type = "BIND_EFFECT",
		val = 0,
		addInfo = caster:unitID(),
		duration = "PERMANENT",
		sourceType = "SPELL_EFFECT",
		sourceID = spellKey,
		sourceSecondaryID = mechanics:getEffectLevel(),
		stacking = spellKey
	}, false)
end

return Script
