class_name Atlas
## Erzeugt von tools/build_art.py. Nicht von Hand ändern.

const TEX := preload("res://assets/atlas.png")
const SIZE := Vector2(2048, 1024)

const BEAM := 0
const BOLT := 1
const CLOUD0 := 2
const CLOUD1 := 3
const CORE := 4
const DEBRIS0 := 5
const DEBRIS1 := 6
const DEBRIS2 := 7
const DISC := 8
const GLOW := 9
const IC_ALL := 10
const IC_ATTACK := 11
const IC_CAP := 12
const IC_CHECK := 13
const IC_CLOSE := 14
const IC_COIN := 15
const IC_COMMAND := 16
const IC_CROWN := 17
const IC_CUT := 18
const IC_DOME := 19
const IC_EM_DOMINAT := 20
const IC_EM_UNION := 21
const IC_EM_VAEL := 22
const IC_ENERGY := 23
const IC_ENGINE := 24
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
const IC_MINE := 36
const IC_MINING := 37
const IC_ORE := 38
const IC_PAUSE := 39
const IC_PLANET := 40
const IC_REACTOR := 41
const IC_RETREAT := 42
const IC_SELECT := 43
const IC_SHIELD := 44
const IC_SHIP := 45
const IC_SMALL := 46
const IC_SPEED := 47
const IC_STAR := 48
const IC_STRIKE := 49
const IC_SUPPLY := 50
const IC_SURGE := 51
const IC_SWORDS := 52
const IC_TOWER := 53
const IC_VOLLEY := 54
const IC_WEAPON := 55
const IC_YARD := 56
const RING := 57
const SHIELD := 58
const SHOCK := 59
const TRAIL := 60

const RECTS: Array[Rect2] = [
	Rect2(1085, 533, 128, 32),
	Rect2(1219, 533, 128, 32),
	Rect2(3, 3, 320, 320),
	Rect2(329, 3, 320, 320),
	Rect2(1703, 3, 128, 128),
	Rect2(717, 533, 72, 72),
	Rect2(795, 533, 72, 72),
	Rect2(873, 533, 72, 72),
	Rect2(655, 3, 256, 256),
	Rect2(1837, 3, 128, 128),
	Rect2(3, 329, 96, 96),
	Rect2(105, 329, 96, 96),
	Rect2(207, 329, 96, 96),
	Rect2(309, 329, 96, 96),
	Rect2(411, 329, 96, 96),
	Rect2(513, 329, 96, 96),
	Rect2(615, 329, 96, 96),
	Rect2(717, 329, 96, 96),
	Rect2(819, 329, 96, 96),
	Rect2(921, 329, 96, 96),
	Rect2(1023, 329, 96, 96),
	Rect2(1125, 329, 96, 96),
	Rect2(1227, 329, 96, 96),
	Rect2(1329, 329, 96, 96),
	Rect2(1431, 329, 96, 96),
	Rect2(1533, 329, 96, 96),
	Rect2(1635, 329, 96, 96),
	Rect2(1737, 329, 96, 96),
	Rect2(1839, 329, 96, 96),
	Rect2(1941, 329, 96, 96),
	Rect2(3, 431, 96, 96),
	Rect2(105, 431, 96, 96),
	Rect2(207, 431, 96, 96),
	Rect2(309, 431, 96, 96),
	Rect2(411, 431, 96, 96),
	Rect2(513, 431, 96, 96),
	Rect2(615, 431, 96, 96),
	Rect2(717, 431, 96, 96),
	Rect2(819, 431, 96, 96),
	Rect2(921, 431, 96, 96),
	Rect2(1023, 431, 96, 96),
	Rect2(1125, 431, 96, 96),
	Rect2(1227, 431, 96, 96),
	Rect2(1329, 431, 96, 96),
	Rect2(1431, 431, 96, 96),
	Rect2(1533, 431, 96, 96),
	Rect2(1635, 431, 96, 96),
	Rect2(1737, 431, 96, 96),
	Rect2(1839, 431, 96, 96),
	Rect2(1941, 431, 96, 96),
	Rect2(3, 533, 96, 96),
	Rect2(105, 533, 96, 96),
	Rect2(207, 533, 96, 96),
	Rect2(309, 533, 96, 96),
	Rect2(411, 533, 96, 96),
	Rect2(513, 533, 96, 96),
	Rect2(615, 533, 96, 96),
	Rect2(917, 3, 256, 256),
	Rect2(1179, 3, 256, 256),
	Rect2(1441, 3, 256, 256),
	Rect2(951, 533, 128, 48),
]

const NAMES := {
	"beam": 0,
	"bolt": 1,
	"cloud0": 2,
	"cloud1": 3,
	"core": 4,
	"debris0": 5,
	"debris1": 6,
	"debris2": 7,
	"disc": 8,
	"glow": 9,
	"ic_all": 10,
	"ic_attack": 11,
	"ic_cap": 12,
	"ic_check": 13,
	"ic_close": 14,
	"ic_coin": 15,
	"ic_command": 16,
	"ic_crown": 17,
	"ic_cut": 18,
	"ic_dome": 19,
	"ic_em_dominat": 20,
	"ic_em_union": 21,
	"ic_em_vael": 22,
	"ic_energy": 23,
	"ic_engine": 24,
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
	"ic_mine": 36,
	"ic_mining": 37,
	"ic_ore": 38,
	"ic_pause": 39,
	"ic_planet": 40,
	"ic_reactor": 41,
	"ic_retreat": 42,
	"ic_select": 43,
	"ic_shield": 44,
	"ic_ship": 45,
	"ic_small": 46,
	"ic_speed": 47,
	"ic_star": 48,
	"ic_strike": 49,
	"ic_supply": 50,
	"ic_surge": 51,
	"ic_swords": 52,
	"ic_tower": 53,
	"ic_volley": 54,
	"ic_weapon": 55,
	"ic_yard": 56,
	"ring": 57,
	"shield": 58,
	"shock": 59,
	"trail": 60,
}
