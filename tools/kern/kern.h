#pragma once
// Rechenkern für große Schlachten. Rechnet dieselben Regeln wie scripts/sim/battle_sim.gd, nur viel schneller:
// Er liest und schreibt die Variablen der GDScript-Objekte (Unit, ShipDef, TeamState ...) direkt im Speicher.
// Ohne den Kern, etwa auf dem Handy, rechnet das Spiel alles in GDScript. Beide müssen zusammenpassen:
// Wer eine Regel in battle_sim.gd ändert, die auch hier steht, ändert beide und erhöht VERSION.

#include "core/math/random_number_generator.h"
#include "core/object/ref_counted.h"
#include "core/templates/hash_map.h"
#include "core/templates/local_vector.h"
#include "core/variant/variant_internal.h"

#include "kern_fields.h"

class Kern : public RefCounted {
	GDCLASS(Kern, RefCounted);

public:
	static const int VERSION = 4;

private:
	struct Weapon {
		Object *o = nullptr;
		int kind = 0;
		double damage = 0, cooldown = 0, burst_gap = 0, reach = 0, shot_speed = 1, tube = 0;
		int burst = 1;
		bool secondary = false;
		float versus[4] = { 1, 1, 1, 1 };
		LocalVector<Vector2> mounts;
	};
	struct Module {
		int kind = 0;
		double time = 0, reach = 0, power = 1, armor = 0;
		Variant id;
		bool aimed = false;
	};
	struct Def {
		Object *o = nullptr;
		int role = 0, duty = 0, tier = 0, row = 0, supply = 1, count = 1, wing_max = 0;
		bool tempo = true, mega = false, mends = false, stealth = false, has_wing = false;
		double speed = 0, turn = 0, length = 0, radius = 0, beam = 0, sight = 0, evasion = 0, regen = 0, aura = 0, wing_interval = 0;
		double reach = 0, fight = 300;
		LocalVector<Weapon> weapons;
		LocalVector<Module> modules;
		int pic = -1, odd = 0;   // Bildnummer; 1 und 2: Asteroid und Spore des Schwarms, die zeichnet das Spiel selbst
	};
	struct Ent {
		Object *o = nullptr;
		Variant *m = nullptr;
		const Def *d = nullptr;
		int id = 0, side = 0, team = 0;
	};
	struct Spot {
		float x, y;
		Ent *e;
	};
	struct Grid {
		int cols = 1, rows = 1;
		float cell = 400;
		LocalVector<uint32_t> start;
		LocalVector<Spot> item;
		_ALWAYS_INLINE_ int cx(float x) const { return CLAMP(int(x / cell), 0, cols - 1); }
		_ALWAYS_INLINE_ int cy(float y) const { return CLAMP(int(y / cell), 0, rows - 1); }
	};
	struct Team {
		Variant *m = nullptr;
		Object *o = nullptr;
		int side = 0;
		double tempo = 1, damage = 1, charge = 1;
		int yard = 1;
		bool guarded = false, quick = false, wit = false, steady = false;
	};
	struct Meet {   // was sich beim Ausweichen schnell lesen lassen muss
		Vector2 p, v, fore, keel;
		float spine, reach, beam, w, slow;
		bool fixed, moored, asleep, still, fighter, touch = false, stuck = false;
		int id, deck = 0, quarter = 0, busy = 0, soft = 0, over = 0;
		Ent *e;
		Vector2 push, dodge;
		double room, rot = 0, helm = 0, turn = 0, lift = 0;
	};
	struct Berth {   // ein Schiff, das still liegt
		Vector2 p, keel;
		float spine, beam;
		Ent *e;
	};
	struct Post {
		Vector2 p;
		int side;
	};
	struct Eye {
		Vector2 p;
		float r2;
		int side;
	};
	struct Fog {
		Vector2 p;
		float r2;
		int kind;
	};
	struct Sun {
		Vector2 p;
		float r;
	};
	struct Net {
		Vector2 a, b;
		int side;
	};

	struct Jet {
		float x, y, r;
	};
	struct Turret {
		float x, y, z, size, rest;
		int pic;
	};
	struct Model {
		float ratio = 1;
		LocalVector<Jet> jets;
		LocalVector<Turret> turrets;
	};
	struct Pen {   // schreibt in den Puffer eines SpriteBatch
		Variant *m = nullptr;
		float *w = nullptr;
		int64_t *n = nullptr;
		int64_t cap = 0;
	};
	enum { GLOW, SHIPS, SHOTS, BARS, HAZE, PENS };

	Object *sim = nullptr;
	Variant *S = nullptr;
	bool ready = false;
	SimFields SF;
	UnitFields UF;
	TeamFields TF;
	PointFields PF;
	MissionFields MF;
	FogFields GF;
	PenFields NF;
	HashMap<Object *, Def *> defs;
	LocalVector<Ent> ents;
	LocalVector<Ent *> late;   // Schiffe, die erst mitten im Schritt dazukamen
	LocalVector<Team> teams;
	LocalVector<Grid> grids;   // je Seite
	LocalVector<float> far_sight;   // je Seite die größte Sichtweite
	LocalVector<Berth> moored;
	LocalVector<int> lying;   // Nummern der Liegenden, nur bei jedem dritten Schritt neu gesucht wie in _separate()
	LocalVector<Sun> suns;
	LocalVector<Net> nets;
	Object *swarm = nullptr;
	bool walls = false;
	Dictionary beside;
	RandomNumberGenerator *rng = nullptr;
	double now = 0, step = 1.0 / 30.0;
	int64_t tick = 0;
	Rect2 bounds;
	LocalVector<uint32_t> _count;
	LocalVector<int> _cellno;
	LocalVector<Berth *> _near;
	LocalVector<float> _need;

	double k_space, k_look, k_ease_in, k_ease_out, k_wish, k_helm, k_around, k_aside, k_pilot, k_bend, k_far, k_clear, k_lift, k_sidle, k_decks, k_few, k_drift, k_cruise, k_aura, k_rear, k_bow, k_hide, k_cell, k_sight;
	double k_stars[3], k_part_at[4], k_part_hp[4], k_mend, k_picked, k_spared, k_adrift, k_last_guns;
	int e_shot, e_hit, e_shield, e_beam, e_jump, e_star, e_break;

	// Zum Zeichnen, siehe paint.cpp
	LocalVector<Model> models;
	LocalVector<Vector2> sizes;
	LocalVector<Color> c_shot, c_trail, c_warp, c_bar;
	LocalVector<int> skins;
	Color c_gold;
	int a_bolt = 0, a_core = 0, a_glow = 0, a_ring = 0, a_trail = 0, a_star = 0, a_engine = 0, a_weapon = 0, a_shield = 0, a_wing = 0, rocket = 0, ghost = 1024, skin = 100;
	Pen pen[PENS];
	static constexpr int LAYERS = 29;   // sieben Höhen mit je vier Größen, darüber die Jäger
	LocalVector<Object *> layer[LAYERS];
	LocalVector<uint8_t> _haze;
	bool inked = false;

	static Variant *_raw(Object *o);
	static Object *_obj(const Variant &v);
	const Def *_def(Object *o);
	void _sync();
	void _teams();
	void _surroundings();
	void _build(Grid &g, float cell, int side);
	Ent *_ent(Object *o);
	Ent *_ent(const Variant &v);
	_ALWAYS_INLINE_ bool _valid(const Ent &u, const Ent *t) const;
	void _ev(int kind, Vector2 p, double a = 0, double b = 0, double c = 0);
	Variant _script(const StringName &name, const Variant &a);
	template <typename F>
	void _each(int side, Vector2 p, float r, F f);

	bool _spotted(Ent &u, int side, bool hidden, const LocalVector<Eye> &eyes, const LocalVector<Post> &posts);
	void _pair(Meet &a, Meet &b);
	void _swerve(Meet &u, const Meet &o, Vector2 to, Vector2 off, double k, double t);
	Vector2 _between(Vector2 p, Vector2 ha, Vector2 hb) const;
	void _step(Ent &u);
	void _ship(Ent &u);
	bool _modules(Ent &u);
	bool _wants(Ent &u, int i, const Module &m);
	void _acquire(Ent &u);
	bool _rigid(const Ent &u) const;
	void _acquire_near(Ent &u);
	void _find(Ent &u, double look);
	void _fly(Ent &u, Vector2 dest, double cap, double dist, bool arrive);
	void _brake(Ent &u, double face);
	void _advance(Ent &u);
	void _pilot(Ent &u, Vector2 dest, double dist);
	void _meet(Meet &a, Meet &b, bool ahead);
	double _hulls(const Meet &a, const Meet &b, Vector2 p, double t) const;
	void _climb(Meet &x);
	bool _march(Ent &u, Vector2 dest, double tempo);
	int settled = 0;
	double _run_free(const Ent &u, Vector2 dir, double far, double least);
	Vector2 _berth(Ent &u);
	bool _homeward(Ent &u);
	void _weapons(Ent &u);
	void _shoot(Vector2 from, Ent *t, const Weapon &w, int team, double factor, Ent *by);
	bool _gone(const Ent &u, int part) const;
	double _limp(const Ent &u) const;
	int _aimed(Ent *u, const Ent &t);
	Vector2 _part(const Ent &t, int part) const;
	double _wound(Ent &t, double dmg, int zone, bool rear);
	void _damage(Ent *t, double dmg, int by, Vector2 from, Ent *who);
	void _learn(Ent *u, double dmg);
	bool _escaping(const Ent &u) const;
	static constexpr double k_edge = 50.0;   // StarSystem.HEAT
	Vector2 _around_sun(Vector2 p, Vector2 dest, double pad) const;
	Vector2 _off_sun(Vector2 p, double pad) const;

	void _open();
	_ALWAYS_INLINE_ void _put(Pen &b, float pic, Vector2 p, double rot, float w, float h, const Color &c, float y = 0, float z = 0, float q = 0);
	_ALWAYS_INLINE_ void _sprite(Pen &b, int pic, Vector2 p, double rot, float w, const Color &c);
	void _hull(int pic, Vector2 p, double rot, float w, const Color &c, float flash, float harm, double gaze, double trained, const Vector2 *at, float least, int lost);
	void _jets(const Ent &u, Vector2 p, double rot, int pic, double go, double fade, double clock, double zoom);
	void _call(Object *view, const StringName &name, const Variant *a, const Variant *b = nullptr, const Variant *c = nullptr, const Variant *d = nullptr, const Variant *e = nullptr, const Variant *f = nullptr);
	bool _clear(const Variant *fog, Vector2 p) const;
	int _cell(Vector2 p) const { return tiles[CLAMP(int(p.x / 110.0), 0, tile_cols - 1) + CLAMP(int(p.y / 110.0), 0, tile_rows - 1) * tile_cols]; }
	bool _map();
	PackedInt32Array tiles;
	int tile_cols = 0, tile_rows = 0;

protected:
	static void _bind_methods();

public:
	static int version() { return VERSION; }
	bool start(Object *p_sim);
	void sight(int phase);
	void separate();
	void units();
	void shots();
	bool sweep();
	void find(Object *u, double look);
	Array around(Object *u, double r);
	bool ink(const Dictionary &look);
	void paint(Object *view, const Array &pens, double k, double dt, double clock, double zoom, const Rect2 &rect, bool fx);
	void glean(const Rect2 &rect);
	Array tally(int most);
	void blips(const RID &item, Vector2 at, double k, const PackedColorArray &tones, const Color &picked);
	Dictionary fleets();
	bool light(int turn);
	PackedFloat32Array presence(const PackedVector2Array &mids, const PackedFloat32Array &rings);
	Array supply(int team);
	~Kern();
};
