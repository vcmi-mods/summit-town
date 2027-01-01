local Base = require("core:battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARK = "SUMMIT_CRIMSON_WILL"
local ACTIVE = "SUMMIT_CRIMSON_WILL_ACTIVE"
local TAG = "summitCrimsonWill"
local CAP = 20

local function refresh(server, battle)
	local units = battle:getUnitsIf(function(u) return u:isAlive() and not u:isTurret() end)
	local health, total = {}, 0
	for _, u in ipairs(units) do
		local side = u:getSide()
		local h = u:getAvailableHealth()
		health[side] = (health[side] or 0) + h
		total = total + h
	end

	for _, u in ipairs(units) do
		if u:hasBonuses({ type = MARK }) then
			local own = health[u:getSide()]
			local value = math.min(u:getBonusesValue({ type = MARK }), CAP)
			local on = value > 0 and own < total - own
			local old = u:getBonuses({ type = ACTIVE }):filter(function(b) return b:getStacking() == TAG end)
			local current = old:size() > 0 and old:getBonus(1):getVal() or nil
			if on and current ~= value then
				if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
				server:addUnitBonus(battle, u, {
					type       = ACTIVE,
					val        = value,
					duration   = "PERMANENT",
					sourceType = "OTHER",
					stacking   = TAG
				}, false)
			elseif not on and old:size() > 0 then
				server:removeUnitBonuses(battle, u, old)
			end
		end
	end
end

function Script:onBattleStart(server, battle, unit)
	refresh(server, battle)
end

function Script:onRoundStart(server, battle, unit)
	refresh(server, battle)
end

function Script:onActionFinished(server, battle, unit)
	refresh(server, battle)
end

function Script:onAfterAttack(server, battle, unit)
	refresh(server, battle)
end

function Script:onAfterAttacked(server, battle, unit)
	refresh(server, battle)
end

function Script:onSpellHit(server, battle, unit)
	refresh(server, battle)
end

function Script:onDeath(server, battle, unit)
	refresh(server, battle)
end

return Script
