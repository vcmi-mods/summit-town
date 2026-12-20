local Base = require("core:battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARK = "SUMMIT_MOUNTAIN_GALE"
local TAG = "summitMountainGale"
local FROM = "summitMountainGaleFrom"
local WIDTH = 17
local SLOT = 256
local LOG = "summit-town.battleLog.mountainGale"
local DIRECTIONS = 6
local ANIMATION_RIGHT = "summit/effects/mountainGale_r"
local ANIMATION_LEFT = "summit/effects/mountainGale_l"
local SOUND = "TAILWIND"
local OPACITY = 0.85

local function around(hex)
	return {
		hex:copyToEast(),
		hex:copyToSouthEast(),
		hex:copyToSouthWest(),
		hex:copyToWest(),
		hex:copyToNorthWest(),
		hex:copyToNorthEast()
	}
end

local function same(a, b)
	return a:getX() == b:getX() and a:getY() == b:getY()
end

local function code(hex)
	return hex:getY() * WIDTH + hex:getX() + 1
end

local function fromMarks(unit)
	return unit:getBonuses({ type = MARK }):filter(function(b)
		return b:getStacking() == FROM
	end)
end

local function returnsTo(unit, hex)
	local marks = fromMarks(unit)
	if marks:size() == 0 then return false end
	local v = marks:getBonus(1):getVal()
	local c = code(hex)
	while v > 0 do
		if v % SLOT == c then return true end
		v = math.floor(v / SLOT)
	end
	return false
end

local function pushDirection(attacker, target)
	local hexes = attacker:getHexes()
	for i, n in ipairs(around(target:getPosition())) do
		if n:isValid() then
			for j = 1, hexes:size() do
				if same(n, hexes:at(j)) then
					return (i + 2) % DIRECTIONS + 1
				end
			end
		end
	end
	return nil
end

local function pushable(target)
	if not target:isAlive() then return false end
	if target:isTurret() or target:isCommander() or target:isInvincible() then return false end
	if not target:canMove() then return false end
	if target:hasBonuses({ type = "SIEGE_WEAPON" }) then return false end
	if target:creatureLevel() >= 7 then return false end
	if target:getCreature():isDoubleWide() then return false end
	return true
end

local function destination(battle, target, direction)
	local hex = around(target:getPosition())[direction]
	if not hex:isValid() or not hex:isAvailable() then return nil end
	if battle:getUnitByPos(hex, true) ~= nil then return nil end
	if #battle:getObstaclesOnPos(hex, false) > 0 then return nil end
	if not battle:isAccessibleForUnit(target, hex) then return nil end
	return hex
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if payload.ranged or payload.isCounter then return end
	if (payload.attackIndex or 0) ~= 0 then return end
	if unit:isClone() or not unit:isAlive() then return end
	if unit:hasBonuses({ type = "ADDITIONAL_ATTACK" }) then return end
	if not other or not battle:isHostile(unit, other) then return end
	if not pushable(other) then return end

	local direction = pushDirection(unit, other)
	if direction == nil then return end
	local hex = destination(battle, other, direction)
	if hex == nil then return end
	if returnsTo(unit, hex) then return end
	if not server:rollAbility(battle, unit, self.val or 0) then return end

	server:addUnitBonus(battle, other, {
		type       = "NO_RETALIATION",
		val        = 0,
		duration   = "N_TURNS",
		turns      = 1,
		hidden     = true,
		sourceType = "OTHER",
		stacking   = TAG
	}, false)
	server:addUnitBonus(battle, other, {
		type       = MARK,
		val        = 1,
		duration   = "N_TURNS",
		turns      = 1,
		hidden     = true,
		sourceType = "OTHER",
		stacking   = TAG
	}, false)

	server:moveUnit(battle, other, hex, true)
	local animation = (direction == 1 or direction == 2 or direction == 6) and ANIMATION_RIGHT or ANIMATION_LEFT
	server:showBattleAnimation(battle, { { unit = other, hex = other:getPosition() } }, animation, SOUND, OPACITY, true)
	server:appendLog(battle, {
		append = { LOG },
		replaceStrings = {
			unit:getCreature():getNameTextID(unit:getCount()),
			other:getCreature():getNameTextID(other:getCount())
		}
	})
end

function Script:onBeforeMove(server, battle, unit)
	if unit:isClone() or not unit:isAlive() then return end
	local old = fromMarks(unit)
	if old:size() > 0 then
		server:removeUnitBonuses(battle, unit, old)
	end
	local hexes = unit:getHexes()
	local v = 0
	for j = 1, hexes:size() do
		v = v * SLOT + code(hexes:at(j))
	end
	server:addUnitBonus(battle, unit, {
		type       = MARK,
		val        = v,
		duration   = "N_TURNS",
		turns      = 1,
		hidden     = true,
		sourceType = "OTHER",
		stacking   = FROM
	}, false)
end

function Script:onActionFinished(server, battle, unit)
	for _, target in ipairs(battle:getUnitsIf(function(u) return u:hasBonuses({ type = MARK }) end)) do
		local blocks = target:getBonuses({ type = "NO_RETALIATION" }):filter(function(b)
			return b:getStacking() == TAG
		end)
		if blocks:size() > 0 then
			server:removeUnitBonuses(battle, target, blocks)
		end
		server:removeUnitBonuses(battle, target, target:getBonuses({ type = MARK }))
	end
end

return Script
