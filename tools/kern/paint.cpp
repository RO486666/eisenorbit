// Zeichnen großer Schlachten: füllt die Puffer von SpriteBatch direkt, statt jedes Schiff in GDScript durchzugehen.
// Dieselben Bilder wie in scripts/view/battle_view.gd. Seltenes (Türme, Module, Schwarm-Asteroiden ...) zeichnet das Spiel
// weiterhin selbst, dafür ruft paint() die Funktionen dort zurück.
#include "kern_macros.h"

#include "servers/rendering/rendering_server.h"

static const float FLAT = 0.762f, HIGH = 0.85f * 0.762f;   // wie in hull.gdshader

#define F(n) #n,
static const char *const FOG_NAMES[] = { FOG_FIELDS };
static const char *const PEN_NAMES[] = { PEN_FIELDS };
#undef F

static _ALWAYS_INLINE_ Vector2 lay(Vector2 p) {
	return Vector2(p.x, p.y * FLAT);
}
static _ALWAYS_INLINE_ Color tone(const Color &c, float a) {
	return Color(c.r, c.g, c.b, a);
}

static void colors(LocalVector<Color> &to, const Array &from) {
	to.clear();
	for (int i = 0; i < from.size(); i++) {
		to.push_back(from[i]);
	}
}

// Einmal zu Beginn des Gefechts: Bilder, Farben, Düsen und Türme.
bool Kern::ink(const Dictionary &look) {
	inked = false;
	Object *fog = _obj(S[SF.fog]);
	if (!ready || !fog || !LOOK_UP(fog, FOG_NAMES, GF)) {
		return false;
	}
	colors(c_shot, look["shot"]);
	colors(c_trail, look["trail"]);
	colors(c_warp, look["warp"]);
	colors(c_bar, look["bar"]);
	c_gold = look["gold"];
	skins.clear();
	Array sk = look["skins"];
	for (int i = 0; i < sk.size(); i++) {
		skins.push_back(sk[i]);
	}
	sizes.clear();
	PackedVector2Array sz = look["sizes"];
	for (int i = 0; i < sz.size(); i++) {
		sizes.push_back(sz[i]);
	}
	a_bolt = look["bolt"];
	a_core = look["core"];
	a_glow = look["glow"];
	a_ring = look["ring"];
	a_trail = look["streak"];
	a_star = look["star"];
	a_engine = look["engine"];
	a_weapon = look["weapon"];
	a_shield = look["shield"];
	a_wing = look["wing"];
	rocket = look["rocket"];
	ghost = look["ghost"];
	skin = look["skin"];
	models.clear();
	PackedFloat32Array ratio = look["ratio"];
	Array jets = look["jets"], turrets = look["turrets"];
	int first = look["turret"];
	for (int i = 0; i < ratio.size(); i++) {
		Model m;
		m.ratio = ratio[i];
		Array js = jets[i];
		for (int k = 0; k < js.size(); k++) {
			Vector3 j = js[k];
			m.jets.push_back(Jet{ (float)j.x, (float)j.y, (float)j.z });
		}
		PackedFloat32Array ts = turrets[i];
		for (int k = 0; k + 5 < ts.size(); k += 6) {
			m.turrets.push_back(Turret{ ts[k], ts[k + 1], ts[k + 2], ts[k + 3], ts[k + 4] > 0 ? 0.0f : (float)Math::PI, first + (int)ts[k + 5] });
		}
		models.push_back(m);
	}
	Dictionary ids = look["ids"];
	const Array keys = ids.keys();
	for (int i = 0; i < keys.size(); i++) {
		Object *o = keys[i].get_validated_object();
		_def(o);
		defs[o]->pic = ids[keys[i]];
	}
	inked = true;
	return true;
}

// Nach jedem Rückruf ins Spiel: Dort können die Puffer umgezogen sein.
void Kern::_open() {
	for (Pen &b : pen) {
		b.w = VI::get_float32_array(&b.m[NF._buf])->ptrw();
		b.n = VI::get_int(&b.m[NF._n]);
		b.cap = *VI::get_int(&b.m[NF._cap]);
	}
}

_ALWAYS_INLINE_ void Kern::_put(Pen &b, float pic, Vector2 p, double rot, float w, float h, const Color &c, float y, float z, float q) {
	if (*b.n >= b.cap) {
		return;
	}
	float *o = b.w + (*b.n)++ * 16;
	float co = 1, si = 0;
	if (rot != 0) {
		co = Math::cos(rot);
		si = Math::sin(rot);
	}
	o[0] = co * w;
	o[1] = -si * h;
	o[3] = p.x;
	o[4] = si * w;
	o[5] = co * h;
	o[7] = p.y;
	o[8] = c.r;
	o[9] = c.g;
	o[10] = c.b;
	o[11] = c.a;
	o[12] = pic;
	o[13] = y;
	o[14] = z;
	o[15] = q;
}

_ALWAYS_INLINE_ void Kern::_sprite(Pen &b, int pic, Vector2 p, double rot, float w, const Color &c) {
	_put(b, pic, p, rot, w, w * sizes[pic].y / sizes[pic].x, c);
}

// Rumpf und seine Drehtürme, wie HullBatch.sprite(). at: Ziel, damit nah am Gegner jeder Turm einzeln zielt.
void Kern::_hull(int pic, Vector2 p, double rot, float w, const Color &c, float flash, float harm, double gaze, double trained, const Vector2 *at, float least, int lost) {
	const int no = pic % ghost % skin;
	const Model &m = models[no];
	_put(pen[SHIPS], pic, p, rot, w, w * m.ratio, c, flash, harm, lost);
	if (m.turrets.is_empty()) {
		return;
	}
	const Vector2 fore = dir_of(rot);
	const Vector2 side(-fore.y, fore.x);
	const double mid = at ? (*at - p).angle() : 0;
	for (const Turret &t : m.turrets) {
		const float size = t.size * w;
		if (size < least) {
			continue;
		}
		bool torn = false;   // sitzt auf einer abgeschossenen Zone
		for (int z = 0; lost && z < 4; z++) {
			torn = torn || ((lost >> z & 1) && Math::abs(t.x - k_part_at[z] / 1.12) < 0.085);
		}
		if (torn) {
			continue;
		}
		const Vector2 off = fore * (t.x * w) + side * (t.y * w);
		double turn = rot + t.rest;
		if (trained > 0) {
			double to = gaze;
			if (at) {
				to += wrap_pi((*at - p - off).angle() - mid);
			}
			turn = Math::lerp_angle(turn, to, trained);
		}
		_put(pen[SHIPS], t.pic + pic - no, p + lay(off) - Vector2(0, t.z * w * HIGH), turn, size, size * models[t.pic].ratio, c, flash, harm);
	}
}

void Kern::_jets(const Ent &u, Vector2 p, double rot, int pic, double go, double fade, double clock, double zoom) {
	const Def &d = *u.d;
	Vector2 dir = lay(dir_of(rot));
	const Vector2 side = lay(Vector2(Math::sin(rot), -Math::cos(rot)));
	const float brief = dir.length();
	rot = dir.angle();
	const Color &c = c_trail[u.team];
	const float a = fade * MIN(1.0, go * 1.4);
	const float w = d.length * 1.12;
	const LocalVector<Jet> &jets = models[pic % ghost % skin].jets;
	if (jets.is_empty() || d.length * zoom < 34.0) {
		float tl = d.length * (0.35 + 0.75 * go) * (d.tier == 0 ? 1.5 : 1.0);
		_put(pen[GLOW], a_trail, p - dir * (d.length * 0.44 + tl * 0.5), rot, tl * brief, d.radius * 1.15, tone(c, c.a * a));
		return;
	}
	const float flick = 0.92 + 0.08 * Math::sin(clock * 47.0 + u.id * 3.1);
	for (const Jet &j : jets) {
		float r = j.r * w;
		Vector2 at = p + dir * (j.x * w) + side * (-j.y * w);
		float tl = (r * 6.0 + d.length * 0.16) * (0.35 + 0.8 * go) * flick;
		_put(pen[GLOW], a_trail, at - dir * tl * 0.46, rot, tl * brief, r * 4.4, tone(c, MIN(1.0f, c.a * 1.5f) * a));
		_put(pen[GLOW], a_trail, at - dir * tl * 0.25, rot, tl * brief * 0.55, r * 2.2, Color(1, 1, 1, 0.9 * a));
		_sprite(pen[SHOTS], a_glow, at, 0, r * 5.0 * flick, tone(c.lerp(Color(1, 1, 1), 0.4), 0.8 * a));
	}
}

void Kern::_call(Object *view, const StringName &name, const Variant *a, const Variant *b, const Variant *c, const Variant *d, const Variant *e, const Variant *f) {
	const Variant *args[6] = { a, b, c, d, e, f };
	int n = 0;
	while (n < 6 && args[n]) {
		n++;
	}
	Callable::CallError err;
	view->callp(name, args, n, err);
	_open();
}

bool Kern::_clear(const Variant *fog, Vector2 p) const {
	if (*VI::get_bool(&fog[GF.off])) {
		return true;
	}
	const int cols = *VI::get_int(&fog[GF.cols]), rows = *VI::get_int(&fog[GF.rows]);
	const int x = int(p.x / 100.0), y = int(p.y / 100.0);
	return x >= 0 && y >= 0 && x < cols && y < rows && (*VI::get_int32_array(&fog[GF.stamp]))[x + y * cols] > *VI::get_int(&fog[GF._tick]) - 30;
}

void Kern::paint(Object *view, const Array &pens, double k, double dt, double clock, double zoom, const Rect2 &vr, bool fx) {
	if (!inked || pens.size() != PENS) {
		return;
	}
	for (int i = 0; i < PENS; i++) {
		Object *o = _obj(pens[i]);
		if (NF._buf < 0 && !LOOK_UP(o, PEN_NAMES, NF)) {
			return;
		}
		pen[i].m = _raw(o);
	}
	_open();
	const Array &us = SIM_A(units);
	const bool beasts = _obj(S[SF.swarm]) != nullptr;
	const double time = SIM_F(time), hold = (1.0 - k) * step;
	const double bar_h = CLAMP(4.2 / zoom, 4.5, 11.0);
	const bool small_bars = zoom > 0.34;
	const float least = 2.6 / zoom;
	const Vector2 field = *VI::get_vector2(&S[SF.size]);
	const Rect2 wide = vr.grow(5400);
	const int hc = int(field.x / 250) + 1, hr = int(field.y / 250) + 1;
	_haze.resize(hc * hr);
	memset(_haze.ptr(), 0, _haze.size());
	for (LocalVector<Object *> &l : layer) {
		l.clear();
	}
	for (int i = 0; i < us.size(); i++) {
		Variant *m = _raw(_obj(us[i]));
		if (*VI::get_bool(&m[UF.alive])) {
			const Def &d = *_def(_obj(m[UF.def]));
			const int at = d.row == 0 ? LAYERS - 1 : (int(Math::round(*VI::get_float(&m[UF.lift]))) + int(k_decks)) * 4 + 3 - MIN(d.tier, 3);
			layer[CLAMP(at, 0, LAYERS - 1)].push_back(_obj(us[i]));
		}
	}
	// Von unten nach oben, auf gleicher Höhe die Großen zuerst: Jäger fliegen sichtbar über allen.
	for (int row = 0; row < LAYERS; row++) {
		for (Object *o : layer[row]) {
			Ent u;
			u.o = o;
			u.m = _raw(o);
			u.d = _def(OB(u, def));
			u.id = IN(u, id);
			u.side = IN(u, side);
			u.team = IN(u, team);
			const Def &d = *u.d;
			const int tier = d.tier;
			const Vector2 pos = V2(u, pos);
			if (FL(u, warp) > 0.0) {
				if (BO(u, warp_seen) && wide.has_point(pos)) {
					static const StringName s_warp("_kern_warp");
					Variant a(u.o), b((FL(u, warp) + hold));
					_call(view, s_warp, &a, &b);
				}
				continue;
			}
			if (u.side == 0) {   // Sichtkreis: Wo viele beisammen sind, genügen ein paar
				uint8_t &h = _haze[CLAMP(int(pos.x / 250), 0, hc - 1) + CLAMP(int(pos.y / 250), 0, hr - 1) * hc];
				if (h < 4) {
					h++;
					float s = d.sight * 2.6;
					_put(pen[HAZE], a_glow, pos, 0, s, s, Color(1, 1, 1));
				}
			}
			const bool shown = u.side == 0 || (IN(u, seen) & 1);
			double &fade = FL(u, fade);
			fade = Math::move_toward(fade, shown ? 1.0 : 0.0, dt * 4.0);
			if (shown && !Math::is_nan(FL(u, aim))) {
				static const StringName s_lance("_kern_lance");
				Variant a(u.o), b(k), c(dt);
				_call(view, s_lance, &a, &b, &c);
			}
			if (fade <= 0.0 || d.pic < 0) {
				continue;
			}
			Vector2 p = V2(u, prev_pos).lerp(pos, k);
			if (!vr.has_point(p)) {
				continue;
			}
			p.y -= FL(u, lift) * 11.0;
			double rot = Math::lerp_angle(FL(u, prev_rot), FL(u, rot), k);
			const int pic = d.pic + skins[u.team];
			const double health = FL(u, hull) / FL(u, hull_max);
			const double harm = CLAMP(1.0 - health * 1.15, 0.0, 1.0);
			const bool beast = beasts && u.team == 1;
			if (d.role == TOWER) {
				static const StringName s_tower("_kern_tower");
				Variant a(u.o), b(p), c(rot), e(pic), f(harm), g(bar_h);
				_call(view, s_tower, &a, &b, &c, &e, &f, &g);
				continue;
			}
			if (fx && harm > 0.42 && tier > 0 && Math::randf() < dt * (2.0 + 5.0 * tier) * harm) {
				static const StringName s_smoke("_kern_smolder");
				Variant a(u.o), b(p), c(rot);
				_call(view, s_smoke, &a, &b, &c);
			}
			const double speed = V2(u, vel).length();
			if (tier < 3) {
				double go = MIN(speed / d.speed, 2.2);
				if (go > 0.08 && !beast && !_gone(u, P_ENGINE)) {
					_jets(u, p, rot, pic, go, fade, clock, zoom);
				}
			} else {
				static const StringName s_yard("_kern_yard");
				Variant a(u.o), b(p);
				_call(view, s_yard, &a, &b);
			}
			if (BO(u, selected)) {
				float ring = d.length * 1.12 + 14.0;
				_put(pen[GLOW], a_ring, p, 0, ring, ring * FLAT, Color(0.5, 1.0, 0.75, 0.75));
			}
			double veil = 1.0;
			if (BO(u, hidden)) {
				veil = d.stealth ? 0.5 + 0.08 * Math::sin(clock * 3.0 + u.id) : 0.8;
			}
			const double lift = FL(u, lift);
			const float lit = 1.0 + (lift > 0.0 ? 0.10 : 0.17) * lift;
			double width = d.length * 1.12 * (1.0 + 0.05 * lift);
			if (beasts && d.odd) {
				static const StringName s_odd("_kern_odd");
				Variant a(u.o), b(p), c(pic), e(veil), f(harm);
				_call(view, s_odd, &a, &b, &c, &e, &f);
			} else {
				if (beast) {   // Lebendiges schlängelt sich und atmet
					double beat = clock * (tier == 0 ? 9.0 : 4.0 / tier) + u.id * 1.7;
					rot += Math::sin(beat) * (tier == 0 ? 0.10 : 0.045 / tier) * CLAMP(speed / MAX(d.speed, 1.0), 0.15, 1.0);
					width *= 1.0 + 0.012 * Math::sin(beat * 0.6);
				}
				if (IN(u, over) & ((1 << (int(Math::round(lift)) + int(k_decks))) - 1)) {   // Unter ihm ist einer: Auf den fällt sein Schatten.
					_put(pen[SHIPS], pic, p + Vector2(16, 24), rot, width, width * models[pic % ghost % skin].ratio, Color(0, 0, 0, 0.36 * fade * veil));
				}
				// Geschütze drehen sich zum Ziel und danach langsam wieder in Ruhelage
				double &gaze = FL(u, gaze), &trained = FL(u, trained);
				Object *to = OB(u, target);
				Vector2 at;
				bool on = false;
				if (!models[d.pic].turrets.is_empty()) {
					if (to && FL(u, stun) <= time) {
						Variant *tm = _raw(to);
						at = VI::get_vector2(&tm[UF.prev_pos])->lerp(*VI::get_vector2(&tm[UF.pos]), k);
						on = at.distance_to(p) < d.reach * 1.15;
					}
					if (on) {
						double want = wrap_pi((at - p).angle() - rot);
						if (trained <= 0.0) {
							gaze = want;
						}
						double rate = dt * (tier == 0 ? 5.0 : (tier == 1 ? 3.0 : 2.0));
						gaze = wrap_pi(gaze + CLAMP(wrap_pi(want - gaze), -rate, rate));
						trained = MIN(1.0, trained + dt * 1.4);
					} else {
						trained = MAX(0.0, trained - dt * 0.35);
					}
				}
				_hull(pic, p, rot, width, Color(lit, lit, lit, fade * veil), FL(u, flash) * 0.6, harm, rot + gaze, trained * trained * (3.0 - 2.0 * trained), on ? &at : nullptr, least, IN(u, lost));
			}
			bool extra = FL(u, stun) > time || FL(u, covered) > 0.0 || d.aura > 0.0 || d.role == DRONE || IN(u, broke) != INTACT || IN(u, lost) != 0;
			const PackedFloat32Array &mod_on = F32(u, mod_on);
			for (int i = 0; i < mod_on.size() && !extra; i++) {
				extra = mod_on[i] > 0.0f;
			}
			if (extra) {
				static const StringName s_extra("_kern_extras");
				Variant a(u.o), b(p), c(rot), e(fx), f(dt);
				_call(view, s_extra, &a, &b, &c, &e, &f);
			}
			if (d.role == DRONE || tier == 3 || OB(u, home) || (tier == 0 && !small_bars && !BO(u, selected))) {
				continue;
			}
			const float bw = CLAMP(d.length * 0.82, 24.0, 170.0);
			Color bc = c_bar[u.team];
			bc.a = fade;
			const double shield_max = FL(u, shield_max);
			const float split = shield_max > 0.0 ? 0.42 : 0.0;
			const Vector2 top = p + Vector2(0, -d.radius - 9.0 - bar_h);
			_put(pen[BARS], 9000.0f, top, 0, bw, bar_h * (split > 0.0f ? 1.5 : 1.0), bc, split, FL(u, shield) / MAX(1.0, shield_max), health);
			const float tag = bar_h * 2.9;
			const int stars = IN(u, stars);
			for (int i = 0; i < stars; i++) {
				_put(pen[BARS], a_star, top + Vector2((i - (stars - 1) * 0.5) * tag, -bar_h - tag * 0.5), 0, tag, tag, tone(c_gold, fade));
			}
			const int broke = IN(u, broke);
			if (broke != INTACT && Math::fmod(clock, 0.7) < 0.5) {
				_put(pen[BARS], broke == ENGINE ? a_engine : (broke == WEAPONS ? a_weapon : a_shield), top + Vector2(bw * 0.5 + tag, 0), 0, tag * 1.35, tag * 1.35, Color(1.0, 0.55, 0.3, fade));
			}
			if (IN(u, lost) != 0) {
				Vector2 spot = top + Vector2(bw * 0.5 + tag, 0);
				const int icon[4] = { a_engine, a_weapon, a_shield, a_wing };
				for (int z = 0; z < 4; z++) {
					if (_gone(u, z)) {
						_put(pen[BARS], icon[z], spot, 0, tag * 1.35, tag * 1.35, Color(1.0, 0.45, 0.25, fade));
						spot.x += tag * 1.4;
					}
				}
			}
		}
	}
	const int n = SIM_I(shot_n);
	const Vector2 *sp = VI::get_vector2_array(&S[SF.shot_pos])->ptr(), *sv = VI::get_vector2_array(&S[SF.shot_vel])->ptr();
	const int32_t *st = VI::get_int32_array(&S[SF.shot_team])->ptr(), *sk = VI::get_int32_array(&S[SF.shot_kind])->ptr();
	const Variant *fog = _raw(_obj(S[SF.fog]));
	for (int i = 0; i < n; i++) {
		const Vector2 v = sv[i], p = sp[i] - v * hold;
		if (!vr.has_point(p) || !_clear(fog, p)) {
			continue;
		}
		const Color &c = c_shot[st[i]];
		const double a = v.angle();
		switch (sk[i]) {
			case LASER:
				_put(pen[SHOTS], a_bolt, p, a, 44, 7, c);
				break;
			case PLASMA:
				_put(pen[SHOTS], a_bolt, p, a, 46, 17, c);
				_put(pen[SHOTS], a_glow, p, a, 40, 34, tone(c, 0.55));
				break;
			case FLAK:
				_put(pen[SHOTS], a_bolt, p, a, 20, 5, Color(1.0, 0.9, 0.55));
				break;
			case ROCKET:
				if (beasts && st[i] == 1) {   // ein Klumpen Säure, der Fäden zieht
					float fat = 1.0 + 0.15 * Math::sin(clock * 16.0 + i);
					_put(pen[SHOTS], a_core, p, a, 26.0 * fat, 22.0 / fat, c);
					_put(pen[SHOTS], a_glow, p, a, 74, 60, tone(c, 0.6));
					_put(pen[GLOW], a_trail, p - v.normalized() * 40, a, 80, 24, tone(c, 0.7));
				} else {
					_put(pen[SHIPS], rocket + skins[st[i]], p, a, 26, 26 * models[rocket].ratio, Color(1, 1, 1));
					_put(pen[GLOW], a_trail, p - v.normalized() * 34, a, 52, 14, Color(1, 0.65, 0.3, 0.9));
				}
				break;
		}
	}
}

// Wirft Schüsse und Treffer weg, die niemand sieht, und dünnt sie aus, wenn es viel zu viele sind.
void Kern::glean(const Rect2 &rect) {
	PackedFloat32Array &ev = *VI::get_float32_array(&S[SF.events]);
	const int n = ev.size();
	if (n < 6 * 24 || !inked) {
		return;
	}
	const Variant *fog = _raw(_obj(S[SF.fog]));
	float *w = ev.ptrw();
	int many = 0;
	for (int i = 0; i < n; i += 6) {
		if (w[i] == e_shot || w[i] == e_hit || w[i] == e_shield) {
			Vector2 p(w[i + 1], w[i + 2]);
			if (!rect.has_point(p) || !_clear(fog, p)) {
				w[i] = -1;
			} else {
				many++;
			}
		}
	}
	const float keep = many > 90 ? 90.0f / many : 1.0f;
	int k = 0;
	for (int i = 0; i < n; i += 6) {
		if (w[i] < 0 || (keep < 1.0f && (w[i] == e_shot || w[i] == e_hit || w[i] == e_shield) && Math::randf() > keep)) {
			continue;
		}
		if (k != i) {
			memmove(w + k, w + i, 6 * sizeof(float));
		}
		k += 6;
	}
	ev.resize(k);
}

// Für Squads.scan(): je Verband [Schiffe, Summe der Orte, oberster Rand, größtes Schiff, Leben, gewählt, Auftrag, unter Feuer]
Array Kern::tally(int most) {
	struct Sum {
		int n = 0, picked = 0;
		Vector2 pos;
		double top = 1e30, life = 0;
		const Def *lead = nullptr;
		Object *job = nullptr;
		bool hot = false;
	};
	LocalVector<Sum> all;
	all.resize(most);
	Array list = SIM_A(team_units)[0];
	for (int i = 0; i < list.size(); i++) {
		Ent u;
		u.m = _raw(_obj(list[i]));
		int g = IN(u, group);
		if (g < 1 || g > most || !BO(u, alive)) {
			continue;
		}
		const Def *d = _def(OB(u, def));
		Sum &f = all[g - 1];
		Vector2 p = V2(u, pos);
		f.n++;
		f.pos += p;
		f.top = MIN(f.top, p.y - d->radius);
		if (!f.lead || d->length > f.lead->length) {
			f.lead = d;
		}
		f.life += (FL(u, hull) + FL(u, shield)) / (FL(u, hull_max) + FL(u, shield_max));
		f.picked += BO(u, selected);
		if (Object *j = OB(u, mission)) {
			f.job = j;
		}
		f.hot = f.hot || FL(u, flash) > 0.0 || FL(u, shield_wait) > 2.5;
	}
	Array out;
	for (const Sum &f : all) {
		Array a;
		if (f.n) {
			a = Array{ f.n, f.pos, f.top, Variant(f.lead->o), f.life, f.picked, Variant(f.job), f.hot };
		}
		out.push_back(a);
	}
	return out;
}

// Punkte auf der kleinen Karte.
void Kern::blips(const RID &item, Vector2 at, double k, const PackedColorArray &tones, const Color &picked) {
	const Array &us = SIM_A(units);
	PackedVector2Array pts;
	PackedColorArray cols;
	PackedInt32Array idx;
	auto dot = [&](Vector2 p, float s, const Color &c) {
		int b = pts.size();
		s *= 0.5f;
		pts.push_back(p + Vector2(-s, -s));
		pts.push_back(p + Vector2(s, -s));
		pts.push_back(p + Vector2(s, s));
		pts.push_back(p + Vector2(-s, s));
		for (int i = 0; i < 4; i++) {
			cols.push_back(c);
		}
		for (int i : { 0, 1, 2, 0, 2, 3 }) {
			idx.push_back(b + i);
		}
	};
	static const float big[4] = { 2.0f, 3.2f, 5.0f, 10.0f };
	for (int i = 0; i < us.size(); i++) {
		Ent u;
		u.m = _raw(_obj(us[i]));
		if (IN(u, side) != 0 && !(IN(u, seen) & 1)) {
			continue;
		}
		const Def *d = _def(OB(u, def));
		if (d->role == DRONE) {
			continue;
		}
		Vector2 p = at + V2(u, pos) * k;
		if (d->role == FREIGHT) {
			dot(p, 4.4f, Color(1.0f, 0.706f, 0.353f));
		} else if (d->role == TOWER) {
			dot(p, 3.2f, tones[IN(u, team)].lightened(0.4));
		} else {
			dot(p, big[d->tier], BO(u, selected) ? picked : tones[IN(u, team)]);
		}
	}
	if (!idx.is_empty()) {
		RenderingServer::get_singleton()->canvas_item_add_triangle_array(item, idx, pts, cols);
	}
}

// Für die Marken der weit herausgezoomten Karte: Feld * 8 + Mannschaft -> [Summe der Orte, Schiffe, größte Klasse, gewählt]
Dictionary Kern::fleets() {
	struct Sum {
		Vector2 pos;
		int n = 0, tier = 0;
		bool picked = false;
	};
	HashMap<int, Sum> all;
	if (!_map()) {
		return Dictionary();
	}
	const Array &us = SIM_A(units);
	for (int i = 0; i < us.size(); i++) {
		Ent u;
		u.m = _raw(_obj(us[i]));
		const Def *d = _def(OB(u, def));
		if (d->role != WARSHIP || OB(u, home) || FL(u, warp) > 0.0 || (IN(u, side) != 0 && !(IN(u, seen) & 1)) || (IN(u, team) == 0 && IN(u, group) > 0)) {
			continue;
		}
		Vector2 p = V2(u, pos);
		int c = _cell(p);
		Sum &f = all[c * 8 + IN(u, team)];
		f.pos += p;
		f.n++;
		f.tier = MAX(f.tier, d->tier);
		f.picked = f.picked || BO(u, selected);
	}
	Dictionary out;
	for (const KeyValue<int, Sum> &kv : all) {
		out[kv.key] = Array{ kv.value.pos, kv.value.n, kv.value.tier, kv.value.picked };
	}
	return out;
}

// ------------------------------------------------------------------ Zählen für das Spiel

// Welcher Punkt zu welchem Planeten gehört, siehe StarSystem.cell_at().
bool Kern::_map() {
	if (tile_cols == 0) {
		Object *sys = _obj(S[SF.system]);
		tiles = sys->get("_tiles");
		tile_cols = sys->get("_cols");
		tile_rows = sys->get("_rows");
		if (tiles.size() != tile_cols * tile_rows) {
			tile_cols = 0;
		}
	}
	return tile_cols > 0;
}

// Fog.step(): Jeder Schritt deckt ein Achtel der Schiffe auf.
bool Kern::light(int turn) {
	Object *fog = _obj(S[SF.fog]);
	if (GF.off < 0 && !LOOK_UP(fog, FOG_NAMES, GF)) {
		return false;
	}
	Variant *f = _raw(fog);
	const int cols = *VI::get_int(&f[GF.cols]), rows = *VI::get_int(&f[GF.rows]);
	const int32_t now_tick = *VI::get_int(&f[GF._tick]);
	int32_t *stamp = VI::get_int32_array(&f[GF.stamp])->ptrw();
	uint8_t *known = VI::get_byte_array(&f[GF.known])->ptrw();
	bool fresh = false;
	const Array &lists = SIM_A(team_units);
	for (int t = 0; t < lists.size(); t++) {
		Array list = lists[t];
		for (int i = turn; i < list.size(); i += 8) {
			Ent u;
			u.m = _raw(_obj(list[i]));
			if (IN(u, side) != 0) {
				break;
			}
			if (!BO(u, alive) || FL(u, warp) > 0.0 || OB(u, home) || FL(u, building) > 0.0) {
				continue;
			}
			const Vector2 p = V2(u, pos);
			const float cx = p.x / 100.0f - 0.5f, cy = p.y / 100.0f - 0.5f, r = _def(OB(u, def))->sight / 100.0;
			for (int y = MAX(0, (int)Math::ceil(cy - r)); y <= MIN(rows - 1, (int)Math::floor(cy + r)); y++) {
				const float w = Math::sqrt(MAX(0.0f, r * r - (y - cy) * (y - cy)));
				for (int x = MAX(0, (int)Math::ceil(cx - w)); x <= MIN(cols - 1, (int)Math::floor(cx + w)); x++) {
					const int c = y * cols + x;
					stamp[c] = now_tick;
					if (!known[c * 2 + 1]) {
						known[c * 2 + 1] = 255;
						fresh = true;
					}
				}
			}
		}
	}
	if (fresh) {
		(*VI::get_int(&f[GF.drawn]))++;
	}
	return true;
}

// Flottenstärke je Planet und Mannschaft in seinem Ring: [Platz * Mannschaften + Mannschaft]
PackedFloat32Array Kern::presence(const PackedVector2Array &mids, const PackedFloat32Array &rings) {
	PackedFloat32Array out;
	const int n = SIM_A(teams).size();
	out.resize_initialized(mids.size() * n);
	if (!_map()) {
		return out;
	}
	float *w = out.ptrw();
	const Array &us = SIM_A(units);
	for (int i = 0; i < us.size(); i++) {
		Ent u;
		u.m = _raw(_obj(us[i]));
		if (!BO(u, alive) || FL(u, warp) > 0.0) {
			continue;
		}
		const Def *d = _def(OB(u, def));
		if (d->role != WARSHIP) {
			continue;
		}
		const Vector2 p = V2(u, pos);
		const int c = _cell(p);
		if (c < 0 || c >= mids.size() || p.distance_squared_to(mids[c]) >= rings[c] * rings[c]) {
			continue;
		}
		w[c * n + IN(u, team)] += d->supply / (float)d->count;
	}
	return out;
}

// Für _count_supply(): [Limit, Limit wenn jedes Schiff höchstens 1 zählt, Drohnen, [Bergwerke]]
Array Kern::supply(int team) {
	const Array list = SIM_A(team_units)[team];
	double full = 0, flat = 0;
	int drones = 0;
	Array digs;
	for (int i = 0; i < list.size(); i++) {
		Ent u;
		u.o = _obj(list[i]);
		u.m = _raw(u.o);
		const Def *d = _def(OB(u, def));
		if (d->role == DRONE) {
			drones++;
		} else if (d->role == WARSHIP && !OB(u, home)) {
			full += d->supply / (double)d->count;
			flat += MIN(1, d->supply) / (double)d->count;
		} else if (d->duty == 3 && FL(u, building) <= 0.0) {
			digs.push_back(Variant(u.o));
		}
	}
	return Array{ full, flat, drones, digs };
}
