#pragma once
// Kurzschreibweisen für kern.cpp und paint.cpp

#include "core/object/class_db.h"
#include "core/variant/container_type_validate.h"
#include "modules/gdscript/gdscript.h"

#include "kern.h"

typedef VariantInternal VI;

// Aus den Windows-Kopfdateien
#undef near
#undef far
#undef small
#undef IN
#undef OUT
#undef ERROR

#define FL(e, n) (*VI::get_float(&(e).m[UF.n]))
#define IN(e, n) (*VI::get_int(&(e).m[UF.n]))
#define BO(e, n) (*VI::get_bool(&(e).m[UF.n]))
#define V2(e, n) (*VI::get_vector2(&(e).m[UF.n]))
#define OB(e, n) _obj((e).m[UF.n])
#define SET_OB(e, n, ob) (e).m[UF.n] = (ob) ? Variant((Object *)(ob)) : Variant()
#define F32(e, n) (*VI::get_float32_array(&(e).m[UF.n]))
#define SIM_F(n) (*VI::get_float(&S[SF.n]))
#define SIM_I(n) (*VI::get_int(&S[SF.n]))
#define SIM_A(n) (*VI::get_array(&S[SF.n]))

enum { WARSHIP, DRONE, STATION, TOWER, FREIGHT };
enum { SMALL, MID, LARGE };
enum { IDLE, MOVE, ATTACK, HOLD, RETREAT };
enum { INTACT, ENGINE, WEAPONS, SHIELD };
enum { P_ENGINE, P_GUNS, P_SHIELD, P_HANGAR };   // Trefferzonen, Unit.Part
enum { LASER, PLASMA, FLAK, ROCKET, BEAM };
enum { NEBULA, BELT };
enum { M_BOOST, M_PROBE, M_BARRAGE, M_SALVO, M_TRACTOR, M_SHIELD, M_COVER, M_REPAIR, M_HANGAR, M_STRIKE, M_JUMP, M_EMP, M_LANCE };

static _ALWAYS_INLINE_ double wrap_pi(double a) {
	if (a >= -Math::PI && a < Math::PI) {
		return a;
	}
	return Math::wrapf(a, -Math::PI, Math::PI);
}
static _ALWAYS_INLINE_ Vector2 dir_of(double a) {
	return Vector2(cos(a), sin(a));
}

inline Variant *Kern::_raw(Object *o) {
	ScriptInstance *si = o ? o->get_script_instance() : nullptr;
	return si ? static_cast<GDScriptInstance *>(si)->raw_members() : nullptr;
}

inline Object *Kern::_obj(const Variant &v) {
	return v.get_type() == Variant::OBJECT ? const_cast<Object *>(*VI::get_object(&v)) : nullptr;
}

bool look_up(Object *o, const char *const *names, int *at, int n);
#define LOOK_UP(o, names, fields) look_up(o, names, (int *)&fields, sizeof(names) / sizeof(names[0]))
