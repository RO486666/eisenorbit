class_name Atlas
## Erzeugt von tools/build_art.py. Nicht von Hand ändern.

const TEX := preload("res://assets/atlas.png")
const SIZE := Vector2(4096, 2048)

const BEAM := 0
const BOLT := 1
const CLOUD0 := 2
const CLOUD1 := 3
const CORE := 4
const D_BATTLESHIP := 5
const D_CARRIER := 6
const D_CORVETTE := 7
const D_CRUISER := 8
const D_DESTROYER := 9
const D_DREADNOUGHT := 10
const D_DRONE := 11
const D_FIGHTER := 12
const D_FRIGATE := 13
const D_MISSILE := 14
const D_SPECIAL := 15
const D_STATION := 16
const DEBRIS0 := 17
const DEBRIS1 := 18
const DEBRIS2 := 19
const DISC := 20
const FIRE00 := 21
const FIRE01 := 22
const FIRE02 := 23
const FIRE03 := 24
const FIRE04 := 25
const FIRE05 := 26
const FIRE06 := 27
const FIRE07 := 28
const FIRE08 := 29
const FIRE09 := 30
const FIRE10 := 31
const FIRE11 := 32
const FIRE12 := 33
const FIRE13 := 34
const FIRE14 := 35
const FIRE15 := 36
const GLOW := 37
const GRIME := 38
const IC_ALL := 39
const IC_ATTACK := 40
const IC_CAP := 41
const IC_CHECK := 42
const IC_CLOSE := 43
const IC_COIN := 44
const IC_COMMAND := 45
const IC_CROWN := 46
const IC_CUT := 47
const IC_DOME := 48
const IC_EM_DOMINAT := 49
const IC_EM_UNION := 50
const IC_EM_VAEL := 51
const IC_ENERGY := 52
const IC_ENGINE := 53
const IC_F_BLOCK := 54
const IC_F_LINE := 55
const IC_F_WEDGE := 56
const IC_FLAG := 57
const IC_GEAR := 58
const IC_HOLD := 59
const IC_HOME := 60
const IC_JUMP := 61
const IC_LARGE := 62
const IC_LOCK := 63
const IC_MID := 64
const IC_MINE := 65
const IC_MINING := 66
const IC_ORE := 67
const IC_PAUSE := 68
const IC_PLANET := 69
const IC_REACTOR := 70
const IC_RETREAT := 71
const IC_SELECT := 72
const IC_SHIELD := 73
const IC_SHIP := 74
const IC_SMALL := 75
const IC_SPEED := 76
const IC_STAR := 77
const IC_STRIKE := 78
const IC_SUPPLY := 79
const IC_SURGE := 80
const IC_SWORDS := 81
const IC_TOWER := 82
const IC_VOLLEY := 83
const IC_WEAPON := 84
const IC_YARD := 85
const MINE := 86
const RELAY := 87
const RING := 88
const RING_DASH := 89
const ROCK0 := 90
const ROCK1 := 91
const ROCK2 := 92
const ROCKET := 93
const SAT := 94
const SHIELD := 95
const SHOCK := 96
const SMOKE := 97
const SPARK := 98
const STONE0 := 99
const STONE1 := 100
const STONE2 := 101
const TRAIL := 102
const TW_BASE := 103
const TW_DRILL := 104
const TW_FLAK := 105
const TW_PLASMA := 106
const TW_ROCKET := 107
const TW_SHIELD := 108
const U_BATTLESHIP := 109
const U_CARRIER := 110
const U_CORVETTE := 111
const U_CRUISER := 112
const U_DESTROYER := 113
const U_DREADNOUGHT := 114
const U_DRONE := 115
const U_FIGHTER := 116
const U_FRIGATE := 117
const U_MISSILE := 118
const U_SPECIAL := 119
const U_STATION := 120
const V_BATTLESHIP := 121
const V_CARRIER := 122
const V_CORVETTE := 123
const V_CRUISER := 124
const V_DESTROYER := 125
const V_DREADNOUGHT := 126
const V_DRONE := 127
const V_FIGHTER := 128
const V_FRIGATE := 129
const V_MISSILE := 130
const V_SPECIAL := 131
const V_STATION := 132
const WHITE := 133

const RECTS: Array[Rect2] = [
	Rect2(1201, 1601, 128, 32),
	Rect2(1335, 1601, 128, 32),
	Rect2(349, 649, 256, 256),
	Rect2(611, 649, 256, 256),
	Rect2(265, 1349, 128, 128),
	Rect2(2851, 649, 512, 232),
	Rect2(3369, 649, 440, 232),
	Rect2(2225, 1349, 170, 104),
	Rect2(2277, 955, 384, 176),
	Rect2(3, 1193, 320, 150),
	Rect2(1701, 3, 720, 320),
	Rect2(707, 1601, 72, 64),
	Rect2(2889, 1349, 120, 96),
	Rect2(399, 1349, 256, 128),
	Rect2(1137, 1193, 256, 144),
	Rect2(1931, 955, 340, 220),
	Rect2(3, 3, 560, 640),
	Rect2(473, 1601, 72, 72),
	Rect2(551, 1601, 72, 72),
	Rect2(629, 1601, 72, 72),
	Rect2(873, 649, 256, 256),
	Rect2(1399, 1193, 144, 144),
	Rect2(1549, 1193, 144, 144),
	Rect2(1699, 1193, 144, 144),
	Rect2(1849, 1193, 144, 144),
	Rect2(1999, 1193, 144, 144),
	Rect2(2149, 1193, 144, 144),
	Rect2(2299, 1193, 144, 144),
	Rect2(2449, 1193, 144, 144),
	Rect2(2599, 1193, 144, 144),
	Rect2(2749, 1193, 144, 144),
	Rect2(2899, 1193, 144, 144),
	Rect2(3049, 1193, 144, 144),
	Rect2(3199, 1193, 144, 144),
	Rect2(3349, 1193, 144, 144),
	Rect2(3499, 1193, 144, 144),
	Rect2(3649, 1193, 144, 144),
	Rect2(661, 1349, 128, 128),
	Rect2(795, 1349, 128, 128),
	Rect2(3015, 1349, 96, 96),
	Rect2(3117, 1349, 96, 96),
	Rect2(3219, 1349, 96, 96),
	Rect2(3321, 1349, 96, 96),
	Rect2(3423, 1349, 96, 96),
	Rect2(3525, 1349, 96, 96),
	Rect2(3627, 1349, 96, 96),
	Rect2(3729, 1349, 96, 96),
	Rect2(3831, 1349, 96, 96),
	Rect2(3933, 1349, 96, 96),
	Rect2(3, 1499, 96, 96),
	Rect2(105, 1499, 96, 96),
	Rect2(207, 1499, 96, 96),
	Rect2(309, 1499, 96, 96),
	Rect2(411, 1499, 96, 96),
	Rect2(513, 1499, 96, 96),
	Rect2(615, 1499, 96, 96),
	Rect2(717, 1499, 96, 96),
	Rect2(819, 1499, 96, 96),
	Rect2(921, 1499, 96, 96),
	Rect2(1023, 1499, 96, 96),
	Rect2(1125, 1499, 96, 96),
	Rect2(1227, 1499, 96, 96),
	Rect2(1329, 1499, 96, 96),
	Rect2(1431, 1499, 96, 96),
	Rect2(1533, 1499, 96, 96),
	Rect2(1635, 1499, 96, 96),
	Rect2(1737, 1499, 96, 96),
	Rect2(1839, 1499, 96, 96),
	Rect2(1941, 1499, 96, 96),
	Rect2(2043, 1499, 96, 96),
	Rect2(2145, 1499, 96, 96),
	Rect2(2247, 1499, 96, 96),
	Rect2(2349, 1499, 96, 96),
	Rect2(2451, 1499, 96, 96),
	Rect2(2553, 1499, 96, 96),
	Rect2(2655, 1499, 96, 96),
	Rect2(2757, 1499, 96, 96),
	Rect2(2859, 1499, 96, 96),
	Rect2(2961, 1499, 96, 96),
	Rect2(3063, 1499, 96, 96),
	Rect2(3165, 1499, 96, 96),
	Rect2(3267, 1499, 96, 96),
	Rect2(3369, 1499, 96, 96),
	Rect2(3471, 1499, 96, 96),
	Rect2(3573, 1499, 96, 96),
	Rect2(3675, 1499, 96, 96),
	Rect2(391, 1601, 76, 76),
	Rect2(1135, 649, 256, 256),
	Rect2(1397, 649, 256, 256),
	Rect2(1659, 649, 256, 256),
	Rect2(3447, 955, 160, 160),
	Rect2(3613, 955, 160, 160),
	Rect2(3779, 955, 160, 160),
	Rect2(1469, 1601, 48, 24),
	Rect2(941, 1601, 120, 60),
	Rect2(1921, 649, 256, 256),
	Rect2(2183, 649, 256, 256),
	Rect2(929, 1349, 128, 128),
	Rect2(1063, 1349, 128, 128),
	Rect2(1721, 1349, 120, 120),
	Rect2(1847, 1349, 120, 120),
	Rect2(1973, 1349, 120, 120),
	Rect2(1067, 1601, 128, 48),
	Rect2(329, 1193, 150, 150),
	Rect2(2753, 1349, 130, 100),
	Rect2(139, 1601, 120, 80),
	Rect2(265, 1601, 120, 80),
	Rect2(3, 1601, 130, 90),
	Rect2(2099, 1349, 120, 120),
	Rect2(3, 955, 512, 232),
	Rect2(521, 955, 440, 232),
	Rect2(2401, 1349, 170, 104),
	Rect2(2667, 955, 384, 176),
	Rect2(485, 1193, 320, 150),
	Rect2(2427, 3, 720, 320),
	Rect2(785, 1601, 72, 64),
	Rect2(3777, 1499, 120, 96),
	Rect2(1197, 1349, 256, 128),
	Rect2(3799, 1193, 256, 144),
	Rect2(3, 649, 340, 300),
	Rect2(569, 3, 560, 640),
	Rect2(967, 955, 512, 232),
	Rect2(1485, 955, 440, 232),
	Rect2(2577, 1349, 170, 104),
	Rect2(3057, 955, 384, 176),
	Rect2(811, 1193, 320, 150),
	Rect2(3153, 3, 720, 320),
	Rect2(863, 1601, 72, 64),
	Rect2(3903, 1499, 120, 96),
	Rect2(1459, 1349, 256, 128),
	Rect2(3, 1349, 256, 144),
	Rect2(2445, 649, 400, 240),
	Rect2(1135, 3, 560, 640),
	Rect2(1523, 1601, 16, 16),
]

const NAMES := {
	"beam": 0,
	"bolt": 1,
	"cloud0": 2,
	"cloud1": 3,
	"core": 4,
	"d_battleship": 5,
	"d_carrier": 6,
	"d_corvette": 7,
	"d_cruiser": 8,
	"d_destroyer": 9,
	"d_dreadnought": 10,
	"d_drone": 11,
	"d_fighter": 12,
	"d_frigate": 13,
	"d_missile": 14,
	"d_special": 15,
	"d_station": 16,
	"debris0": 17,
	"debris1": 18,
	"debris2": 19,
	"disc": 20,
	"fire00": 21,
	"fire01": 22,
	"fire02": 23,
	"fire03": 24,
	"fire04": 25,
	"fire05": 26,
	"fire06": 27,
	"fire07": 28,
	"fire08": 29,
	"fire09": 30,
	"fire10": 31,
	"fire11": 32,
	"fire12": 33,
	"fire13": 34,
	"fire14": 35,
	"fire15": 36,
	"glow": 37,
	"grime": 38,
	"ic_all": 39,
	"ic_attack": 40,
	"ic_cap": 41,
	"ic_check": 42,
	"ic_close": 43,
	"ic_coin": 44,
	"ic_command": 45,
	"ic_crown": 46,
	"ic_cut": 47,
	"ic_dome": 48,
	"ic_em_dominat": 49,
	"ic_em_union": 50,
	"ic_em_vael": 51,
	"ic_energy": 52,
	"ic_engine": 53,
	"ic_f_block": 54,
	"ic_f_line": 55,
	"ic_f_wedge": 56,
	"ic_flag": 57,
	"ic_gear": 58,
	"ic_hold": 59,
	"ic_home": 60,
	"ic_jump": 61,
	"ic_large": 62,
	"ic_lock": 63,
	"ic_mid": 64,
	"ic_mine": 65,
	"ic_mining": 66,
	"ic_ore": 67,
	"ic_pause": 68,
	"ic_planet": 69,
	"ic_reactor": 70,
	"ic_retreat": 71,
	"ic_select": 72,
	"ic_shield": 73,
	"ic_ship": 74,
	"ic_small": 75,
	"ic_speed": 76,
	"ic_star": 77,
	"ic_strike": 78,
	"ic_supply": 79,
	"ic_surge": 80,
	"ic_swords": 81,
	"ic_tower": 82,
	"ic_volley": 83,
	"ic_weapon": 84,
	"ic_yard": 85,
	"mine": 86,
	"relay": 87,
	"ring": 88,
	"ring_dash": 89,
	"rock0": 90,
	"rock1": 91,
	"rock2": 92,
	"rocket": 93,
	"sat": 94,
	"shield": 95,
	"shock": 96,
	"smoke": 97,
	"spark": 98,
	"stone0": 99,
	"stone1": 100,
	"stone2": 101,
	"trail": 102,
	"tw_base": 103,
	"tw_drill": 104,
	"tw_flak": 105,
	"tw_plasma": 106,
	"tw_rocket": 107,
	"tw_shield": 108,
	"u_battleship": 109,
	"u_carrier": 110,
	"u_corvette": 111,
	"u_cruiser": 112,
	"u_destroyer": 113,
	"u_dreadnought": 114,
	"u_drone": 115,
	"u_fighter": 116,
	"u_frigate": 117,
	"u_missile": 118,
	"u_special": 119,
	"u_station": 120,
	"v_battleship": 121,
	"v_carrier": 122,
	"v_corvette": 123,
	"v_cruiser": 124,
	"v_destroyer": 125,
	"v_dreadnought": 126,
	"v_drone": 127,
	"v_fighter": 128,
	"v_frigate": 129,
	"v_missile": 130,
	"v_special": 131,
	"v_station": 132,
	"white": 133,
}
