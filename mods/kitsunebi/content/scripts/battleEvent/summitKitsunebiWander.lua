local Base = require("core:battleEvent/battleEvent")
local BattleLog = require("core:battleLog")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local DIRECTIONS = { "copyToEast", "copyToNorthEast", "copyToNorthWest", "copyToWest", "copyToSouthWest", "copyToSouthEast" }

local function isFree(battle, hex, taken)
	if not hex:isValid() or not hex:isAvailable() then return false end
	if battle:getUnitByPos(hex, false) ~= nil then return false end
	if #battle:getObstaclesOnPos(hex, false) > 0 then return false end
	if battle:hasFortifications() then
		if battle:hexToWallPart(hex) ~= ENUM.WallPart.invalid then return false end
	end
	for _, t in ipairs(taken) do
		if t == hex then return false end
	end
	return true
end

function Script:casterSide()
	return self.attackerSide and ENUM.BattleSide.attacker or ENUM.BattleSide.defender
end

function Script:enemyOn(battle, hex, burnt)
	if not hex:isValid() then return nil end
	local u = battle:getUnitByPos(hex, true)
	if u == nil or not u:isAlive() or u:getSide() == self:casterSide() then return nil end
	if burnt[u:unitID()] then return nil end
	return u
end

function Script:wander(server, battle, from, taken, burnt)
	local pos = from
	for _ = 1, (self.steps or 2) do
		local dirs = {}
		for i, d in ipairs(DIRECTIONS) do dirs[i] = d end
		for i = #dirs, 2, -1 do
			local j = server:rngInt(1, i)
			dirs[i], dirs[j] = dirs[j], dirs[i]
		end
		for _, d in ipairs(dirs) do
			local n = pos[d](pos)
			local enemy = self:enemyOn(battle, n, burnt)
			if enemy ~= nil then return n, enemy end
		end
		for _, d in ipairs(dirs) do
			local n = pos[d](pos)
			if isFree(battle, n, taken) then
				pos = n
				break
			end
		end
	end
	return pos, nil
end

function Script:actor(battle, fallback)
	local side = self:casterSide()
	local own = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)
	return own[1] or fallback
end

function Script:burn(server, battle, enemy, executor)
	local spell = LIBRARY:getSpellByName(self.trigger)
	local amount = self.rawDamage or 0
	if spell ~= nil then
		amount = spell:adjustDamage(battle, self:actor(battle, executor), enemy, amount)
	end
	server:showBattleAnimation(battle, { { unit = enemy, hex = enemy:getPosition() } }, (self.burstAnimation ~= nil and self.burstAnimation ~= "") and self.burstAnimation or "C09SPF3",
		(self.burstSound ~= nil and self.burstSound ~= "") and self.burstSound or "LANDKILL", 1, true)
	if amount > 0 then
		local dealt, killed = server:damageUnit(battle, enemy, amount)
		if spell ~= nil and dealt > 0 then
			BattleLog.spellDamage(server, battle, spell, enemy, dealt, killed)
		end
	end
end

function Script:onRoundStart(server, battle, unit, other)
	local lowest = nil
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() end)) do
		if lowest == nil or u:unitID() < lowest then lowest = u:unitID() end
	end
	if unit:unitID() ~= lowest then return end

	local fires = {}
	for _, o in ipairs(battle:getAllObstacles()) do
		local s = o:getSpell()
		if s ~= nil and o:getObstacleType() == ENUM.ObstacleType.spellCreated and s:getJsonKey() == self.spellKey then
			fires[#fires + 1] = o
		end
	end

	local mark = 0
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() end)) do
		local v = u:getBonusesValue({ type = "SUMMIT_KITSUNEBI_FIRES" })
		if v ~= 0 then
			mark = v
			break
		end
	end
	if mark == 0 then
		for _, o in ipairs(fires) do
			server:removeObstacle(battle, o)
		end
		return
	end
	if mark ~= self.castId then
		return
	end

	local taken = {}
	local burnt = {}
	for _, o in ipairs(fires) do
		local spell = o:getSpell()
		local to, enemy = self:wander(server, battle, o:getPosition(), taken, burnt)
		server:removeObstacle(battle, o)
		if enemy ~= nil then
			burnt[enemy:unitID()] = true
			self:burn(server, battle, enemy, unit)
		else
			taken[#taken + 1] = to
			server:addObstacle(battle, {
				pos              = to,
				obstacleType     = ENUM.ObstacleType.spellCreated,
				spell            = spell,
				casterSpellPower = self.power or 0,
				spellLevel       = self.level or 0,
				casterSide       = self:casterSide(),
				turnsRemaining   = self.keepTurns or 2,
				hidden           = false,
				passable         = true,
				nativeVisible    = true,
				trap             = false,
				removeOnTrigger  = true,
				trigger          = self.trigger or "",
				appearSound      = self.appearSound or "",
				appearAnimation  = self.appearAnimation or "",
				animation        = self.animation or "",
				removalAnimation = "",
				customSize       = { to },
			})
		end
	end
end

return Script
