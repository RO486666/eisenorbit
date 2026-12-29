#pragma once
// Plätze der GDScript-Variablen im Speicher, einmal nach Namen nachgeschlagen.

#define F(n) int n = -1;
#define SIM_FIELDS F(events) F(size) F(bounds) F(time) F(tick) F(winner) F(teams) F(sides) F(units) F(team_units) F(foes) F(by_id) F(points) F(system) \
	F(zones) F(fallen) F(rng) F(shot_n) F(shot_pos) F(shot_vel) F(shot_ttl) F(shot_dmg) F(shot_kind) F(shot_team) F(shot_weapon) F(shot_target) F(shot_by) \
	F(probes) F(missions) F(swarm) F(fog)
#define UNIT_FIELDS F(nr) F(id) F(team) F(side) F(def) F(alive) F(reach_own) F(spine) F(pos) F(prev_pos) F(rot) F(prev_rot) F(vel) F(push) F(steer) F(dodge) F(wish) \
	F(room) F(moored) F(asleep) F(lane) F(helm) F(quarter) F(deck) F(lift) F(busy) F(soft) F(over) F(calm) F(touch) F(stuck) F(jam) F(march) F(bear) F(gait) F(hull) F(hull_max) F(shield) F(shield_max) F(shield_wait) F(flash) F(hit_dir) F(order) F(goal) F(goal_rot) \
	F(pace) F(engage) F(target) F(target2) F(forced) F(scan) F(passing) F(cds) F(bursts) F(mount) F(seers) F(sight2) F(seen) F(zone) F(hidden) F(reveal) F(cruise) \
	F(warp) F(warp_seen) F(building) F(mission) F(home) F(wing_n) F(wing_t) F(bay) F(landed) F(launching) F(fuel) F(mod_cd) F(mod_on) F(swift) F(rapid) F(armor) \
	F(covered) F(held) F(stun) F(aim) F(grip) F(xp) F(stars) F(broke) F(broke_t) F(parts) F(lost) F(mend_t) F(pick) \
	F(fade) F(selected) F(group) F(gaze) F(trained)
#define TEAM_FIELDS F(side) F(alive) F(charge) F(levels) F(cheats) F(manual) F(damage) F(wit) F(steady) F(focus)
#define POINT_FIELDS F(pos) F(owner)
#define MISSION_FIELDS F(kind) F(side) F(a) F(b) F(firm) F(hurry)
#define FOG_FIELDS F(off) F(cols) F(rows) F(stamp) F(_tick) F(known) F(drawn)
#define PEN_FIELDS F(_buf) F(_n) F(_cap)

struct SimFields { SIM_FIELDS };
struct UnitFields { UNIT_FIELDS };
struct TeamFields { TEAM_FIELDS };
struct PointFields { POINT_FIELDS };
struct MissionFields { MISSION_FIELDS };
struct FogFields { FOG_FIELDS };
struct PenFields { PEN_FIELDS };
#undef F
