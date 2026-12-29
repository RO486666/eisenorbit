#include "kern_macros.h"

#include "core/math/geometry_2d.h"


static const int GUN = 0;
static const int SWARM_TEAM = 1;
static const double POST = 340.0, NET = 620.0;

bool look_up(Object *o, const char *const *names, int *at, int n) {
	ScriptInstance *si = o ? o->get_script_instance() : nullptr;
	if (!si) {
		return false;
	}
	Ref<GDScript> gd = si->get_script();
	if (gd.is_null()) {
		return false;
	}
	const auto &mi = gd->debug_get_member_indices();
	for (int i = 0; i < n; i++) {
		auto it = mi.find(StringName(names[i]));
		if (!it) {
			print_line(String("Kern: Es fehlt ") + names[i]);
			return false;
		}
		at[i] = it->value.index;
	}
	return true;
}

#define F(n) #n,
static const char *const SIM_NAMES[] = { SIM_FIELDS };
static const char *const UNIT_NAMES[] = { UNIT_FIELDS };
static const char *const TEAM_NAMES[] = { TEAM_FIELDS };
static const char *const POINT_NAMES[] = { POINT_FIELDS };
static const char *const MISSION_NAMES[] = { MISSION_FIELDS };
#undef F

// Vor dem Gefecht: Plätze der Variablen und die Festwerte der Regeln lesen. Falsch heißt: Das Spiel rechnet selbst.
bool Kern::start(Object *p_sim) {
	ready = false;
	sim = p_sim;
	S = _raw(sim);
	if (!S || !LOOK_UP(sim, SIM_NAMES, SF)) {
		return false;
	}
	Array us = SIM_A(units);
	Array ts = SIM_A(teams);
	if (us.is_empty() || ts.is_empty() || !LOOK_UP(us[0].get_validated_object(), UNIT_NAMES, UF) || !LOOK_UP(ts[0].get_validated_object(), TEAM_NAMES, TF)) {
		return false;
	}
	Ref<GDScript> gd = sim->get_script_instance()->get_script();
	const HashMap<StringName, Variant> &c = gd->get_constants();
	struct {
		const char *name;
		double *at;
	} want[] = { { "SPACE", &k_space }, { "LOOK", &k_look }, { "EASE_IN", &k_ease_in }, { "EASE_OUT", &k_ease_out }, { "WISH", &k_wish }, { "HELM", &k_helm }, { "AROUND", &k_around },
		{ "ASIDE", &k_aside }, { "PILOT", &k_pilot }, { "BEND", &k_bend }, { "FAR", &k_far }, { "CLEAR", &k_clear }, { "LIFT", &k_lift }, { "SIDLE", &k_sidle }, { "DECKS", &k_decks }, { "FEW", &k_few }, { "DRIFT", &k_drift }, { "CRUISE", &k_cruise }, { "AURA", &k_aura }, { "REAR", &k_rear }, { "BOW", &k_bow },
		{ "MEND", &k_mend }, { "PICKED", &k_picked }, { "SPARED", &k_spared }, { "ADRIFT", &k_adrift }, { "LAST_GUNS", &k_last_guns },
		{ "HIDE_SIGHT", &k_hide }, { "CELL", &k_cell }, { "PLANET_SIGHT", &k_sight }, { "STEP", &step } };
	for (auto &w : want) {
		if (!c.has(w.name)) {
			return false;
		}
		*w.at = c[w.name];
	}
	Array st = c["STARS"];
	if (st.size() != 3) {
		return false;
	}
	for (int i = 0; i < 3; i++) {
		k_stars[i] = st[i];
	}
	Array part_at = c["PART_AT"], part_hp = c["PART_HP"];
	if (part_at.size() != 4 || part_hp.size() != 4) {
		return false;
	}
	for (int i = 0; i < 4; i++) {
		k_part_at[i] = part_at[i];
		k_part_hp[i] = part_hp[i];
	}
	Dictionary ev = c["Ev"];
	e_shot = ev["SHOT"];
	e_hit = ev["HIT"];
	e_shield = ev["SHIELD_HIT"];
	e_beam = ev["BEAM"];
	e_jump = ev["JUMP"];
	e_star = ev["STAR"];
	e_break = ev["BREAK"];
	rng = Object::cast_to<RandomNumberGenerator>(_obj(S[SF.rng]));
	ready = rng != nullptr;
	return ready;
}

Kern::~Kern() {
	for (KeyValue<Object *, Def *> &kv : defs) {
		memdelete(kv.value);
	}
	for (Ent *e : late) {
		memdelete(e);
	}
}

const Kern::Def *Kern::_def(Object *o) {
	Def **have = defs.getptr(o);
	if (have) {
		return *have;
	}
	Def *d = memnew(Def);
	d->o = o;
	d->role = o->get("role");
	d->duty = o->get("duty");
	d->tier = o->get("tier");
	d->row = o->get("row");
	d->supply = o->get("supply");
	d->count = o->get("count");
	d->tempo = o->get("tempo");
	d->mega = o->get("mega");
	d->mends = o->get("mends");
	d->stealth = o->get("stealth");
	d->speed = o->get("speed");
	d->turn = o->get("turn");
	d->length = o->get("length");
	d->radius = o->get("radius");
	d->beam = o->get("beam");
	d->sight = o->get("sight");
	d->evasion = o->get("evasion");
	d->regen = o->get("regen");
	d->aura = o->get("aura");
	d->wing_max = o->get("wing_max");
	d->wing_interval = o->get("wing_interval");
	d->has_wing = o->get("wing").get_validated_object() != nullptr;
	d->reach = o->call("reach");
	d->fight = o->call("fight_distance");
	Array ws = o->get("weapons");
	for (int i = 0; i < ws.size(); i++) {
		Object *w = ws[i].get_validated_object();
		Weapon x;
		x.o = w;
		x.kind = w->get("kind");
		x.damage = w->get("damage");
		x.cooldown = w->get("cooldown");
		x.burst = w->get("burst");
		x.burst_gap = w->get("burst_gap");
		x.reach = w->get("reach");
		x.shot_speed = w->get("shot_speed");
		x.secondary = w->get("secondary");
		x.tube = w->get("tube");
		PackedFloat32Array vs = w->get("versus");
		for (int k = 0; k < MIN(4, (int)vs.size()); k++) {
			x.versus[k] = vs[k];
		}
		PackedVector2Array ms = w->get("mounts");
		for (int k = 0; k < ms.size(); k++) {
			x.mounts.push_back(ms[k]);
		}
		if (x.mounts.is_empty()) {
			x.mounts.push_back(Vector2());
		}
		d->weapons.push_back(x);
	}
	Array mo = o->get("modules");
	for (int i = 0; i < mo.size(); i++) {
		Object *w = mo[i].get_validated_object();
		Module x;
		x.kind = w->get("kind");
		x.time = w->get("time");
		x.reach = w->get("reach");
		x.power = w->get("power");
		x.armor = w->get("armor");
		x.id = w->get("id");
		x.aimed = w->call("aimed");
		d->modules.push_back(x);
	}
	String id = o->get("id");
	d->odd = id == "pod" ? 1 : (id == "spore" ? 2 : 0);
	defs[o] = d;
	return d;
}

// ------------------------------------------------------------------ Überblick

void Kern::_build(Grid &g, float cell, int side) {
	Vector2 size = *VI::get_vector2(&S[SF.size]);
	g.cell = cell;
	g.cols = MAX(1, int(size.x / cell) + 1);
	g.rows = MAX(1, int(size.y / cell) + 1);
	g.start.resize(g.cols * g.rows + 1);
	for (uint32_t &x : g.start) {
		x = 0;
	}
	_cellno.resize(ents.size());
	uint32_t n = 0;
	for (uint32_t i = 0; i < ents.size(); i++) {
		Ent &e = ents[i];
		if (e.side != side || !BO(e, alive)) {
			_cellno[i] = -1;
			continue;
		}
		Vector2 p = V2(e, pos);
		_cellno[i] = g.cx(p.x) + g.cy(p.y) * g.cols;
		g.start[_cellno[i] + 1]++;
		n++;
	}
	for (int i = 0; i < g.cols * g.rows; i++) {
		g.start[i + 1] += g.start[i];
	}
	g.item.resize(n);
	_count.resize(g.cols * g.rows);
	for (uint32_t &x : _count) {
		x = 0;
	}
	for (uint32_t i = 0; i < ents.size(); i++) {
		int c = _cellno[i];
		if (c >= 0) {
			Vector2 p = V2(ents[i], pos);
			g.item[g.start[c] + _count[c]++] = Spot{ (float)p.x, (float)p.y, &ents[i] };
		}
	}
}

// Ruft f für alles dieser Seite in den Feldern rund um p. f prüft den Abstand selbst und liefert true zum Aufhören.
template <typename Fn>
void Kern::_each(int side, Vector2 p, float r, Fn f) {
	const Grid &g = grids[side];
	int x0 = g.cx(p.x - r), x1 = g.cx(p.x + r), y0 = g.cy(p.y - r), y1 = g.cy(p.y + r);
	for (int y = y0; y <= y1; y++) {
		const uint32_t a = g.start[y * g.cols + x0], b = g.start[y * g.cols + x1 + 1];
		for (uint32_t i = a; i < b; i++) {
			if (f(g.item[i])) {
				return;
			}
		}
	}
}

void Kern::_sync() {
	for (Ent *e : late) {
		memdelete(e);
	}
	late.clear();
	const Array &us = SIM_A(units);
	int n = us.size();
	ents.resize(n);
	int sides = SIM_I(sides);
	far_sight.resize(sides);
	for (float &x : far_sight) {
		x = 0;
	}
	for (int i = 0; i < n; i++) {
		Ent &e = ents[i];
		e.o = _obj(us[i]);
		e.m = _raw(e.o);
		e.d = _def(OB(e, def));
		e.id = IN(e, id);
		e.side = IN(e, side);
		e.team = IN(e, team);
		IN(e, nr) = i;
		far_sight[e.side] = MAX(far_sight[e.side], (float)e.d->sight);
	}
	grids.resize(sides);
	for (int s = 0; s < sides; s++) {
		_build(grids[s], 400.0f, s);
	}
	now = SIM_F(time);
	tick = SIM_I(tick);
}

void Kern::_teams() {
	const Array &ts = SIM_A(teams);
	teams.resize(ts.size());
	for (int i = 0; i < ts.size(); i++) {
		Team &t = teams[i];
		t.o = _obj(ts[i]);
		t.m = _raw(t.o);
		t.side = *VI::get_int(&t.m[TF.side]);
		t.tempo = t.o->call("speed_factor");
		t.damage = t.o->call("damage_factor");
		t.charge = *VI::get_float(&t.m[TF.charge]);
		const Dictionary &ch = *VI::get_dictionary(&t.m[TF.cheats]);
		t.guarded = ch.has("schutz");
		if (ch.has("module")) {
			t.charge = 40.0;
			t.quick = true;
		}
		t.wit = *VI::get_float(&t.m[TF.wit]) >= 1.0;
		t.steady = *VI::get_bool(&t.m[TF.steady]);
	}
}

// Sonnen, Sperren und Wälle: selten viele, darum einfach jedes Mal neu gelesen.
void Kern::_surroundings() {
	bounds = S[SF.bounds];
	suns.clear();
	Object *sys = _obj(S[SF.system]);
	Array ss = sys->get("suns");
	for (int i = 0; i < ss.size(); i++) {
		Array s = ss[i];
		suns.push_back(Sun{ s[0], (float)(double)s[1] });
	}
	nets.clear();
	const Array &ms = SIM_A(missions);
	for (int i = 0; i < ms.size(); i++) {
		Object *o = _obj(ms[i]);
		if (MF.kind < 0 && !LOOK_UP(o, MISSION_NAMES, MF)) {
			continue;
		}
		Variant *m = _raw(o);
		if (*VI::get_bool(&m[MF.firm])) {
			nets.push_back(Net{ *VI::get_vector2(&m[MF.a]), *VI::get_vector2(&m[MF.b]), (int)*VI::get_int(&m[MF.side]) });
		}
	}
	swarm = _obj(S[SF.swarm]);
	walls = false;
	beside = Dictionary();
	if (swarm) {
		bool ok = false;
		Variant w = swarm->get("walls", &ok);
		if (ok && w.get_type() == Variant::ARRAY) {
			walls = !Array(w).is_empty();
			beside = swarm->get("beside");
		}
	}
}

Kern::Ent *Kern::_ent(Object *o) {
	if (!o) {
		return nullptr;
	}
	Variant *m = _raw(o);
	int64_t nr = *VI::get_int(&m[UF.nr]);
	if (nr >= 0 && nr < (int64_t)ents.size() && ents[nr].o == o) {
		return &ents[nr];
	}
	if (nr < -1 && -nr - 2 < (int64_t)late.size() && late[-nr - 2]->o == o) {
		return late[-nr - 2];
	}
	Ent *e = memnew(Ent);
	e->o = o;
	e->m = m;
	e->d = _def(OB(*e, def));
	e->id = IN(*e, id);
	e->side = IN(*e, side);
	e->team = IN(*e, team);
	IN(*e, nr) = -(int64_t)late.size() - 2;
	late.push_back(e);
	return e;
}

_ALWAYS_INLINE_ bool Kern::_valid(const Ent &u, const Ent *t) const {
	return t && BO(*t, alive) && t->side != u.side && (IN(*t, seen) >> u.side & 1);
}

void Kern::_ev(int kind, Vector2 p, double a, double b, double c) {
	PackedFloat32Array &ev = *VI::get_float32_array(&S[SF.events]);
	int n = ev.size();
	ev.resize(n + 6);
	float *w = ev.ptrw() + n;
	w[0] = kind;
	w[1] = p.x;
	w[2] = p.y;
	w[3] = a;
	w[4] = b;
	w[5] = c;
}

Variant Kern::_script(const StringName &name, const Variant &a) {
	const Variant *args[1] = { &a };
	Callable::CallError err;
	return sim->callp(name, args, 1, err);
}

// ------------------------------------------------------------------ Sicht

bool Kern::_spotted(Ent &u, int side, bool hidden, const LocalVector<Eye> &eyes, const LocalVector<Post> &posts) {
	Vector2 p = V2(u, pos);
	for (const Eye &b : eyes) {
		if (b.side == side && p.distance_squared_to(b.p) < b.r2) {
			return true;
		}
	}
	Array &seers = *VI::get_array(&u.m[UF.seers]);
	const float hide = k_hide * k_hide;
	if (side >= seers.size()) {
		return false;
	}
	Variant &seer = seers[side];
	if (Object *so = _obj(seer)) {
		Variant *sm = _raw(so);
		if (*VI::get_bool(&sm[UF.alive]) && VI::get_vector2(&sm[UF.pos])->distance_squared_to(p) < (hidden ? hide : (float)*VI::get_float(&sm[UF.sight2]))) {
			return true;
		}
		seer = Variant();
	}
	Ent *found = nullptr;
	_each(side, p, hidden ? (float)k_hide : far_sight[side], [&](const Spot &s) {
		float dx = s.x - p.x, dy = s.y - p.y;
		if (dx * dx + dy * dy < (hidden ? hide : (float)(s.e->d->sight * s.e->d->sight))) {
			found = s.e;
			return true;
		}
		return false;
	});
	if (found) {
		seer = Variant(found->o);
		return true;
	}
	if (!hidden) {
		for (const Post &c : posts) {
			if (c.side == side && c.p.distance_squared_to(p) < k_sight * k_sight) {
				return true;
			}
		}
	}
	return false;
}

// Wie BattleSim._update_sight. Beginnt den Schritt: Hier entsteht der Überblick, auf dem alles Weitere aufbaut.
void Kern::sight(int phase) {
	if (!ready) {
		return;
	}
	_sync();
	_teams();
	_surroundings();
	LocalVector<Fog> fogs;
	const Array &zs = SIM_A(zones);
	for (int i = 0; i < zs.size(); i++) {
		Object *z = _obj(zs[i]);
		fogs.push_back(Fog{ z->get("pos"), (float)(double)z->get("r2"), (int)z->get("kind") });
	}
	LocalVector<Eye> eyes;
	const Array &ps = SIM_A(probes);
	for (int i = 0; i < ps.size(); i++) {
		Array b = ps[i];
		if ((double)b[0] >= 0.0) {
			double r = b[3];
			eyes.push_back(Eye{ b[1], (float)(r * r), (int)b[2] });
		}
	}
	LocalVector<Post> posts;
	const Array &cps = SIM_A(points);
	for (int i = 0; i < cps.size(); i++) {
		Object *o = _obj(cps[i]);
		if (PF.pos < 0 && !LOOK_UP(o, POINT_NAMES, PF)) {
			break;
		}
		Variant *m = _raw(o);
		int64_t ow = *VI::get_int(&m[PF.owner]);
		if (ow >= 0) {
			posts.push_back(Post{ *VI::get_vector2(&m[PF.pos]), teams[ow].side });
		}
	}
	int sides = SIM_I(sides);
	bool all = teams[0].o && VI::get_dictionary(&teams[0].m[TF.cheats])->has("sicht");
	for (Ent &u : ents) {
		if ((phase >= 0 && u.id % 7 != phase) || u.d->role == STATION || FL(u, warp) > 0.0) {
			continue;
		}
		bool ship = u.d->role == WARSHIP;
		int zone = IN(u, zone);
		if (ship) {
			Vector2 p = V2(u, pos);
			zone = -1;
			for (const Fog &z : fogs) {
				if (z.p.distance_squared_to(p) < z.r2) {
					zone = z.kind;
					break;
				}
			}
			IN(u, zone) = zone;
		}
		bool hidden = ship && FL(u, reveal) <= 0.0 && (u.d->stealth || zone == NEBULA);
		BO(u, hidden) = hidden;
		int64_t mask = all ? 1 : 0;
		for (int s = 0; s < sides; s++) {
			if (s != u.side && _spotted(u, s, hidden, eyes, posts)) {
				mask |= 1 << s;
			}
		}
		IN(u, seen) = mask;
	}
}

// ------------------------------------------------------------------ Ausweichen

Vector2 Kern::_between(Vector2 p, Vector2 ha, Vector2 hb) const {
	Vector2 a, b;
	Geometry2D::get_closest_points_between_segments(-ha, ha, p - hb, p + hb, a, b);
	return a - b;
}

void Kern::_pair(Meet &a, Meet &b) {
	Vector2 p = b.p - a.p;
	Vector2 v = a.v - b.v;
	float reach = a.reach + b.reach + k_space * 2.0;
	float vv = v.length_squared();
	float t = vv > 16.0f ? CLAMP(p.dot(v) / vv, 0.0f, (float)k_look) : 0.0f;
	Vector2 q = p - v * t;
	if (q.length_squared() >= reach * reach) {
		return;
	}
	float wide = a.beam + b.beam;
	double give = b.w / (a.w + b.w);
	if (p.length_squared() < reach * reach) {
		Vector2 n = _between(p, a.keel, b.keel);
		float l = n.length();
		if (l < wide + k_space) {
			n = l > 0.5f ? n / l : (p.length_squared() > 1.0f ? -p.normalized() : dir_of(a.id * 2.4));
			double f = wide + k_space - l;
			f = MIN(f, k_space) * 1.2 + MAX(0.0, f - k_space) * 3.0;
			a.push += n * (f * give);
			b.push -= n * (f * (1.0 - give));
		}
	}
	if (t < 0.05f) {
		return;
	}
	Vector2 m = _between(q, a.keel, b.keel);
	double gap = m.length() - wide;
	double clear = k_space * 2.0;
	if (gap >= clear) {
		return;
	}
	double k = CLAMP(1.0 - gap / clear, 0.0, 1.5) * (1.0 - t / k_look * 0.6);
	_swerve(a, b, p, -q, k * MIN(1.0, give * 1.6), t);
	_swerve(b, a, -p, q, k * MIN(1.0, (1.0 - give) * 1.6), t);
}

// Abstand der Kiele in t Sekunden, b dann bei p. Bis dahin drehen beide zu ihrem Kurs.
double Kern::_hulls(const Meet &a, const Meet &b, Vector2 p, double t) const {
	double ra = a.rot + CLAMP(wrap_pi(a.helm - a.rot), -a.turn * t, a.turn * t);
	double rb = b.rot + CLAMP(wrap_pi(b.helm - b.rot), -b.turn * t, b.turn * t);
	return _between(p, dir_of(ra) * a.spine, dir_of(rb) * b.spine).length();
}

// Zwei Große: Kommen sich die Rümpfe jetzt, gleich oder in FAR Sekunden zu nahe, brauchen sie verschiedene Höhen.
void Kern::_meet(Meet &a, Meet &b, bool ahead) {
	if (a.asleep && b.asleep) {
		return;
	}
	const Vector2 p = b.p - a.p, v = a.v - b.v;
	const float reach = a.reach + b.reach + k_clear;
	float t = k_far;
	if (!ahead) {
		const float vv = v.length_squared();
		t = vv > 16.0f ? CLAMP(p.dot(v) / vv, 0.0f, (float)k_far) : 0.0f;
	}
	const Vector2 q = p - v * t;
	if (q.length_squared() >= reach * reach) {
		return;
	}
	const double wide = a.beam + b.beam + k_clear;
	const bool hit = !ahead && p.length_squared() < reach * reach && _hulls(a, b, p, 0.0) < wide;
	if (!hit && _hulls(a, b, q, MAX(t, 0.9f)) >= wide && (ahead || t < 0.9f || _hulls(a, b, p - v * (t * 0.5f), t * 0.5) >= wide)) {
		return;
	}
	bool first = a.id < b.id;
	if (a.fixed != b.fixed) {
		first = a.fixed;
	} else if (a.moored != b.moored) {
		first = a.moored;
	} else if (!a.moored && a.quarter != b.quarter && Math::cos(a.helm - b.helm) < 0.6) {
		first = a.quarter < b.quarter;
	} else if (a.beam != b.beam) {
		first = a.beam > b.beam;
	}
	Meet &u = first ? b : a, &o = first ? a : b;
	const int D = k_decks;
	const int um = 1 << (int(Math::round(u.lift)) + D), om = 1 << (int(Math::round(o.lift)) + D);
	u.busy |= 1 << (o.deck + D) | om;
	if (u.stuck && (hit || t < 1.2f) && Math::abs(u.lift - o.lift) < 0.6) {   // Letzter Ausweg im größten Gedränge: langsam seitlich vorbei
		const Vector2 right(-u.fore.y, u.fore.x);
		u.push += right * ((u.p - o.p).dot(right) > -2.0f ? k_sidle : -k_sidle);
	}
	if (u.stuck && !o.moored) {   // Der Kleine findet keine Höhe, also macht auch der Große Platz.
		o.busy |= um;
	} else {
		o.soft |= 1 << (u.deck + D) | um;
	}
	if (hit) {
		a.over |= 1 << (int(Math::floor(b.lift)) + D) | 1 << (int(Math::ceil(b.lift)) + D);
		b.over |= 1 << (int(Math::floor(a.lift)) + D) | 1 << (int(Math::ceil(a.lift)) + D);
		u.touch = u.touch || o.moored || o.fixed;
	}
}

// Wählt die Höhe: weg von allen mit Vorfahrt, und zurück auf die Ebene, sobald dort eine Weile Platz ist.
void Kern::_climb(Meet &x) {
	Ent &u = *x.e;
	if (x.fixed) {
		return;
	}
	const int D = k_decks, all = x.busy | x.soft, at = Math::round(x.lift);
	int64_t &deck = IN(u, deck);
	auto shaft = [&](int a, int b) {   // Ist der Weg von Höhe a nach b frei?
		while (a != b) {
			a += b > a ? 1 : -1;
			if (x.over >> (a + D) & 1) {
				return false;
			}
		}
		return true;
	};
	BO(u, stuck) = false;
	if ((x.busy >> (deck + D) & 1) || !shaft(at, deck)) {
		double best = 1e30;
		int pick = 99, side = x.quarter < 2 ? 1 : -1;
		for (int d = -D; d <= D; d++) {
			if ((x.busy >> (d + D) & 1) || !shaft(at, d)) {
				continue;
			}
			double way = Math::abs(d - x.lift) + Math::abs(d) * 0.6 + (all >> (d + D) & 1 ? 0.7 : 0.0) + (d * side < 0 ? 2.0 : 0.0);
			for (int m = MIN(d, at) + 1; m < MAX(d, at); m++) {
				way += 1.5 * (all >> (m + D) & 1);
			}
			if (way < best) {
				best = way;
				pick = d;
			}
		}
		FL(u, calm) = 0.0;
		if (pick < 99) {
			deck = pick;
		} else {   // überall besetzt: warten
			deck = at;
			BO(u, stuck) = true;
			FL(u, room) = MAX(0.1, FL(u, room) - 0.25);
		}
	} else if (deck != 0) {
		bool free = true;
		for (int m = MIN((int64_t)0, deck); m <= MAX((int64_t)0, deck); m++) {
			free = free && (m == deck || !(all >> (m + D) & 1));
		}
		double &calm = FL(u, calm);
		calm = free ? calm + step * 3.0 : 0.0;
		if (calm > k_far) {
			deck = 0;
			calm = 0.0;
		}
	}
	if (x.touch && x.moored && !OB(u, target) && !OB(u, mission) && (IN(u, order) == IDLE || IN(u, order) == MOVE)) {
		double &jam = FL(u, jam);
		jam += step * 3.0;
		if (jam > 1.0 && settled < 2) {   // liegt über einem anderen: daneben ist auch noch Platz
			settled++;
			jam = -2.0;
			static const StringName s_settle("_settle");
			_script(s_settle, Variant(u.o));
		}
	}
}

void Kern::_swerve(Meet &u, const Meet &o, Vector2 to, Vector2 off, double k, double t) {
	bool ahead = to.dot(u.fore) > 0.0f;
	if (!o.still && u.fore.dot(o.fore) > 0.7f) {
		if (ahead) {
			u.room = MIN(u.room, CLAMP(t / 2.0, 0.5, 1.0));
		}
		return;
	}
	Vector2 right(-u.fore.y, u.fore.x);
	double side = off.dot(right) > -u.beam * 0.5f ? 1.0 : -1.0;
	u.dodge += right * (side * k * (o.still ? k_around : k_aside));
	if (o.still && ahead) {
		u.room = MIN(u.room, CLAMP(t / 1.5, 0.35, 1.0));
	}
}

void Kern::separate() {
	if (!ready || tick % 3 != 0) {
		return;
	}
	if ((int)ents.size() != SIM_A(units).size()) {
		_sync();
	}
	static thread_local LocalVector<Meet> all;
	static thread_local LocalVector<uint32_t> order;
	all.clear();
	lying.clear();
	settled = 0;
	bool rouse = tick % 12 == 0;   // Wer still liegt und niemanden berührt, wird untereinander nur jedes vierte Mal geprüft.
	for (Ent &u : ents) {
		if (u.d->role == DRONE || FL(u, warp) > 0.0) {
			continue;
		}
		Meet x;
		x.e = &u;
		x.id = u.id;
		x.p = V2(u, pos);
		Vector2 vel = V2(u, vel);
		x.v = vel.lerp(V2(u, wish), k_wish);
		x.fore = dir_of(FL(u, rot));
		x.spine = FL(u, spine);
		x.keel = x.fore * x.spine;
		x.reach = FL(u, reach_own);
		x.beam = u.d->beam;
		x.w = u.d->radius * u.d->radius;
		x.fixed = u.d->speed <= 0.0;
		x.moored = BO(u, moored);
		if (x.moored && u.d->row != 0) {
			lying.push_back(u.id);
		}
		x.fighter = u.d->row == 0;
		x.still = vel.length_squared() < 225.0f;
		x.push = V2(u, push);
		if (!x.fighter) {
			x.rot = FL(u, rot);
			x.helm = FL(u, helm);
			x.turn = u.d->turn;
			x.deck = IN(u, deck);
			x.lift = FL(u, lift);
			x.stuck = BO(u, stuck);
			x.quarter = int(Math::fposmod(x.helm - 0.6, Math::TAU) / (Math::PI * 0.5)) & 3;
			IN(u, quarter) = x.quarter;
			V2(u, wish) = x.v;
			// Wer still und allein liegt, wird mit anderen Liegenden nur jedes vierte Mal geprüft.
			x.asleep = x.moored && !rouse && x.deck == 0 && IN(u, busy) == 0 && Math::abs(wrap_pi(x.rot - x.helm)) < 0.02;
			if (x.asleep) {
				x.over = IN(u, over);
			}
		} else {
			x.asleep = false;
		}
		BO(u, asleep) = x.asleep;
		x.room = MIN(1.0, FL(u, room) + 0.08);
		all.push_back(x);
	}
	Vector2 size = *VI::get_vector2(&S[SF.size]);
	// Jäger unter sich, alle anderen unter sich, dazu dort, wo sie in FAR Sekunden sind
	for (int pass = 0; pass < (tick % 6 == 0 ? 3 : 2); pass++) {
		const bool ahead = pass == 2;
		auto pair = [&](Meet &a, Meet &b) {
			if (pass == 0) {
				_pair(a, b);
			} else {
				_meet(a, b, ahead);
			}
		};
		float cell = pass == 0 ? 70.0f : k_cell;
		int cols = MAX(1, int(size.x / cell) + 1), rows = MAX(1, int(size.y / cell) + 1);
		_count.resize(cols * rows + 1);
		for (uint32_t &x : _count) {
			x = 0;
		}
		_cellno.resize(all.size());
		uint32_t n = 0;
		for (uint32_t i = 0; i < all.size(); i++) {
			_cellno[i] = -1;
			if (all[i].fighter == (pass == 0)) {
				const Vector2 at = ahead ? all[i].p + all[i].v * k_far : all[i].p;
				_cellno[i] = CLAMP(int(at.x / cell), 0, cols - 1) + CLAMP(int(at.y / cell), 0, rows - 1) * cols;
				_count[_cellno[i] + 1]++;
				n++;
			}
		}
		for (int i = 0; i < cols * rows; i++) {
			_count[i + 1] += _count[i];
		}
		order.resize(n);
		static thread_local LocalVector<uint32_t> fill;
		fill.resize(cols * rows);
		for (uint32_t &x : fill) {
			x = 0;
		}
		for (uint32_t i = 0; i < all.size(); i++) {
			if (_cellno[i] >= 0) {
				order[_count[_cellno[i]] + fill[_cellno[i]]++] = i;
			}
		}
		for (int c = 0; c < cols * rows; c++) {
			uint32_t a0 = _count[c], a1 = _count[c + 1];
			if (a0 == a1) {
				continue;
			}
			int cx = c % cols, cy = c / cols;
			for (uint32_t i = a0; i < a1; i++) {
				Meet &a = all[order[i]];
				for (uint32_t j = i + 1; j < a1; j++) {
					pair(a, all[order[j]]);
				}
				if (cx + 1 < cols) {
					for (uint32_t j = _count[c + 1]; j < _count[c + 2]; j++) {
						pair(a, all[order[j]]);
					}
				}
				if (cy + 1 < rows) {
					int left = MAX(0, cx - 1), right = MIN(cols - 1, cx + 1);
					for (uint32_t j = _count[left + (cy + 1) * cols]; j < _count[right + (cy + 1) * cols + 1]; j++) {
						pair(a, all[order[j]]);
					}
				}
			}
		}
	}
	for (Meet &x : all) {
		Ent &u = *x.e;
		V2(u, push) = x.push;
		V2(u, dodge) = x.dodge;
		FL(u, room) = x.room;
		if (!x.fighter) {
			IN(u, busy) = x.busy;
			IN(u, soft) = x.soft;
			IN(u, over) = x.over;
			BO(u, touch) = x.touch;
		}
	}
	for (Meet &x : all) {
		if (!x.fighter && ((x.busy | x.soft) || x.deck || x.stuck)) {
			_climb(x);
		}
	}
	// Weich ins Ausweichen hinein und noch weicher wieder heraus, sonst zappeln sie.
	for (Ent &u : ents) {
		if (u.d->row != 0) {
			continue;
		}
		Vector2 dodge = V2(u, dodge), &steer = V2(u, steer);
		if (dodge != Vector2() || steer != Vector2()) {
			steer = steer.lerp(dodge, dodge.length_squared() > steer.length_squared() ? k_ease_in : k_ease_out);
			if (steer.length_squared() < 0.0004f) {
				steer = Vector2();
			}
		}
	}
}

// ------------------------------------------------------------------ Schiffe

void Kern::units() {
	if (!ready) {
		return;
	}
	if ((int)ents.size() != SIM_A(units).size()) {
		_sync();
	}
	_teams();
	moored.clear();
	uint32_t at = 0;   // beide Listen sind nach der Nummer geordnet
	for (Ent &u : ents) {
		while (at < lying.size() && lying[at] < u.id) {
			at++;
		}
		if (at < lying.size() && lying[at] == u.id && BO(u, moored)) {
			float s = FL(u, spine);
			moored.push_back(Berth{ V2(u, pos), dir_of(FL(u, rot)) * s, s, (float)u.d->beam, &u });
		}
	}
	for (uint32_t i = 0; i < ents.size(); i++) {
		if (BO(ents[i], alive)) {
			_step(ents[i]);
		}
	}
	for (int i = ents.size(); i < SIM_A(units).size(); i++) {   // eben gestartete Jäger
		Ent *u = _ent(_obj(SIM_A(units)[i]));
		if (BO(*u, alive)) {
			_step(*u);
		}
	}
}

void Kern::_step(Ent &u) {
	V2(u, prev_pos) = V2(u, pos);
	FL(u, prev_rot) = FL(u, rot);
	double &warp = FL(u, warp);
	if (warp > 0.0) {
		warp -= step;
		if (warp <= 0.0) {
			warp = 0.0;
			V2(u, vel) = dir_of(FL(u, rot)) * MIN(160.0, u.d->speed);
			_ev(e_jump, V2(u, pos), u.d->length, u.team, BO(u, warp_seen) ? FL(u, rot) : 99.0);
		}
		return;
	}
	FL(u, flash) = MAX(0.0, FL(u, flash) - step * 5.0);
	FL(u, reveal) = MAX(0.0, FL(u, reveal) - step);
	double hull_max = FL(u, hull_max);
	if (u.d->regen > 0.0 && FL(u, hull) < hull_max && FL(u, building) <= 0.0) {
		FL(u, hull) = MIN(hull_max, FL(u, hull) + hull_max * u.d->regen * step);
	}
	double shield_max = FL(u, shield_max);
	if (shield_max > 0.0) {
		if (FL(u, shield_wait) > 0.0) {
			FL(u, shield_wait) -= step;
		} else if (FL(u, shield) < shield_max && IN(u, broke) != SHIELD && !_gone(u, P_SHIELD)) {
			FL(u, shield) = MIN(shield_max, FL(u, shield) + shield_max * 0.05 * *VI::get_float(&teams[u.team].m[TF.charge]) * step);
		}
	}
	if (IN(u, broke) != INTACT) {
		FL(u, broke_t) -= step;
		if (FL(u, broke_t) <= 0.0) {
			IN(u, broke) = INTACT;
		}
	}
	if (IN(u, lost) != 0) {
		FL(u, mend_t) -= step;
		if (FL(u, mend_t) <= 0.0) {
			FL(u, mend_t) = k_mend;
			for (int z = 0; z < 4; z++) {
				if (_gone(u, z)) {
					IN(u, lost) &= ~(1 << z);
					F32(u, parts).ptrw()[z] = 0.6f;
					_ev(e_break, _part(u, z), u.d->length, u.team, 20 + z);
					break;
				}
			}
		}
	}
	static const StringName s_drone("_step_drone"), s_station("_step_station"), s_tower("_step_tower"), s_freight("_kern_freight");
	switch (u.d->role) {
		case DRONE:
			_script(s_drone, Variant(u.o));
			break;
		case STATION:
			_script(s_station, Variant(u.o));
			break;
		case FREIGHT:
			{
				Variant a(u.o);
				const Variant *args[1] = { &a };
				Callable::CallError err;
				if (bool(sim->callp(s_freight, args, 1, err))) {   // Der Händler weiß, wohin. Der Weg dorthin wird hier gerechnet.
					_fly(u, V2(u, goal), u.d->speed, Math::INF, false);
				}
			}
			break;
		case TOWER:
			if (u.d->duty != GUN || FL(u, building) > 0.0) {
				_script(s_tower, Variant(u.o));
				break;
			}
			if (FL(u, shield_wait) <= 0.0 && FL(u, hull) < hull_max) {
				FL(u, hull) = MIN(hull_max, FL(u, hull) + hull_max * 0.006 * step);
			}
			_acquire(u);
			if (Ent *t = _ent(OB(u, target))) {
				double most = u.d->turn * step;
				FL(u, rot) += CLAMP(wrap_pi((V2(*t, pos) - V2(u, pos)).angle() - FL(u, rot)), -most, most);
			}
			_weapons(u);
			break;
		default:
			_ship(u);
	}
}

bool Kern::_escaping(const Ent &u) const {
	return FL(u, shield_wait) > 0.0 && (IN(u, order) == RETREAT || (IN(u, order) == MOVE && !BO(u, engage)));
}

// Module laden und wirken lassen. Was selten vorkommt, macht das Skript. Falsch: Das Schiff ist gerade abgesprungen.
bool Kern::_modules(Ent &u) {
	static const StringName s_all("_kern_modules"), s_act("_kern_act"), s_try("_kern_try"), s_hangar("_kern_hangar");
	int n = u.d->modules.size();
	if (F32(u, mod_cd).size() != n || F32(u, mod_on).size() != n) {
		_script(s_all, Variant(u.o));
		return FL(u, warp) <= 0.0;
	}
	double charge = teams[u.team].charge;
	FL(u, swift) = 1.0;
	FL(u, rapid) = 1.0;
	FL(u, armor) = 0.0;
	Callable::CallError err;
	for (int i = 0; i < n; i++) {
		const Module &m = u.d->modules[i];
		if (F32(u, mod_cd)[i] > 0.0f) {
			F32(u, mod_cd).ptrw()[i] -= step * charge;
		}
		if (F32(u, mod_on)[i] > 0.0f) {
			if (m.kind == M_BOOST) {
				F32(u, mod_on).ptrw()[i] -= step;
				FL(u, swift) = m.power;
				FL(u, armor) = m.armor;
			} else if (m.kind == M_BARRAGE) {
				F32(u, mod_on).ptrw()[i] -= step;
				FL(u, rapid) = m.power;
			} else {
				Variant a(u.o), b(i);
				const Variant *args[2] = { &a, &b };
				sim->callp(s_act, args, 2, err);
			}
		}
		if (m.kind == M_HANGAR && !_gone(u, P_HANGAR)) {
			double left = FL(u, wing_t) - step;
			if (IN(u, launching) > 0 && left <= 0.0) {
				_script(s_hangar, Variant(u.o));
			} else {
				FL(u, wing_t) = left;
				if (IN(u, launching) <= 0 && left <= 0.0 && IN(u, bay) + IN(u, wing_n) < u.d->wing_max) {
					IN(u, bay) += 1;
					IN(u, landed) = MAX((int64_t)0, IN(u, landed) - 1);
					FL(u, wing_t) = IN(u, landed) > 0 ? 2.2 : u.d->wing_interval / 3.0;
				}
			}
		}
	}
	if ((tick + u.id) % 14 == 0) {
		const Dictionary &manual = *VI::get_dictionary(&teams[u.team].m[TF.manual]);
		for (int i = 0; i < n; i++) {
			const Module &m = u.d->modules[i];
			if (F32(u, mod_cd)[i] <= 0.0f && !m.aimed && !manual.has(m.id) && _wants(u, i, m)) {
				Variant a(u.o), b(i);
				const Variant *args[2] = { &a, &b };
				sim->callp(s_try, args, 2, err);
			}
		}
	}
	return FL(u, warp) <= 0.0;
}

// Wie Modules.wants, aber nur als Vorauswahl: Wer hier durchfällt, braucht das Skript nicht zu fragen.
bool Kern::_wants(Ent &u, int i, const Module &m) {
	Ent *t = _ent(OB(u, target));
	Vector2 p = V2(u, pos);
	double far = t ? V2(*t, pos).distance_to(p) : (double)Math::INF;
	const float r2 = m.reach * m.reach;
	switch (m.kind) {
		case M_BOOST:
			return _escaping(u) || (t && t->d->speed > 0.0 && far > u.d->reach * 1.15 && far < u.d->reach + 650.0);
		case M_BARRAGE:
			return t && far < u.d->reach && (t->d->tier > SMALL || u.d->tier == SMALL);
		case M_SALVO:
			return t && far < u.d->reach && t->d->tier > SMALL;
		case M_SHIELD:
		case M_REPAIR: {
			double gap = 0.0;
			_each(u.side, p, m.reach, [&](const Spot &s) {
				Ent &o = *s.e;
				if (o.team == u.team && o.d->role == WARSHIP && BO(o, alive) && FL(o, warp) <= 0.0 && V2(o, pos).distance_squared_to(p) < r2) {
					if (m.kind == M_REPAIR) {
						gap += MIN(FL(o, hull_max) - FL(o, hull), FL(o, hull_max) * m.power * m.time);
					} else if (IN(o, broke) != SHIELD && FL(o, shield_wait) > 0.0) {
						gap += MIN(FL(o, shield_max) - FL(o, shield), FL(o, shield_max) * m.power);
					}
				}
				return false;
			});
			return m.kind == M_REPAIR ? gap > 500.0 : gap > FL(u, shield_max) * m.power * 0.9;
		}
		case M_COVER: {
			if (FL(u, covered) > 0.0) {
				return false;
			}
			int hit = 0;
			_each(u.side, p, m.reach, [&](const Spot &s) {
				Ent &o = *s.e;
				if (o.team == u.team && o.d->role == WARSHIP && FL(o, shield_wait) > 3.4 && BO(o, alive) && V2(o, pos).distance_squared_to(p) < r2) {
					hit += 1 + o.d->tier;
				}
				return hit >= 4;
			});
			return hit >= 4;
		}
		case M_HANGAR:
			if (IN(u, wing_n) > 0 || IN(u, launching) > 0 || IN(u, bay) < MIN(3, u.d->wing_max) || IN(u, order) == RETREAT) {
				return false;
			}
			[[fallthrough]];
		case M_TRACTOR:
		case M_EMP: {
			if (t) {
				return true;
			}
			bool any = false;
			for (uint32_t s = 0; s < grids.size() && !any; s++) {
				if ((int)s != u.side) {
					_each(s, p, m.reach, [&](const Spot &x) {
						any = x.e->d->role != DRONE && (IN(*x.e, seen) >> u.side & 1) && BO(*x.e, alive) && V2(*x.e, pos).distance_squared_to(p) < r2;
						return any;
					});
				}
			}
			return any;
		}
	}
	return true;
}

// Wie BattleSim._step_ship.
void Kern::_ship(Ent &u) {
	const Def &d = *u.d;
	FL(u, covered) -= step;
	FL(u, held) -= step;
	if (!d.modules.is_empty()) {
		if (!_modules(u)) {
			return;
		}
		if (d.has_wing && d.mends && tick % 30 == u.id % 30) {
			Vector2 p = V2(u, pos);
			_each(u.side, p, 260.0f, [&](const Spot &s) {
				Ent &o = *s.e;
				if (o.team == u.team && &o != &u && V2(o, pos).distance_squared_to(p) < 260.0f * 260.0f) {
					FL(o, hull) = MIN(FL(o, hull_max), FL(o, hull) + FL(o, hull_max) * 0.012);
				}
				return false;
			});
		}
	}
	if (!Math::is_nan(FL(u, aim))) {
		_acquire_near(u);
		_brake(u, FL(u, aim));
		FL(u, rot) += CLAMP(wrap_pi(FL(u, aim) - FL(u, rot)), -0.9 * step, 0.9 * step);
		_weapons(u);
		return;
	}
	Object *home = OB(u, home);
	if (home) {
		if (!*VI::get_bool(&_raw(home)[UF.alive])) {
			static const StringName s_adopt("_kern_adopt");
			_script(s_adopt, Variant(u.o));
			home = OB(u, home);
		} else if (_homeward(u)) {
			return;
		}
	}
	if (d.aura > 0.0 && tick % 30 == u.id % 30) {
		Vector2 p = V2(u, pos);
		_each(u.side, p, k_aura, [&](const Spot &s) {
			Ent &o = *s.e;
			if (o.team == u.team && o.d->role == WARSHIP && FL(o, shield) < FL(o, shield_max) && V2(o, pos).distance_squared_to(p) < k_aura * k_aura) {
				FL(o, shield) = MIN(FL(o, shield_max), FL(o, shield) + FL(o, shield_max) * d.aura);
			}
			return false;
		});
	}
	int64_t &order = IN(u, order);
	if (order != RETREAT) {
		_acquire(u);
	} else {
		_acquire_near(u);
	}

	const Vector2 pos = V2(u, pos);
	Vector2 dest = V2(u, goal);
	double face = FL(u, goal_rot);
	double tempo = teams[u.team].tempo;
	double cap = d.speed * tempo * _limp(u) * FL(u, swift) * (FL(u, held) > 0.0 || FL(u, stun) > now ? 0.1 : 1.0);
	bool fighting = false;
	bool beast = swarm && u.team == SWARM_TEAM;
	bool flees = _escaping(u);
	if (flees) {
		cap *= d.tier == SMALL ? 1.3 : 1.12;
	}
	bool rocks = IN(u, zone) == BELT && d.tier != SMALL;
	if (rocks) {
		cap *= 0.65;
	}
	Ent *t = _ent(OB(u, target));
	Variant *mis = _raw(OB(u, mission));
	if (mis && MF.kind < 0 && !LOOK_UP(OB(u, mission), MISSION_NAMES, MF)) {
		mis = nullptr;
	}
	int duty = mis ? (int)*VI::get_int(&mis[MF.kind]) : 99;
	bool engage = BO(u, engage);
	if (home && !t) {
		Ent *h = _ent(home);
		dest = V2(*h, pos) + dir_of(u.id * 1.7 + now * 0.5) * (h->d->radius + 60.0);
		face = FL(*h, rot);
	} else if (t && order != RETREAT && order != HOLD && engage) {
		bool go = order != IDLE || home || t->o == OB(u, forced);
		if (!go) {   // Ohne Angriffsbefehl bleibt ein Schiff bei seinem Posten und jagt niemandem hinterher.
			double leash = d.reach + 170.0;
			go = V2(*t, pos).distance_squared_to(V2(u, goal)) < leash * leash;
		}
		if (go && mis && duty <= 1 && d.row != 0) {   // Mission.stands
			double far = V2(*t, pos).distance_to(pos) - t->d->radius * 0.6;
			go = !(far < d.fight * 1.08 || pos.distance_squared_to(V2(u, goal)) > POST * POST);
		}
		if (go && _rigid(u)) {   // steht wie eine Festung und fliegt niemandem entgegen
			double far = (d.fight + t->d->radius * 0.7) * (BO(u, moored) ? 1.12 : 1.0);
			go = order != IDLE && pos.distance_squared_to(V2(*t, pos)) < far * far;
		}
		fighting = go;
	}
	if (!fighting && !(home && !t)) {
		if (order == MOVE && !flees) {
			cap = MIN(cap, FL(u, pace) * FL(u, swift) * tempo);
		} else if (beast && order == HOLD && t) {
			face = (V2(*t, pos) - pos).angle();
		}
	}
	if (mis && !fighting && t && duty <= 1 && pos.distance_squared_to(V2(u, goal)) < POST * POST) {
		dest = pos;
		face = FL(u, rot);
	}

	if (fighting) {
		Vector2 to = V2(*t, pos) - pos;
		double dist = to.length();
		if (d.tier == SMALL && d.row == 0) {
			// Jäger: anfliegen, durchziehen, wenden.
			if (BO(u, passing)) {
				dest = pos + dir_of(FL(u, rot)) * 200.0;
				if (dist > 210.0 + t->d->radius) {
					BO(u, passing) = false;
				}
			} else {
				dest = V2(*t, pos);
				if (dist < 60.0 + t->d->radius * 0.6) {
					BO(u, passing) = true;
				}
			}
			_fly(u, dest, cap, Math::INF, false);
		} else {
			double want = d.fight + t->d->radius * 0.7;
			if (!beast && BO(u, moored)) {
				want = MAX(want * 1.12, order == IDLE ? d.reach * 0.98 + t->d->radius * 0.7 : 0.0);
			}
			if (dist > want) {
				_fly(u, V2(*t, pos), MIN(cap, FL(u, pace) * tempo * 1.15), Math::INF, false);
			} else if (!beast) {
				_brake(u, FL(u, rot));
			} else if (d.tier == MID && d.weapons[0].kind != BEAM && t->d->speed > 0.0) {
				// Mittlere Tiere umkreisen ihre Beute.
				double side = u.id % 2 == 0 ? 1.0 : -1.0;
				_fly(u, pos + to.rotated(side * (Math::PI * 0.5 + (dist < want * 0.6 ? 0.6 : -0.12))), cap * 0.42, Math::INF, false);
			} else {
				_brake(u, to.angle());
			}
		}
	} else {
		double dist = pos.distance_to(dest);
		if (dist < 7.0 + d.radius * 0.12) {
			_brake(u, face);
			if (order == MOVE || order == RETREAT) {
				order = IDLE;
				BO(u, engage) = true;
				FL(u, pace) = Math::INF;
			}
		} else {
			// Freie Strecke: Reiseantrieb, bis Gegner oder Ziel nahe sind.
			bool calm = (dist > 420.0 || (mis && *VI::get_bool(&mis[MF.hurry]))) && !t && FL(u, shield_wait) <= 0.0 && !home && d.tempo && !_gone(u, P_ENGINE) && !rocks;
			for (uint32_t i = 0; calm && i < nets.size(); i++) {
				if (nets[i].side != u.side) {
					Vector2 q = Geometry2D::get_closest_point_to_segment(pos, nets[i].a, nets[i].b);
					calm = q.distance_squared_to(pos) >= NET * NET;
				}
			}
			FL(u, cruise) = Math::move_toward(FL(u, cruise), calm ? 1.0 : 0.0, step * (calm ? 0.6 : 2.0));
			if (!(FL(u, march) > 0.0 && order == MOVE && _march(u, dest, tempo))) {
				_fly(u, dest, cap * (1.0 + k_cruise * FL(u, cruise)), dist, true);
			}
		}
	}
	if (fighting) {
		FL(u, cruise) = 0.0;
	}
	_weapons(u);
}

// Zielpunkt aus der Sonne heraus, siehe StarSystem.off_sun().
Vector2 Kern::_off_sun(Vector2 p, double pad) const {
	for (const Sun &s : suns) {
		double r = s.r + k_edge + 80.0 + pad;
		Vector2 d = p - s.p;
		if (d.length() < r) {
			return s.p + (d != Vector2() ? d.normalized() : Vector2(0, -1)) * r;
		}
	}
	return p;
}

Vector2 Kern::_around_sun(Vector2 p, Vector2 dest, double pad) const {
	for (const Sun &s : suns) {
		double r = s.r + k_edge + 40.0 + pad;
		Vector2 from = p - s.p;
		if (from.length_squared() < r * r) {
			return s.p + (from != Vector2() ? from.normalized() : Vector2(0, -1)) * (r + 160.0) + (dest - p).limit_length(120.0);
		}
		Vector2 d = dest - p;
		double t = -from.dot(d) / MAX((double)d.length_squared(), 1.0);
		if (t <= 0.0 || t >= 1.0) {
			continue;
		}
		Vector2 near = from + d * t;
		if (near.length_squared() < r * r) {
			return s.p + (near.length_squared() > 1.0f ? near.normalized() : d.orthogonal().normalized()) * (r + 70.0);
		}
	}
	return dest;
}

void Kern::_fly(Ent &u, Vector2 dest, double cap, double dist, bool arrive) {
	const Vector2 pos = V2(u, pos);
	V2(u, goal) = _off_sun(V2(u, goal), FL(u, reach_own));
	Vector2 way = _around_sun(pos, dest, FL(u, reach_own));
	if (way != dest) {
		dest = way;
		dist = Math::INF;
	}
	BO(u, moored) = false;
	double &lane = FL(u, lane);
	if (u.d->row != 0 && u.d->speed > 0.0) {
		int beat = moored.size() < 80 ? 6 : (moored.size() < 600 ? 12 : 18);   // sehr große Flotten schauen seltener voraus
		if ((tick + u.id) % beat == 0) {
			_pilot(u, dest, MIN(dist, (double)dest.distance_to(pos)));
		}
	} else {
		lane = 0.0;
	}
	Vector2 d = dest - pos;
	if (lane != 0.0) {
		d = d.rotated(lane);
	}
	Vector2 way_on = d;
	Vector2 dn = d.normalized();
	V2(u, wish) = dn * V2(u, vel).length();
	Vector2 steer = V2(u, steer);
	bool free = IN(u, order) != RETREAT && BO(u, engage);
	if (steer != Vector2()) {
		if (free) {
			way_on = dn + steer.limit_length(1.8);
			cap *= FL(u, room);
		} else {   // wer flieht, bremst für niemanden
			way_on = dn + steer.limit_length(0.35);
		}
	} else if (u.d->row != 0) {
		cap *= FL(u, room);
	}
	double &rot = FL(u, rot);
	FL(u, helm) = way_on.angle();
	double diff = wrap_pi(FL(u, helm) - rot);
	double before = rot;
	double turn = u.d->turn;
	rot += CLAMP(diff * k_helm, -turn, turn) * step;
	double v = cap * CLAMP(1.15 - Math::abs(diff) * 0.75, u.d->tier > 0 ? 0.0 : 0.55, 1.0);
	Vector2 &vel = V2(u, vel);
	if (arrive) {
		v = MIN(v, dist * 1.3 + 4.0);
		if (dist < u.d->length * 1.2 && Math::abs(diff) > 0.5) {
			// Kurze Korrekturen seitlich treiben statt Kreise fliegen, der Bug dreht schon in die Endrichtung.
			FL(u, helm) = FL(u, goal_rot);
			rot = before + CLAMP(wrap_pi(FL(u, goal_rot) - before) * k_helm, -turn, turn) * step;
			vel = vel.lerp(d / dist * MIN(cap * 0.45, dist * 1.5), 4.0 * step);
			_advance(u);
			return;
		}
	}
	if (BO(u, stuck)) {
		vel *= 1.0 - 3.0 * step;
	}
	vel = vel.lerp(dir_of(rot) * v + steer.limit_length(1.0) * (v * k_drift), CLAMP((u.d->tier == 0 ? 2.6 : 1.5) * step, 0.0, 1.0));
	_advance(u);
}

void Kern::_brake(Ent &u, double face) {
	V2(u, wish) = Vector2();
	double most = u.d->turn * step;
	FL(u, rot) += CLAMP(wrap_pi(face - FL(u, rot)), -most, most);
	Vector2 &vel = V2(u, vel);
	vel *= 1.0 - 2.2 * step;
	BO(u, moored) = vel.length_squared() < 400.0f;
	FL(u, lane) = 0.0;
	FL(u, helm) = face;
	_advance(u);
}

void Kern::_advance(Ent &u) {
	double &lift = FL(u, lift);
	if (lift != IN(u, deck)) {
		lift = Math::move_toward(lift, (double)IN(u, deck), step * k_lift);
	}
	Vector2 &pos = V2(u, pos);
	Vector2 from = pos;
	Vector2 &push = V2(u, push);
	pos += (V2(u, vel) + push * 3.0) * step;
	push *= 0.72;
	if (walls && u.team == SWARM_TEAM && beside.has(u.id)) {
		static const StringName s_bar("_kern_bar");
		Variant a(u.o), b(from);
		const Variant *args[2] = { &a, &b };
		Callable::CallError err;
		sim->callp(s_bar, args, 2, err);
	}
	for (const Sun &s : suns) {   // Sperrgebiet: Kein Schiff schiebt sich über die Sonne.
		Vector2 out = pos - s.p;
		double near = s.r + k_edge + FL(u, reach_own);
		if (out.length_squared() < near * near) {
			double gap = near - out.length();
			Vector2 up = out != Vector2() ? out.normalized() : Vector2(0, -1);
			pos += up * MIN(gap, 2.5 + gap * 0.06);
			Vector2 &vel = V2(u, vel);
			vel -= up * MIN(0.0, (double)vel.dot(up));
		}
	}
	pos = pos.clamp(bounds.position, bounds.position + bounds.size);
}

// Lange Wege fliegt eine Flotte in Aufstellung, siehe BattleSim._march().
bool Kern::_march(Ent &u, Vector2 dest, double tempo) {
	const double rush = (1.0 + k_cruise * FL(u, cruise)) * tempo * FL(u, swift), speed = FL(u, pace) * 0.85 * rush;
	double &gait = FL(u, gait), &march = FL(u, march);
	const Vector2 pos = V2(u, pos), bear = V2(u, bear);
	gait = MIN(1.0, gait + step * 0.25);
	march -= speed * gait * step;
	if (march <= 0.0 || (dest - pos).dot(bear) < speed * 1.1 + 160.0) {
		march = 0.0;
		return false;
	}
	const Vector2 d = dest - bear * march - pos;   // hier wäre jetzt sein Platz
	const double behind = d.dot(bear), far = 260.0 + speed;
	const Vector2 side = d - bear * behind;
	const double cap = MIN(u.d->speed * rush, speed * CLAMP(gait + behind / 350.0, 0.2, 1.9)) * _limp(u) * (FL(u, held) > 0.0 || FL(u, stun) > now ? 0.1 : 1.0);
	_fly(u, pos + bear * far + side.limit_length(far * 1.2), cap, Math::INF, false);
	return true;
}

// Liegen nur wenige im Weg, genügt ein kleiner Bogen. Das Ergebnis steht in lane. Sonst geht es geradeaus darüber oder darunter.
void Kern::_pilot(Ent &u, Vector2 dest, double dist) {
	const Vector2 pos = V2(u, pos);
	double far = MIN(k_pilot, dist);
	const bool close = FL(u, march) <= 0.0 && dist < u.d->length * 1.5 + 200.0 && IN(u, order) == MOVE && !OB(u, mission);
	float around = (far + 260.0) * (far + 260.0);
	Object *target = OB(u, target);
	_near.clear();
	for (Berth &o : moored) {
		if (o.p.distance_squared_to(pos) < around && o.e != &u && o.e->o != target && BO(*o.e, moored)) {
			_near.push_back(&o);
			if (_near.size() > k_few && !close) {
				break;
			}
		}
	}
	double &lane = FL(u, lane);
	if (_near.is_empty()) {
		lane = 0.0;
		return;
	}
	if (close) {
		dest = _berth(u);
		far = MIN(k_pilot, (double)pos.distance_to(dest));
	}
	if (_near.size() > k_few) {
		lane = 0.0;
		return;
	}
	double way = (dest - pos).angle();
	_need.resize(_near.size());
	for (uint32_t i = 0; i < _near.size(); i++) {   // Wer schon dicht dran steht, darf nur nicht noch näher kommen.
		const Berth &o = *_near[i];
		double gap = u.d->beam + o.beam + k_space * 0.75;
		if (o.p.distance_to(pos) < gap + 1.0 + o.spine) {
			gap = MIN(gap, _between(o.p - pos, Vector2(), o.keel).length() - 1.0);
		}
		_need[i] = gap;
	}
	double side = lane >= 0.0 ? 1.0 : -1.0;
	for (int i = 0; i < 4; i++) {   // Die bisherige Seite hat Vorrang, sonst pendelt es.
		for (int other = 0; other < 2; other++) {
			if (other && i == 0) {
				continue;
			}
			double bend = (other ? -i : i) * k_bend * side;
			if (_run_free(u, dir_of(way + bend), far, far - 1.0) >= far) {
				lane = bend;
				return;
			}
		}
	}
	lane = 0.0;
}

double Kern::_run_free(const Ent &u, Vector2 dir, double far, double least) {
	const Vector2 pos = V2(u, pos);
	double free = far;
	for (uint32_t i = 0; i < _near.size(); i++) {
		const Berth &o = *_near[i];
		const float need = _need[i];
		Vector2 p = o.p - pos;
		float along = p.dot(dir);
		if (along < -o.spine - need || along > free + o.spine + need || Math::abs(p.cross(dir)) > o.spine + need) {
			continue;
		}
		Vector2 a, b;
		Geometry2D::get_closest_points_between_segments(Vector2(), dir * far, p - o.keel, p + o.keel, a, b);
		if (a.distance_squared_to(b) < need * need) {
			free = MIN(free, MAX(0.0, (double)a.length() - need));
			if (free <= least) {
				break;
			}
		}
	}
	return free;
}

// Liegt auf dem Zielplatz schon einer, nimmt u den nächsten freien daneben.
Vector2 Kern::_berth(Ent &u) {
	Vector2 &goal = V2(u, goal);
	double goal_rot = FL(u, goal_rot);
	float spine = FL(u, spine);
	Vector2 h = dir_of(goal_rot) * spine;
	for (int ring = 0; ring < 9; ring++) {
		int n = ring == 0 ? 1 : 6 + ring * 2;
		for (int i = 0; i < n; i++) {
			Vector2 p = goal + dir_of(goal_rot + Math::TAU * i / n) * (ring * (u.d->beam * 0.8 + 24.0));
			bool ok = true;
			for (Berth *o : _near) {
				float wide = u.d->beam + o->beam + 4.0f;
				float near = wide + spine + o->spine;
				if (o->p.distance_squared_to(p) >= near * near || V2(*o->e, pos).distance_squared_to(V2(*o->e, goal)) > 1600.0f) {
					continue;
				}
				if (_between(o->p - p, h, o->keel).length() < wide) {
					ok = false;
					break;
				}
			}
			if (ok) {
				goal = p;
				return p;
			}
		}
	}
	return goal;
}

bool Kern::_homeward(Ent &u) {
	Ent *h = _ent(OB(u, home));
	double &fuel = FL(u, fuel);
	if (FL(*h, warp) > 0.0) {
		fuel = MAX(fuel, 1.0);
	}
	fuel -= step * (OB(u, target) ? 1.0 : 4.0);
	if (fuel > 0.0) {
		return false;
	}
	u.m[UF.target] = Variant();
	u.m[UF.target2] = Variant();
	// Wer die Bucht verfehlt, wird mit der Zeit auch weiter draußen eingefangen.
	if (V2(u, pos).distance_to(V2(*h, pos)) < h->d->radius * 0.7 + 14.0 + MIN(80.0, -fuel * 5.0)) {
		static const StringName s_land("_kern_land");
		_script(s_land, Variant(u.o));
	} else {
		_fly(u, V2(*h, pos), u.d->speed * 1.15, Math::INF, false);
	}
	return true;
}

// ------------------------------------------------------------------ Kampf

bool Kern::_rigid(const Ent &u) const {
	return teams[u.team].steady && u.d->row != 0 && !OB(u, home) && !OB(u, mission) && !OB(u, forced);
}

void Kern::_acquire(Ent &u) {
	Object *to = OB(u, target);
	if (to && !_valid(u, _ent(to))) {
		u.m[UF.target] = Variant();
	}
	Object *t2 = OB(u, target2);
	if (t2 && !*VI::get_bool(&_raw(t2)[UF.alive])) {
		u.m[UF.target2] = Variant();
	}
	if (Ent *f = _ent(OB(u, forced))) {
		bool there = IN(*f, seen) >> u.side & 1;
		if (BO(*f, alive) && (there || IN(u, order) == ATTACK)) {
			if (there) {
				u.m[UF.target] = Variant(f->o);
			} else {
				u.m[UF.target] = Variant();
				V2(u, goal) = V2(*f, pos);
			}
		} else {
			u.m[UF.forced] = Variant();
			if (IN(u, order) == ATTACK) {
				IN(u, order) = IDLE;
				V2(u, goal) = V2(u, pos);
				FL(u, goal_rot) = FL(u, rot);
			}
		}
	}
	FL(u, scan) -= step;
	if (FL(u, scan) > 0.0) {
		return;
	}
	FL(u, scan) = 0.35;
	double look = u.d->reach + 170.0;
	if (u.d->speed <= 0.0) {
		look = u.d->reach + 60.0;
	} else if (OB(u, home)) {
		look = 740.0;
	} else if (_rigid(u)) {
		look = u.d->reach + 20.0;
	}
	_find(u, look);
}

void Kern::_acquire_near(Ent &u) {
	Object *to = OB(u, target);
	if (to && !_valid(u, _ent(to))) {
		u.m[UF.target] = Variant();
	}
	Object *t2 = OB(u, target2);
	if (t2 && !*VI::get_bool(&_raw(t2)[UF.alive])) {
		u.m[UF.target2] = Variant();
	}
	FL(u, scan) -= step;
	if (FL(u, scan) <= 0.0) {
		FL(u, scan) = 0.5;
		_find(u, u.d->reach);
	}
}

void Kern::_find(Ent &u, double look) {
	if (u.d->weapons.is_empty()) {
		return;
	}
	Ent *best = nullptr, *best2 = nullptr;
	float bs = Math::INF, bs2 = 410.0f * 410.0f;
	const Weapon &w = u.d->weapons[0];
	const Vector2 p = V2(u, pos);
	const float far = look + 100.0;
	const float look2 = far * far;
	const float fit2[4] = { 1.0f / (w.versus[0] * w.versus[0]), 1.0f / (w.versus[1] * w.versus[1]), 1.0f / (w.versus[2] * w.versus[2]), 1.0f / (w.versus[2] * w.versus[2]) };
	Object *have = OB(u, target);
	for (uint32_t side = 0; side < grids.size(); side++) {
		if ((int)side == u.side) {
			continue;
		}
		_each(side, p, far, [&](const Spot &s) {
			float dx = s.x - p.x, dy = s.y - p.y;
			float d2 = dx * dx + dy * dy;
			if (d2 > look2) {
				return false;
			}
			const Def &d = *s.e->d;
			float score = d2 * fit2[d.tier];
			// Nah und passend zur Waffe schlägt weit und unpassend.
			if (s.e->o == have) {
				score *= 0.6f;
			}
			if (d.role == DRONE) {
				score *= 3.0f;
			} else if (d.speed <= 0.0) {
				score *= d.role == STATION ? 1.6f : 1.2f;
			}
			bool near2 = d.tier == SMALL && d2 < bs2;
			if ((!near2 && score >= bs) || !(IN(*s.e, seen) >> u.side & 1) || !BO(*s.e, alive)) {
				return false;
			}
			if (near2) {
				bs2 = d2;
				best2 = s.e;
			}
			if (score < bs && Math::sqrt(d2) - d.radius < look) {
				bs = score;
				best = s.e;
			}
			return false;
		});
	}
	Ent *second = best2 ? best2 : best;
	SET_OB(u, target2, second ? second->o : nullptr);
	if (!OB(u, forced)) {
		SET_OB(u, target, best ? best->o : nullptr);
	}
}

void Kern::_weapons(Ent &u) {
	if (FL(u, stun) > now) {
		return;
	}
	const LocalVector<Weapon> &ws = u.d->weapons;
	bool beast = swarm && u.team == SWARM_TEAM;
	float *cds = F32(u, cds).ptrw();
	int n = MIN((int)ws.size(), (int)F32(u, cds).size());
	double rate = step * (IN(u, broke) == WEAPONS ? 0.55 : 1.0) * (_gone(u, P_GUNS) ? k_last_guns : 1.0) * FL(u, rapid);
	Ent *t1 = nullptr, *t2 = nullptr;
	bool read = false;
	for (int i = 0; i < n; i++) {
		if (cds[i] > 0.0f) {
			cds[i] -= rate;
			continue;
		}
		if (!read) {
			t1 = _ent(OB(u, target));
			t2 = _ent(OB(u, target2));
			read = true;
		}
		const Weapon &w = ws[i];
		Ent *t = w.secondary ? t2 : t1;
		if (!t || !BO(*t, alive) || !(IN(*t, seen) >> u.side & 1)) {
			continue;
		}
		const Vector2 pos = V2(u, pos);
		Vector2 d = V2(*t, pos) - pos;
		double reach = w.reach + t->d->radius * 0.8;
		if (d.length_squared() > reach * reach) {
			// Hauptziel zu weit weg: solange auf das Nächste schießen.
			t = t2;
			if (!t || w.secondary) {
				continue;
			}
			d = V2(*t, pos) - pos;
			if (d.length_squared() > w.reach * w.reach) {
				continue;
			}
		}
		double rot = FL(u, rot);
		bool aims = u.d->row == 0 || (u.d->role == TOWER && u.d->duty == GUN) || (w.kind == BEAM && beast);
		if (aims) {
			double off = Math::abs(wrap_pi(d.angle() - rot));
			if ((u.d->row == 0 && off > 0.5) || (u.d->role == TOWER && u.d->duty == GUN && off > 0.3) || (w.kind == BEAM && beast && off > 0.2)) {
				continue;
			}
		}
		int64_t &mount = IN(u, mount);
		Vector2 m = w.mounts[mount % w.mounts.size()] * u.d->length;
		mount++;
		Vector2 from = pos + m.rotated(rot);
		int zone = _aimed(&u, *t);
		_shoot(from + ((zone < 0 ? V2(*t, pos) : _part(*t, zone)) - from).limit_length(w.tube), t, w, u.team, teams[u.team].damage * (1.0 + 0.09 * IN(u, stars)), &u);
		FL(u, reveal) = 2.5;
		int32_t *bursts = VI::get_int32_array(&u.m[UF.bursts])->ptrw();
		bursts[i]++;
		cds = F32(u, cds).ptrw();
		cds[i] = w.burst_gap;
		if (bursts[i] >= w.burst) {
			bursts[i] = 0;
			cds[i] = w.cooldown * rng->randf_range(0.92, 1.08);
		}
	}
}

void Kern::_shoot(Vector2 from, Ent *t, const Weapon &w, int team, double factor, Ent *by) {
	if (walls && team == SWARM_TEAM) {
		t = _ent(_obj(swarm->call("cover", from, t->o)));
		if (!t) {
			return;
		}
	}
	double dmg = w.damage * factor * w.versus[MIN(t->d->tier, 3)];
	const int zone = _aimed(by, *t);
	const Vector2 spot = zone < 0 ? V2(*t, pos) : _part(*t, zone);
	if (w.kind == BEAM) {
		_ev(e_beam, from, spot.x, spot.y, team);
		_damage(t, dmg, team, from, by);
		return;
	}
	int64_t &n = SIM_I(shot_n);
	PackedVector2Array &ps = *VI::get_vector2_array(&S[SF.shot_pos]);
	if (n >= ps.size()) {
		_damage(t, dmg, team, from, by);   // Pool voll: Treffer ohne sichtbares Geschoss
		return;
	}
	int i = n++;
	bool small = t->d->tier == SMALL;
	Vector2 aim = spot + V2(*t, vel) * (from.distance_to(V2(*t, pos)) / w.shot_speed);
	Vector2 dir = (aim - from).normalized();
	double dodge = t->d->evasion + (small && (FL(*t, swift) > 1.0 || _escaping(*t)) ? 0.2 : 0.0);
	if (FL(*t, held) > 0.0) {
		dodge = 0.0;
	}
	if (w.kind == FLAK || w.kind == ROCKET) {
		dodge = small && _escaping(*t) ? 0.35 : 0.0;
	}
	if (small && IN(*t, zone) == BELT) {
		dodge += 0.18;
	}
	bool miss = rng->randf() < dodge;
	if (miss) {
		double off = rng->randf_range(0.05, 0.13);
		dir = dir.rotated(off * (rng->randf() < 0.5 ? 1.0 : -1.0));
	}
	if (w.kind == ROCKET) {
		dir = dir.rotated(rng->randf_range(-0.9, 0.9));
	}
	ps.ptrw()[i] = from;
	VI::get_vector2_array(&S[SF.shot_vel])->ptrw()[i] = dir * w.shot_speed;
	VI::get_float32_array(&S[SF.shot_ttl])->ptrw()[i] = w.reach * (miss ? 1.15 : 1.8) / w.shot_speed;
	VI::get_float32_array(&S[SF.shot_dmg])->ptrw()[i] = dmg;
	VI::get_int32_array(&S[SF.shot_kind])->ptrw()[i] = w.kind;
	VI::get_int32_array(&S[SF.shot_team])->ptrw()[i] = team;
	SIM_A(shot_weapon)[i] = Variant(w.o);
	SIM_A(shot_target)[i] = miss ? Variant() : Variant(t->o);
	SIM_A(shot_by)[i] = by ? Variant(by->o) : Variant();
	_ev(e_shot, from, w.kind, team, dir.angle());
}

void Kern::shots() {
	if (!ready) {
		return;
	}
	int64_t &n = SIM_I(shot_n);
	Vector2 *ps = VI::get_vector2_array(&S[SF.shot_pos])->ptrw();
	Vector2 *vs = VI::get_vector2_array(&S[SF.shot_vel])->ptrw();
	float *ttl = VI::get_float32_array(&S[SF.shot_ttl])->ptrw();
	float *dmg = VI::get_float32_array(&S[SF.shot_dmg])->ptrw();
	int32_t *kind = VI::get_int32_array(&S[SF.shot_kind])->ptrw();
	int32_t *team = VI::get_int32_array(&S[SF.shot_team])->ptrw();
	Array &weapon = SIM_A(shot_weapon), &target = SIM_A(shot_target), &by = SIM_A(shot_by);
	int64_t i = 0;
	while (i < n) {
		Vector2 p = ps[i], v = vs[i];
		bool gone = false;
		ttl[i] -= step;
		if (Object *to = _obj(target[i])) {
			Ent *t = _ent(to);
			if (!BO(*t, alive)) {
				target[i] = Variant();
				ttl[i] = MIN(ttl[i], 0.25f);
			} else {
				Ent *who = _ent(_obj(by[i]));
				const int zone = _aimed(who, *t);
				Vector2 d = (zone < 0 ? V2(*t, pos) : _part(*t, zone)) - p;
				double l = d.length(), sp = v.length();
				if (l < (zone < 0 ? t->d->radius * 0.55 : t->d->beam * 0.5) + sp * step) {
					_damage(t, dmg[i], team[i], zone < 0 ? p : V2(*t, pos) - v.normalized() * t->d->radius, who);
					gone = true;
				} else if (kind[i] == ROCKET) {
					v = v.rotated(CLAMP((double)v.angle_to(d), -4.2 * step, 4.2 * step));
				} else {
					v = d * (sp / l);
				}
			}
		}
		if (gone || ttl[i] <= 0.0f) {
			int64_t e = --n;
			ps[i] = ps[e];
			vs[i] = vs[e];
			ttl[i] = ttl[e];
			dmg[i] = dmg[e];
			kind[i] = kind[e];
			team[i] = team[e];
			weapon[i] = weapon[e];
			target[i] = target[e];
			by[i] = by[e];
			target[e] = Variant();
			by[e] = Variant();
			continue;
		}
		ps[i] = p + v * step;
		vs[i] = v;
		i++;
	}
}

bool Kern::_gone(const Ent &u, int part) const {
	return IN(u, lost) >> part & 1;
}

double Kern::_limp(const Ent &u) const {
	return _gone(u, P_ENGINE) ? k_adrift : (IN(u, broke) == ENGINE ? 0.45 : 1.0);
}

// Auf welche Zone von t dieses Schiff zielt, -1: aufs ganze Schiff. Jäger zielen wie ihr Träger.
int Kern::_aimed(Ent *u, const Ent &t) {
	if (!u || F32(t, parts).is_empty()) {
		return -1;
	}
	if (Object *home = OB(*u, home)) {
		u = _ent(home);
	}
	int64_t z = OB(*u, forced) == t.o ? IN(*u, pick) : *VI::get_int(&teams[u->team].m[TF.focus]);
	return z >= 0 && F32(t, parts)[z] > 0.0f ? z : -1;
}

Vector2 Kern::_part(const Ent &t, int part) const {
	return V2(t, pos) + dir_of(FL(t, rot)) * t.d->length * k_part_at[part];
}

double Kern::_wound(Ent &t, double dmg, int zone, bool rear) {
	FL(t, mend_t) = k_mend;
	int z = zone;
	if (z < 0) {   // ungezielt: von hinten den Antrieb, sonst irgendetwas
		z = rear ? P_ENGINE : 1 + rng->randi() % 3;
		if (F32(t, parts)[z] <= 0.0f) {
			return dmg;
		}
	}
	float *parts = F32(t, parts).ptrw();
	parts[z] -= dmg * (zone >= 0 ? k_picked : 1.0) / (FL(t, hull_max) * k_part_hp[z]);
	if (parts[z] <= 0.0f) {
		parts[z] = 0.0f;
		IN(t, lost) |= 1 << z;
		if (z == P_SHIELD) {
			FL(t, shield) = 0.0;
		}
		_ev(e_break, _part(t, z), t.d->length, t.team, 10 + z);
	}
	return dmg * (zone >= 0 ? k_spared : 1.0);
}

void Kern::_damage(Ent *t, double dmg, int by, Vector2 from, Ent *who) {
	if (!t || !BO(*t, alive) || SIM_I(winner) >= 0 || teams[t->team].guarded) {
		return;
	}
	if (t->d->role != WARSHIP) {   // Werft, Anlagen und Drohnen haben eigene Regeln.
		static const StringName s_damage("_damage");
		Variant a(t->o), b(dmg), c(by), d(from), e = who ? Variant(who->o) : Variant();
		const Variant *args[5] = { &a, &b, &c, &d, &e };
		Callable::CallError err;
		sim->callp(s_damage, args, 5, err);
		return;
	}
	const Vector2 pos = V2(*t, pos);
	FL(*t, shield_wait) = 4.0;
	double dir = (from - pos).angle();
	FL(*t, hit_dir) = dir;
	bool rear = false;
	if (t->d->tier != SMALL) {
		double side = cos(dir - FL(*t, rot));
		rear = side < -0.55;
		dmg *= rear ? k_rear : (side > 0.6 ? k_bow : 1.0);
	}
	dmg *= (1.0 - 0.07 * IN(*t, stars)) * (1.0 - FL(*t, armor)) * (FL(*t, covered) > 0.0 ? 0.5 : 1.0);
	*VI::get_float(&teams[by].m[TF.damage]) += dmg;
	double &shield = FL(*t, shield), &hull = FL(*t, hull);
	double hull_max = FL(*t, hull_max);
	if (who) {
		_learn(who, MIN(dmg, hull + shield));
	}
	if (shield > 0.0) {
		double s = MIN(shield, dmg);
		shield -= s;
		dmg -= s;
		_ev(e_shield, pos, t->d->radius * 1.35, dir, t->team);
	}
	if (dmg > 0.0) {
		const int zone = _aimed(who, *t);
		_ev(e_hit, zone < 0 ? pos + dir_of(dir) * (t->d->radius * 0.5) : _part(*t, zone), dmg, t->team, rear ? 1.0 : 0.0);
		if (!F32(*t, parts).is_empty()) {
			dmg = _wound(*t, dmg, zone, rear);
		}
		hull -= dmg;
		FL(*t, flash) = 1.0;
		if (t->d->tier == MID && IN(*t, broke) == INTACT && hull < hull_max * 0.7 && hull > 0.0 && rng->randf() < dmg / hull_max * (rear ? 2.4 : 0.9)) {
			// Volltreffer: Von hinten trifft es meist den Antrieb.
			int what = rng->randf() < (rear ? 0.7 : 0.25) ? ENGINE : (rng->randf() < 0.5 ? WEAPONS : SHIELD);
			IN(*t, broke) = what;
			FL(*t, broke_t) = 14.0;
			if (what == SHIELD) {
				shield = 0.0;
			}
			_ev(e_break, pos, t->d->length, t->team, what);
		}
	}
	if (hull <= 0.0) {
		static const StringName s_kill("_kill");
		Variant a(t->o), b(by);
		const Variant *args[2] = { &a, &b };
		Callable::CallError err;
		sim->callp(s_kill, args, 2, err);
	}
}

void Kern::_learn(Ent *u, double dmg) {
	Object *home = OB(*u, home);
	if (home && *VI::get_bool(&_raw(home)[UF.alive])) {
		u = _ent(home);
	}
	int64_t &stars = IN(*u, stars);
	if (stars >= 3 || u->d->role == STATION || !BO(*u, alive)) {
		return;
	}
	double &xp = FL(*u, xp);
	xp += dmg / (FL(*u, hull_max) + FL(*u, shield_max));
	if (xp >= k_stars[stars]) {
		stars++;
		FL(*u, hull) = MIN(FL(*u, hull_max), FL(*u, hull) + FL(*u, hull_max) * 0.2);
		_ev(e_star, V2(*u, pos), u->d->length, u->team, stars);
	}
}

// ------------------------------------------------------------------ Aufräumen und Auskunft

// Nimmt zerstörte Schiffe aus allen Listen. Falsch, wenn keine dabei waren.
bool Kern::sweep() {
	Array &us = SIM_A(units);
	int n = us.size();
	bool dirty = false;
	for (int i = 0; i < n && !dirty; i++) {
		dirty = !*VI::get_bool(&_raw(_obj(us[i]))[UF.alive]);
	}
	if (!dirty) {
		return false;
	}
	Array gone;   // hält sie fest, bis kein Verweis mehr auf sie zeigt
	Dictionary &by_id = *VI::get_dictionary(&S[SF.by_id]);
	auto dead = [&](const Variant &v) {
		Object *o = _obj(v);
		return o && !*VI::get_bool(&_raw(o)[UF.alive]);
	};
	for (int i = 0; i < n; i++) {
		Object *o = _obj(us[i]);
		Variant *m = _raw(o);
		if (*VI::get_bool(&m[UF.alive])) {
			if (dead(m[UF.target])) {
				m[UF.target] = Variant();
			}
			if (dead(m[UF.target2])) {
				m[UF.target2] = Variant();
			}
		} else {
			gone.push_back(us[i]);
			by_id.erase(m[UF.id]);
		}
	}
	for (int i = 0; i < gone.size(); i++) {
		Variant *m = _raw(_obj(gone[i]));
		m[UF.target] = Variant();
		m[UF.target2] = Variant();
		m[UF.forced] = Variant();
		m[UF.mission] = Variant();
		m[UF.grip] = Variant();
		Array &seers = *VI::get_array(&m[UF.seers]);
		for (int k = 0; k < seers.size(); k++) {
			seers[k] = Variant();
		}
	}
	auto thin = [&](Array &a) {
		int k = 0;
		for (int i = 0; i < a.size(); i++) {
			if (!dead(a[i])) {
				if (k != i) {
					a[k] = a[i];
				}
				k++;
			}
		}
		a.resize(k);
	};
	thin(us);
	for (int which = 0; which < 2; which++) {
		Array lists = which ? SIM_A(foes) : SIM_A(team_units);
		for (int i = 0; i < lists.size(); i++) {
			Array a = lists[i];
			thin(a);
		}
	}
	for (Ent *e : late) {
		memdelete(e);
	}
	late.clear();
	ents.clear();   // zeigt sonst auf Gelöschtes
	for (Grid &g : grids) {
		g.item.clear();
	}
	grids.clear();
	moored.clear();
	return true;
}

void Kern::find(Object *u, double look) {
	if (ready && !ents.is_empty()) {
		_find(*_ent(u), look);
	}
}

// Eigene Schiffe im Umkreis, das Schiff selbst eingeschlossen.
Array Kern::around(Object *p_u, double r) {
	Array out;
	Array &us = SIM_A(units);
	out.set_typed(us.get_element_type());
	if ((int)ents.size() != us.size() || grids.is_empty()) {
		_sync();
	}
	Ent &u = *_ent(p_u);
	Vector2 p = V2(u, pos);
	_each(u.side, p, r + 30.0, [&](const Spot &s) {
		Ent &o = *s.e;
		if (o.team == u.team && o.d->role == WARSHIP && BO(o, alive) && FL(o, warp) <= 0.0 && V2(o, pos).distance_squared_to(p) < r * r) {
			out.push_back(Variant(o.o));
		}
		return false;
	});
	return out;
}

void Kern::_bind_methods() {
	ClassDB::bind_static_method("Kern", D_METHOD("version"), &Kern::version);
	ClassDB::bind_method(D_METHOD("start", "sim"), &Kern::start);
	ClassDB::bind_method(D_METHOD("sight", "phase"), &Kern::sight);
	ClassDB::bind_method(D_METHOD("separate"), &Kern::separate);
	ClassDB::bind_method(D_METHOD("units"), &Kern::units);
	ClassDB::bind_method(D_METHOD("shots"), &Kern::shots);
	ClassDB::bind_method(D_METHOD("sweep"), &Kern::sweep);
	ClassDB::bind_method(D_METHOD("find", "unit", "look"), &Kern::find);
	ClassDB::bind_method(D_METHOD("around", "unit", "radius"), &Kern::around);
	ClassDB::bind_method(D_METHOD("ink", "look"), &Kern::ink);
	ClassDB::bind_method(D_METHOD("paint", "view", "pens", "k", "dt", "clock", "zoom", "rect", "fx"), &Kern::paint);
	ClassDB::bind_method(D_METHOD("glean", "rect"), &Kern::glean);
	ClassDB::bind_method(D_METHOD("tally", "most"), &Kern::tally);
	ClassDB::bind_method(D_METHOD("blips", "item", "at", "scale", "tones", "picked"), &Kern::blips);
	ClassDB::bind_method(D_METHOD("fleets"), &Kern::fleets);
	ClassDB::bind_method(D_METHOD("light", "turn"), &Kern::light);
	ClassDB::bind_method(D_METHOD("presence", "mids", "rings"), &Kern::presence);
	ClassDB::bind_method(D_METHOD("supply", "team"), &Kern::supply);
}
