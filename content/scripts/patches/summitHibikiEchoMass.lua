local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MARKER = "SUMMIT_HIBIKI_ECHO"

local function hasRoundDuration(duration)
	if duration == "N_TURNS" then return true end
	if type(duration) ~= "table" then return false end
	for _, flag in pairs(duration) do
		if flag == "N_TURNS" then return true end
	end
	return false
end

function Script:applyHeroSpecialty(mechanics, buffer, unit)
	Base.applyHeroSpecialty(self, mechanics, buffer, unit)
	local hero = mechanics:getHeroCaster()
	if not hero or mechanics:getUnitCaster() then return end
	if not mechanics:isMassive() then return end
	if not hero:hasBonuses({ type = MARKER }) then return end
	local extra = hero:getBonusesValue({ type = MARKER })
	if extra <= 0 then return end
	for _, bonus in pairs(buffer) do
		if hasRoundDuration(bonus.duration) and type(bonus.turns) == "number" and bonus.turns > 0 then
			bonus.turns = bonus.turns + extra
		end
	end
end

return Script
