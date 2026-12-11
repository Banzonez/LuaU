local AMMOS_TYPES = {
     "Munition",
	"Bomb", -- AINDA EM DESENVOLVIMENTO
}

local DEFAULT_AMMOS = {
	Gun = {
		[AMMOS_TYPES[1]] = 8,
		[AMMOS_TYPES[2]] = 1,
	},
}

return {
	AMMOS_TYPES,
     DEFAULT_AMMOS
}