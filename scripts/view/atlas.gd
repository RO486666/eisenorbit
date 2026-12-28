class_name Atlas
## Erzeugt von tools/build_art.py. Nicht von Hand ändern.

const TEX := preload("res://assets/atlas.png")
const SIZE := 2048.0

const B_BATTLESHIP := 0
const B_CARRIER := 1
const B_CORVETTE := 2
const B_CRUISER := 3
const B_DEBRIS := 4
const B_DREADNOUGHT := 5
const B_DRONE := 6
const B_FIGHTER := 7
const B_FRIGATE := 8
const B_MISSILE := 9
const B_ROCKET := 10
const B_STATION := 11
const BEAM := 12
const BOLT := 13
const CORE := 14
const DISC := 15
const GLOW := 16
const IC_ALL := 17
const IC_ATTACK := 18
const IC_CAP := 19
const IC_CHECK := 20
const IC_CLOSE := 21
const IC_COIN := 22
const IC_COMMAND := 23
const IC_ENERGY := 24
const IC_F_BLOCK := 25
const IC_F_LINE := 26
const IC_F_WEDGE := 27
const IC_FLAG := 28
const IC_GEAR := 29
const IC_HOLD := 30
const IC_HOME := 31
const IC_JUMP := 32
const IC_LARGE := 33
const IC_LOCK := 34
const IC_MID := 35
const IC_MINING := 36
const IC_ORE := 37
const IC_PAUSE := 38
const IC_REACTOR := 39
const IC_RETREAT := 40
const IC_SELECT := 41
const IC_SHIELD := 42
const IC_SMALL := 43
const IC_SPEED := 44
const IC_STRIKE := 45
const IC_SUPPLY := 46
const IC_SURGE := 47
const IC_SWORDS := 48
const IC_VOLLEY := 49
const IC_WEAPON := 50
const IC_YARD := 51
const R_BATTLESHIP := 52
const R_CARRIER := 53
const R_CORVETTE := 54
const R_CRUISER := 55
const R_DEBRIS := 56
const R_DREADNOUGHT := 57
const R_DRONE := 58
const R_FIGHTER := 59
const R_FRIGATE := 60
const R_MISSILE := 61
const R_ROCKET := 62
const R_STATION := 63
const RELAY := 64
const RING := 65
const RING_DASH := 66
const ROCK0 := 67
const ROCK1 := 68
const ROCK2 := 69
const SHIELD := 70
const SHOCK := 71
const SMOKE := 72
const SPARK := 73
const TRAIL := 74
const WHITE := 75

const RECTS: Array[Rect2] = [
	Rect2(265, 975, 512, 232),
	Rect2(783, 975, 440, 232),
	Rect2(1325, 1475, 170, 104),
	Rect2(449, 1237, 384, 176),
	Rect2(1611, 1727, 48, 48),
	Rect2(1135, 3, 720, 320),
	Rect2(1455, 1727, 72, 64),
	Rect2(1677, 1475, 120, 96),
	Rect2(265, 1475, 256, 128),
	Rect2(1727, 1237, 256, 144),
	Rect2(137, 1829, 48, 24),
	Rect2(3, 3, 560, 640),
	Rect2(1853, 1727, 128, 32),
	Rect2(3, 1829, 128, 32),
	Rect2(527, 1475, 128, 128),
	Rect2(729, 649, 256, 256),
	Rect2(661, 1475, 128, 128),
	Rect2(1803, 1475, 96, 96),
	Rect2(1905, 1475, 96, 96),
	Rect2(3, 1625, 96, 96),
	Rect2(105, 1625, 96, 96),
	Rect2(207, 1625, 96, 96),
	Rect2(309, 1625, 96, 96),
	Rect2(411, 1625, 96, 96),
	Rect2(513, 1625, 96, 96),
	Rect2(615, 1625, 96, 96),
	Rect2(717, 1625, 96, 96),
	Rect2(819, 1625, 96, 96),
	Rect2(921, 1625, 96, 96),
	Rect2(1023, 1625, 96, 96),
	Rect2(1125, 1625, 96, 96),
	Rect2(1227, 1625, 96, 96),
	Rect2(1329, 1625, 96, 96),
	Rect2(1431, 1625, 96, 96),
	Rect2(1533, 1625, 96, 96),
	Rect2(1635, 1625, 96, 96),
	Rect2(1737, 1625, 96, 96),
	Rect2(1839, 1625, 96, 96),
	Rect2(1941, 1625, 96, 96),
	Rect2(3, 1727, 96, 96),
	Rect2(105, 1727, 96, 96),
	Rect2(207, 1727, 96, 96),
	Rect2(309, 1727, 96, 96),
	Rect2(411, 1727, 96, 96),
	Rect2(513, 1727, 96, 96),
	Rect2(615, 1727, 96, 96),
	Rect2(717, 1727, 96, 96),
	Rect2(819, 1727, 96, 96),
	Rect2(921, 1727, 96, 96),
	Rect2(1023, 1727, 96, 96),
	Rect2(1125, 1727, 96, 96),
	Rect2(1227, 1727, 96, 96),
	Rect2(1229, 975, 512, 232),
	Rect2(3, 1237, 440, 232),
	Rect2(1501, 1475, 170, 104),
	Rect2(839, 1237, 384, 176),
	Rect2(1665, 1727, 48, 48),
	Rect2(3, 649, 720, 320),
	Rect2(1533, 1727, 72, 64),
	Rect2(1329, 1727, 120, 96),
	Rect2(795, 1475, 256, 128),
	Rect2(3, 1475, 256, 144),
	Rect2(191, 1829, 48, 24),
	Rect2(569, 3, 560, 640),
	Rect2(991, 649, 256, 256),
	Rect2(1253, 649, 256, 256),
	Rect2(1515, 649, 256, 256),
	Rect2(1229, 1237, 160, 160),
	Rect2(1395, 1237, 160, 160),
	Rect2(1561, 1237, 160, 160),
	Rect2(1777, 649, 256, 256),
	Rect2(3, 975, 256, 256),
	Rect2(1057, 1475, 128, 128),
	Rect2(1191, 1475, 128, 128),
	Rect2(1719, 1727, 128, 48),
	Rect2(245, 1829, 16, 16),
]

const NAMES := {
	"b_battleship": 0,
	"b_carrier": 1,
	"b_corvette": 2,
	"b_cruiser": 3,
	"b_debris": 4,
	"b_dreadnought": 5,
	"b_drone": 6,
	"b_fighter": 7,
	"b_frigate": 8,
	"b_missile": 9,
	"b_rocket": 10,
	"b_station": 11,
	"beam": 12,
	"bolt": 13,
	"core": 14,
	"disc": 15,
	"glow": 16,
	"ic_all": 17,
	"ic_attack": 18,
	"ic_cap": 19,
	"ic_check": 20,
	"ic_close": 21,
	"ic_coin": 22,
	"ic_command": 23,
	"ic_energy": 24,
	"ic_f_block": 25,
	"ic_f_line": 26,
	"ic_f_wedge": 27,
	"ic_flag": 28,
	"ic_gear": 29,
	"ic_hold": 30,
	"ic_home": 31,
	"ic_jump": 32,
	"ic_large": 33,
	"ic_lock": 34,
	"ic_mid": 35,
	"ic_mining": 36,
	"ic_ore": 37,
	"ic_pause": 38,
	"ic_reactor": 39,
	"ic_retreat": 40,
	"ic_select": 41,
	"ic_shield": 42,
	"ic_small": 43,
	"ic_speed": 44,
	"ic_strike": 45,
	"ic_supply": 46,
	"ic_surge": 47,
	"ic_swords": 48,
	"ic_volley": 49,
	"ic_weapon": 50,
	"ic_yard": 51,
	"r_battleship": 52,
	"r_carrier": 53,
	"r_corvette": 54,
	"r_cruiser": 55,
	"r_debris": 56,
	"r_dreadnought": 57,
	"r_drone": 58,
	"r_fighter": 59,
	"r_frigate": 60,
	"r_missile": 61,
	"r_rocket": 62,
	"r_station": 63,
	"relay": 64,
	"ring": 65,
	"ring_dash": 66,
	"rock0": 67,
	"rock1": 68,
	"rock2": 69,
	"shield": 70,
	"shock": 71,
	"smoke": 72,
	"spark": 73,
	"trail": 74,
	"white": 75,
}
