local Base = require("core:battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local NOT_ECHOED = { "resurrection", "animateDead", "sacrifice", "clone", "teleport", "hypnotize", "berserk" }

local ECHO_ANIMATION = "summit/spells/hibiki_echo"
local ECHO_OPACITY = 0.75

local function keyIs(key, name)
	return key == name or key == "core:" .. name
end

local function excluded(spell)
	local key = spell:getJsonKey()
	for _, name in ipairs(NOT_ECHOED) do
		if keyIs(key, name) then return true end
	end
	return false
end

local function casterLevel(unit, spell)
	local schools = spell:getSchools()
	local skills = unit:getBonuses({ type = "MAGIC_SCHOOL_SKILL" }):filter(function(b)
		local sub = b:getSubtype()
		if sub == "any" then return true end
		local school = LIBRARY:getSpellSchoolByName(sub)
		for _, s in ipairs(schools) do
			if school == s then return true end
		end
		return false
	end)
	local level = 0
	for i = 1, skills:size() do
		level = math.max(level, skills:getBonus(i):getVal() or 0)
	end
	return math.min(level, 3)
end

local function hexDistance(a, b)
	local y1, y2 = a:getY(), b:getY()
	local x1 = a:getX() + math.floor(y1 / 2)
	local x2 = b:getX() + math.floor(y2 / 2)
	local dx, dy = x2 - x1, y2 - y1
	if (dx >= 0 and dy >= 0) or (dx < 0 and dy < 0) then
		return math.max(math.abs(dx), math.abs(dy))
	end
	return math.abs(dx) + math.abs(dy)
end

local function unitsDistance(a, b)
	local best = 999
	local ha, hb = a:getHexes(), b:getHexes()
	for i = 1, ha:size() do
		for j = 1, hb:size() do
			best = math.min(best, hexDistance(ha:at(i), hb:at(j)))
		end
	end
	return best
end

local function remainingTurns(unit, spell)
	local key = spell:getJsonKey()
	local turns = nil
	local effects = unit:getBonuses({ sourceType = ENUM.BonusSource.spellEffect })
	for i = 1, effects:size() do
		local b = effects:getBonus(i)
		local source = LIBRARY:getSpellByName(b:getSourceID())
		if source ~= nil and source:getJsonKey() == key then
			turns = math.max(turns or 0, b:getTurnsRemain() or 0)
		end
	end
	return turns
end

local function candidates(battle, unit, side, adjacentOnly)
	local list = {}
	local best = nil
	for _, u in ipairs(battle:getUnitsIf(function(u)
		return u:isAlive() and u:unitID() ~= unit:unitID() and u:getSide() == side
			and not u:isTurret() and u:isValidTarget(false)
	end)) do
		local d = unitsDistance(unit, u)
		if adjacentOnly then
			if d == 1 then list[#list + 1] = u end
		elseif best == nil or d < best then
			best = d
			list = { u }
		elseif d == best then
			list[#list + 1] = u
		end
	end
	return list
end

local function echoCaster(battle, unit)
	local fallback = nil
	for _, u in ipairs(battle:getUnitsIf(function(u)
		return u:isAlive() and battle:isHostile(unit, u)
	end)) do
		if not u:isTurret() then return u end
		fallback = fallback or u
	end
	return fallback
end

local function resists(server, target)
	local chance = target:getBonusesValue({ type = "MAGIC_RESISTANCE" })
	if chance <= 0 then return false end
	return server:rngInt(1, 100) <= chance
end

local function echo(server, battle, caster, spell, target, level, duration)
	server:showBattleAnimation(battle, { { unit = target, hex = target:getPosition() } }, ECHO_ANIMATION, "", ECHO_OPACITY, true)
	server:applySpellEffects(battle, caster, spell, { target }, level, duration, false)
end

function Script:echoAlly(server, battle, unit, spell)
	if not spell:isPositive() then return end
	local allies = candidates(battle, unit, unit:getSide(), false)
	if #allies == 0 then return end
	local target = allies[server:rngInt(1, #allies)]
	local level = math.max(casterLevel(unit, spell) - 1, 0)
	local duration = remainingTurns(unit, spell) or 1
	echo(server, battle, unit, spell, target, level, math.max(duration, 1))
end

function Script:echoFoe(server, battle, unit, spell)
	if not spell:isNegative() or spell:isDamage() then return end
	local duration = remainingTurns(unit, spell)
	if duration == nil or duration <= 0 then return end
	local caster = echoCaster(battle, unit)
	if caster == nil then return end
	local foes = candidates(battle, unit, unit:getSide(), true)
	if #foes == 0 then return end
	local target = foes[server:rngInt(1, #foes)]
	if resists(server, target) then return end
	local level = math.max(casterLevel(caster, spell) - 1, 0)
	echo(server, battle, caster, spell, target, level, duration)
end

function Script:onSpellHit(server, battle, unit, other, payload)
	if other ~= nil then return end
	if not unit:isAlive() then return end
	if #(payload.targets or {}) ~= 1 then return end
	local spell = payload.spell
	if spell == nil or excluded(spell) then return end
	if self.foe then
		self:echoFoe(server, battle, unit, spell)
	else
		self:echoAlly(server, battle, unit, spell)
	end
end

return Script
