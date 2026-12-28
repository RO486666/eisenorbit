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
const IC_EM_DOMINAT := 48
const IC_EM_UNION := 49
const IC_EM_VAEL := 50
const IC_ENERGY := 51
const IC_F_BLOCK := 52
const IC_F_LINE := 53
const IC_F_WEDGE := 54
const IC_FLAG := 55
const IC_GEAR := 56
const IC_GRID := 57
const IC_HOLD := 58
const IC_HOME := 59
const IC_JUMP := 60
const IC_LARGE := 61
const IC_LOCK := 62
const IC_MID := 63
const IC_MINING := 64
const IC_ORE := 65
const IC_PAUSE := 66
const IC_REACTOR := 67
const IC_RETREAT := 68
const IC_SELECT := 69
const IC_SHIELD := 70
const IC_SHIP := 71
const IC_SMALL := 72
const IC_SPEED := 73
const IC_STRIKE := 74
const IC_SUPPLY := 75
const IC_SURGE := 76
const IC_SWORDS := 77
const IC_TOWER := 78
const IC_VOLLEY := 79
const IC_WEAPON := 80
const IC_YARD := 81
const RELAY := 82
const RING := 83
const RING_DASH := 84
const ROCK0 := 85
const ROCK1 := 86
const ROCK2 := 87
const ROCKET := 88
const SHIELD := 89
const SHOCK := 90
const SMOKE := 91
const SPARK := 92
const STONE0 := 93
const STONE1 := 94
const STONE2 := 95
const TRAIL := 96
const TW_BASE := 97
const TW_FLAK := 98
const TW_PLASMA := 99
const TW_ROCKET := 100
const U_BATTLESHIP := 101
const U_CARRIER := 102
const U_CORVETTE := 103
const U_CRUISER := 104
const U_DESTROYER := 105
const U_DREADNOUGHT := 106
const U_DRONE := 107
const U_FIGHTER := 108
const U_FRIGATE := 109
const U_MISSILE := 110
const U_SPECIAL := 111
const U_STATION := 112
const V_BATTLESHIP := 113
const V_CARRIER := 114
const V_CORVETTE := 115
const V_CRUISER := 116
const V_DESTROYER := 117
const V_DREADNOUGHT := 118
const V_DRONE := 119
const V_FIGHTER := 120
const V_FRIGATE := 121
const V_MISSILE := 122
const V_SPECIAL := 123
const V_STATION := 124
const WHITE := 125

const RECTS: Array[Rect2] = [
	Rect2(215, 1601, 128, 32),
	Rect2(349, 1601, 128, 32),
	Rect2(349, 649, 256, 256),
	Rect2(611, 649, 256, 256),
	Rect2(265, 1349, 128, 128),
	Rect2(2851, 649, 512, 232),
	Rect2(3369, 649, 440, 232),
	Rect2(2099, 1349, 170, 104),
	Rect2(2277, 955, 384, 176),
	Rect2(3, 1193, 320, 150),
	Rect2(1701, 3, 720, 320),
	Rect2(3937, 1499, 72, 64),
	Rect2(2627, 1349, 120, 96),
	Rect2(399, 1349, 256, 128),
	Rect2(1137, 1193, 256, 144),
	Rect2(1931, 955, 340, 220),
	Rect2(3, 3, 560, 640),
	Rect2(3703, 1499, 72, 72),
	Rect2(3781, 1499, 72, 72),
	Rect2(3859, 1499, 72, 72),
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
	Rect2(2753, 1349, 96, 96),
	Rect2(2855, 1349, 96, 96),
	Rect2(2957, 1349, 96, 96),
	Rect2(3059, 1349, 96, 96),
	Rect2(3161, 1349, 96, 96),
	Rect2(3263, 1349, 96, 96),
	Rect2(3365, 1349, 96, 96),
	Rect2(3467, 1349, 96, 96),
	Rect2(3569, 1349, 96, 96),
	Rect2(3671, 1349, 96, 96),
	Rect2(3773, 1349, 96, 96),
	Rect2(3875, 1349, 96, 96),
	Rect2(3977, 1349, 96, 96),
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
	Rect2(1135, 649, 256, 256),
	Rect2(1397, 649, 256, 256),
	Rect2(1659, 649, 256, 256),
	Rect2(3447, 955, 160, 160),
	Rect2(3613, 955, 160, 160),
	Rect2(3779, 955, 160, 160),
	Rect2(483, 1601, 48, 24),
	Rect2(1921, 649, 256, 256),
	Rect2(2183, 649, 256, 256),
	Rect2(929, 1349, 128, 128),
	Rect2(1063, 1349, 128, 128),
	Rect2(1721, 1349, 120, 120),
	Rect2(1847, 1349, 120, 120),
	Rect2(1973, 1349, 120, 120),
	Rect2(81, 1601, 128, 48),
	Rect2(329, 1193, 150, 150),
	Rect2(3451, 1499, 120, 80),
	Rect2(3577, 1499, 120, 80),
	Rect2(3315, 1499, 130, 90),
	Rect2(3, 955, 512, 232),
	Rect2(521, 955, 440, 232),
	Rect2(2275, 1349, 170, 104),
	Rect2(2667, 955, 384, 176),
	Rect2(485, 1193, 320, 150),
	Rect2(2427, 3, 720, 320),
	Rect2(4015, 1499, 72, 64),
	Rect2(3063, 1499, 120, 96),
	Rect2(1197, 1349, 256, 128),
	Rect2(3799, 1193, 256, 144),
	Rect2(3, 649, 340, 300),
	Rect2(569, 3, 560, 640),
	Rect2(967, 955, 512, 232),
	Rect2(1485, 955, 440, 232),
	Rect2(2451, 1349, 170, 104),
	Rect2(3057, 955, 384, 176),
	Rect2(811, 1193, 320, 150),
	Rect2(3153, 3, 720, 320),
	Rect2(3, 1601, 72, 64),
	Rect2(3189, 1499, 120, 96),
	Rect2(1459, 1349, 256, 128),
	Rect2(3, 1349, 256, 144),
	Rect2(2445, 649, 400, 240),
	Rect2(1135, 3, 560, 640),
	Rect2(537, 1601, 16, 16),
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
	"ic_em_dominat": 48,
	"ic_em_union": 49,
	"ic_em_vael": 50,
	"ic_energy": 51,
	"ic_f_block": 52,
	"ic_f_line": 53,
	"ic_f_wedge": 54,
	"ic_flag": 55,
	"ic_gear": 56,
	"ic_grid": 57,
	"ic_hold": 58,
	"ic_home": 59,
	"ic_jump": 60,
	"ic_large": 61,
	"ic_lock": 62,
	"ic_mid": 63,
	"ic_mining": 64,
	"ic_ore": 65,
	"ic_pause": 66,
	"ic_reactor": 67,
	"ic_retreat": 68,
	"ic_select": 69,
	"ic_shield": 70,
	"ic_ship": 71,
	"ic_small": 72,
	"ic_speed": 73,
	"ic_strike": 74,
	"ic_supply": 75,
	"ic_surge": 76,
	"ic_swords": 77,
	"ic_tower": 78,
	"ic_volley": 79,
	"ic_weapon": 80,
	"ic_yard": 81,
	"relay": 82,
	"ring": 83,
	"ring_dash": 84,
	"rock0": 85,
	"rock1": 86,
	"rock2": 87,
	"rocket": 88,
	"shield": 89,
	"shock": 90,
	"smoke": 91,
	"spark": 92,
	"stone0": 93,
	"stone1": 94,
	"stone2": 95,
	"trail": 96,
	"tw_base": 97,
	"tw_flak": 98,
	"tw_plasma": 99,
	"tw_rocket": 100,
	"u_battleship": 101,
	"u_carrier": 102,
	"u_corvette": 103,
	"u_cruiser": 104,
	"u_destroyer": 105,
	"u_dreadnought": 106,
	"u_drone": 107,
	"u_fighter": 108,
	"u_frigate": 109,
	"u_missile": 110,
	"u_special": 111,
	"u_station": 112,
	"v_battleship": 113,
	"v_carrier": 114,
	"v_corvette": 115,
	"v_cruiser": 116,
	"v_destroyer": 117,
	"v_dreadnought": 118,
	"v_drone": 119,
	"v_fighter": 120,
	"v_frigate": 121,
	"v_missile": 122,
	"v_special": 123,
	"v_station": 124,
	"white": 125,
}
