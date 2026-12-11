local Base = require("core:spells/spellEffect")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function isFree(battle, hex)
	if not hex:isValid() or not hex:isAvailable() then return false end
	if battle:getUnitByPos(hex, false) ~= nil then return false end
	if #battle:getObstaclesOnPos(hex, false) > 0 then return false end
	if battle:hasFortifications() then
		local part = battle:hexToWallPart(hex)
		if part ~= ENUM.WallPart.invalid then return false end
	end
	return true
end

local function ownFires(battle, spellKey)
	local fires = {}
	for _, o in ipairs(battle:getAllObstacles()) do
		local s = o:getSpell()
		if s ~= nil and o:getObstacleType() == ENUM.ObstacleType.spellCreated and s:getJsonKey() == spellKey then
			fires[#fires + 1] = o
		end
	end
	return fires
end

function Script:applicableGeneral(mechanics, problem)
	if #ownFires(mechanics:getBattle(), mechanics:getSpell():getJsonKey()) > 0 then
		problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
		return false
	end
	return true
end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	return {}
end

function Script:apply(mechanics, server, target)
	local battle = mechanics:getBattle()
	local spell = mechanics:getSpell()
	local side = mechanics:getCasterSide()
	local keepTurns = self.keepTurns or 2

	local extra = 0
	local hero = mechanics:getHeroCaster()
	if hero ~= nil then
		local guide = hero:getBonuses({ type = "SPELL_DURATION" }):filter(function(b)
			local sub = b:getSubtype()
			if sub == nil or sub == "" or sub == "any" then return false end
			local s = LIBRARY:getSpellByName(sub)
			return s ~= nil and s:getJsonKey() == spell:getJsonKey()
		end)
		extra = math.max(guide:totalValue(), 0)
	end

	local all = battle:getAllPossibleHexes()
	local free = {}
	for i = 1, all:size() do
		local hex = all:at(i)
		if isFree(battle, hex) then free[#free + 1] = hex end
	end
	for i = #free, 2, -1 do
		local j = server:rngInt(1, i)
		free[i], free[j] = free[j], free[i]
	end

	for i = 1, math.min((self.patchCount or 3) + extra, #free) do
		server:addObstacle(battle, {
			pos              = free[i],
			obstacleType     = ENUM.ObstacleType.spellCreated,
			spell            = spell,
			casterSpellPower = mechanics:getEffectPower(),
			spellLevel       = mechanics:getEffectLevel(),
			casterSide       = side,
			turnsRemaining   = keepTurns,
			hidden           = false,
			passable         = true,
			nativeVisible    = true,
			trap             = false,
			removeOnTrigger  = true,
			trigger          = self.triggerAbility or "",
			appearSound      = self.appearSound or "",
			appearAnimation  = self.appearAnimation or "",
			animation        = self.animation or "",
			removalAnimation = "",
			customSize       = { free[i] },
		})
	end

	local lifeTurns = (self.rounds or 3) + 1
	local castId = server:rngInt(1, 1000000)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() end)) do
		server:addUnitBonus(battle, u, {
			type       = "SUMMIT_KITSUNEBI_FIRES",
			val        = castId,
			duration   = "N_TURNS",
			turns      = lifeTurns,
			hidden     = true,
			sourceType = "OTHER",
			stacking   = spell:getJsonKey(),
		}, false)
	end

	server:addBattleBonus(battle, {
		type       = "BATTLE_EVENT_TRIGGER",
		subtype    = self.wanderScript,
		val        = 1,
		duration   = "N_TURNS",
		turns      = lifeTurns,
		hidden     = true,
		sourceType = "OTHER",
		stacking   = spell:getJsonKey() .. ":" .. castId,
		addInfo    = {
			spellKey        = spell:getJsonKey(),
			castId          = castId,
			rawDamage       = mechanics:getEffectPower() * (self.damagePerPower or 10) + ((self.damageByLevel or {})[mechanics:getEffectLevel() + 1] or 0),
			power           = mechanics:getEffectPower(),
			level           = mechanics:getEffectLevel(),
			attackerSide    = (side == ENUM.BattleSide.attacker),
			steps           = (self.steps or 2) + extra,
			keepTurns       = keepTurns,
			trigger         = self.triggerAbility or "",
			animation       = self.animation or "",
			appearAnimation = self.appearAnimation or "",
			appearSound     = self.appearSound or "",
			burstAnimation  = self.burstAnimation or "",
			burstSound      = self.burstSound or "",
		},
	})
end

return Script
