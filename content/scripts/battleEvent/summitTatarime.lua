local Base = require("core:battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SPELL = "core:curse"
local LOG = "summit-town.battleLog.tatarime"
local LEVEL = 1
local DURATION = 3
local ANIMATION = "C04SPW0"
local SOUND = "CURSE"

local function resists(server, target)
	local chance = target:getBonusesValue({ type = "MAGIC_RESISTANCE" })
	if chance <= 0 then return false end
	return server:rngInt(1, 100) <= chance
end

local function curseState(target, key)
	local effects = target:getBonuses({ sourceType = ENUM.BonusSource.spellEffect })
	local count, turns = 0, 0
	for i = 1, effects:size() do
		local b = effects:getBonus(i)
		local source = LIBRARY:getSpellByName(b:getSourceID())
		if source ~= nil and source:getJsonKey() == key then
			count = count + 1
			local t = b:getTurnsRemain()
			if t > turns then turns = t end
		end
	end
	return count, turns
end

function Script:onAfterAttacked(server, battle, unit, other, payload)
	if unit:isClone() then return end
	if not other or not other:isAlive() then return end
	if not battle:isHostile(unit, other) then return end
	if self:ownEntry(unit, payload) == nil then return end

	local spell = LIBRARY:getSpellByName(SPELL)
	if spell == nil then return end

	local dead = not unit:isAlive()
	local key = spell:getJsonKey()
	local beforeCount, beforeTurns = curseState(other, key)

	if not dead then
		if not server:rollAbility(battle, unit, self.val or 0) then return end
		server:castSpell(battle, unit, spell, { other }, LEVEL)
	else
		if server:rngInt(1, 100) > (self.val or 0) then return end
		if resists(server, other) then return end
		server:applySpellEffects(battle, unit, spell, { other }, LEVEL, DURATION, false)
	end

	local afterCount, afterTurns = curseState(other, key)
	if afterCount == 0 then return end
	if beforeCount > 0 and afterTurns <= beforeTurns then return end

	if dead then
		server:showBattleAnimation(battle, { { unit = other } }, ANIMATION, SOUND, 1.0, true)
	end

	server:appendLog(battle, {
		append = { LOG },
		replaceStrings = {
			unit:getCreature():getNameTextID(unit:getCount()),
			other:getCreature():getNameTextID(other:getCount())
		}
	})
end

return Script
