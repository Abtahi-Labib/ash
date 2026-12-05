"""
make_weapon_data.py - writes data/weapons/katana.tres, sword.tres, spear.tres
from the tables below (CLAUDE.md section 4.8). After that, tune them in the
Godot Inspector. This script will NOT overwrite existing files unless you
pass --force (so Inspector edits are safe).

    python tools/make_weapon_data.py [--force]

Attack tuple:
  (id, name, kind 0=light 1=heavy, startup, active, recovery, window_open, window_close,
   damage, posture, hit_stun, knockback, unparryable, next_light, next_heavy,
   lunge, thrust, swing_from(x,y,z), swing_to(x,y,z) [, requires_skill])
Indices 6 / 7 / 8 are the skill-tree techniques: dash slash (Wind Step),
combo finale after Light 3 (Crescent Finale) and riposte (Riposte).
Finisher tuple:
  (id, name, duration, windup, strike, distance, windup_pose, strike_pose,
   camera_offset, look_height, fov, slowmo_scale, slowmo_time)
"""
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FORCE = "--force" in sys.argv

WEAPONS = {
    "katana": dict(
        name="Katana", light_speed=1.0, reach=1.0, parry=0.20, blade_len=0.9,
        blade_start=0.17, blade_end=0.97, ideal=1.6, close_dist=0.0, close_mult=1.0,
        light_cost=8.0, heavy_cost=18.0, pitch=28.0,
        model="katana.glb", sheath="katana_saya.glb", swing_light=None, swing_heavy=None,
        attacks=[
            ("katana_l1", "Light 1", 0, .30, .10, .30, .40, .70, 10, 8, .35, 1.5, False, 1, 4, .35, 0, (30, -75, -20), (-25, 75, 20)),
            ("katana_l2", "Light 2", 0, .26, .10, .30, .36, .66, 10, 8, .35, 1.5, False, 2, 5, .30, 0, (25, 80, 20), (-20, -75, -20)),
            ("katana_l3", "Light 3", 0, .32, .12, .42, .40, .72, 10, 8, .45, 2.5, False, -1, 7, .50, 0, (75, 0, 0), (-45, 0, 0)),
            ("katana_heavy", "Heavy", 1, .50, .14, .55, 0, 0, 25, 20, .6, 3.5, False, -1, -1, .50, 0, (100, -10, 0), (-55, 5, 0)),
            ("katana_lh", "Rising Cut (L-H)", 1, .42, .14, .50, 0, 0, 25, 20, .6, 3.0, False, -1, -1, .40, 0, (-40, 70, 30), (80, -60, -30)),
            ("katana_llh", "Whirlwind (L-L-H)", 1, .46, .16, .55, 0, 0, 25, 20, .6, 3.5, True, -1, -1, .60, 0, (10, -115, 0), (5, 115, 0)),
            ("katana_dash", "Wind Step Slash", 0, .16, .10, .34, 0, 0, 12, 10, .4, 2.0, False, -1, -1, 1.40, 0, (20, -95, -20), (-20, 90, 20), "wind_step"),
            ("katana_finale", "Crescent Finale (L-L-L-H)", 1, .40, .16, .60, 0, 0, 30, 28, .7, 4.0, False, -1, -1, .70, 0, (60, -150, 0), (-30, 150, 0), "crescent_finale"),
            ("katana_riposte", "Riposte", 1, .16, .12, .45, 0, 0, 22, 30, .6, 3.0, False, -1, -1, .60, 0, (85, -30, 0), (-50, 30, 0), "riposte"),
        ],
        finishers=[
            ("katana_iaido", "Iaido Cut", 2.4, 0.8, 1.3, 1.5, (-35, 70, 0), (-15, -110, 0), (4.4, 0.9, 0.6), 1.2, 50.0, 0.25, 0.7),
            ("katana_judgement", "Heaven's Judgement", 2.7, 1.0, 1.55, 1.3, (115, 0, 0), (-60, 0, 0), (-3.0, 0.45, -2.9), 1.45, 50.0, 0.2, 0.8),
        ],
    ),
    "sword": dict(
        name="Sword", light_speed=0.85, reach=0.95, parry=0.18, blade_len=0.85,
        blade_start=0.17, blade_end=0.94, ideal=1.55, close_dist=0.0, close_mult=1.0,
        light_cost=10.0, heavy_cost=22.0, pitch=35.0,
        model="sword.glb", sheath="sword_sheath.glb",
        swing_light="sword_swing_light.wav", swing_heavy="sword_swing_heavy.wav",
        attacks=[
            ("sword_l1", "Cleave", 0, .32, .12, .34, .44, .76, 12, 10, .4, 2.0, False, 1, 4, .35, 0, (40, -80, -25), (-30, 70, 25)),
            ("sword_l2", "Return Cut", 0, .30, .12, .34, .42, .74, 12, 10, .4, 2.0, False, 2, 5, .30, 0, (30, 85, 25), (-25, -75, -20)),
            ("sword_l3", "Overhead Chop", 0, .36, .14, .46, .46, .80, 13, 12, .5, 3.0, False, -1, 7, .50, 0, (95, 0, 0), (-55, 0, 0)),
            ("sword_heavy", "Crushing Blow", 1, .58, .16, .60, 0, 0, 30, 26, .7, 4.0, False, -1, -1, .55, 0, (120, -15, 0), (-60, 5, 0)),
            ("sword_lh", "Shoulder Breaker", 1, .48, .16, .55, 0, 0, 30, 26, .7, 3.5, False, -1, -1, .45, 0, (60, 80, 35), (-50, -70, -25)),
            ("sword_llh", "Earthsplitter (L-L-H)", 1, .54, .18, .60, 0, 0, 30, 28, .7, 4.0, True, -1, -1, .60, 0, (130, 10, 0), (-65, -5, 0)),
            ("sword_dash", "Charging Cleave", 0, .20, .12, .38, 0, 0, 14, 12, .45, 2.5, False, -1, -1, 1.30, 0, (35, -95, -25), (-30, 85, 25), "wind_step"),
            ("sword_finale", "Iron Crescent (L-L-L-H)", 1, .48, .18, .66, 0, 0, 34, 32, .75, 4.5, False, -1, -1, .75, 0, (70, -150, 0), (-35, 150, 0), "crescent_finale"),
            ("sword_riposte", "Riposte", 1, .20, .14, .50, 0, 0, 26, 34, .65, 3.5, False, -1, -1, .55, 0, (110, -20, 0), (-60, 20, 0), "riposte"),
        ],
        finishers=[
            ("sword_executioner", "Executioner", 2.6, 1.0, 1.5, 1.3, (130, 0, 0), (-65, 0, 0), (4.0, 0.6, 0.0), 1.3, 48.0, 0.2, 0.8),
            ("sword_guardbreaker", "Guard Breaker", 2.4, 0.8, 1.3, 1.4, (20, 100, 30), (-20, -100, -30), (-2.6, 1.1, 3.4), 1.2, 50.0, 0.25, 0.7),
        ],
    ),
    "spear": dict(
        name="Spear", light_speed=0.9, reach=1.35, parry=0.22, blade_len=1.2,
        # The front of the shaft counts too (blunt, weak hits up close), not only the head.
        blade_start=0.45, blade_end=1.36, ideal=2.1, close_dist=1.2, close_mult=0.6,
        light_cost=8.0, heavy_cost=18.0, pitch=6.0,
        model="spear.glb", sheath=None,
        swing_light="spear_thrust.wav", swing_heavy="spear_sweep.wav",
        attacks=[
            ("spear_l1", "Thrust", 0, .28, .10, .30, .38, .68, 10, 8, .35, 1.5, False, 1, 4, .35, .40, (6, -6, 0), (0, 2, 0)),
            ("spear_l2", "Double Thrust", 0, .24, .10, .30, .34, .64, 10, 8, .35, 1.5, False, 2, 5, .30, .45, (10, 8, 0), (2, -2, 0)),
            ("spear_l3", "Sweeping Cut", 0, .32, .14, .44, .42, .74, 10, 8, .45, 2.5, False, -1, 7, .35, 0, (15, -85, -20), (-5, 85, 20)),
            ("spear_heavy", "Piercing Lunge", 1, .52, .14, .60, 0, 0, 22, 18, .6, 3.5, False, -1, -1, .90, .55, (12, 0, 0), (-4, 0, 0)),
            ("spear_lh", "Rising Thrust", 1, .44, .14, .50, 0, 0, 22, 18, .6, 3.0, False, -1, -1, .45, .45, (-25, 0, 0), (28, 0, 0)),
            ("spear_llh", "Whirling Sweep (L-L-H)", 1, .50, .18, .60, 0, 0, 22, 20, .6, 3.5, True, -1, -1, .50, 0, (4, -130, 0), (0, 130, 0)),
            ("spear_dash", "Falcon Lunge", 0, .16, .10, .36, 0, 0, 12, 10, .4, 2.0, False, -1, -1, 1.50, .50, (8, -4, 0), (0, 2, 0), "wind_step"),
            ("spear_finale", "Spinning Moon (L-L-L-H)", 1, .44, .18, .62, 0, 0, 28, 26, .7, 4.0, False, -1, -1, .55, 0, (4, -165, 0), (0, 165, 0), "crescent_finale"),
            ("spear_riposte", "Riposte Thrust", 1, .16, .12, .48, 0, 0, 22, 30, .6, 3.0, False, -1, -1, .60, .55, (12, 0, 0), (-4, 0, 0), "riposte"),
        ],
        finishers=[
            ("spear_impale", "Impale", 2.5, 0.9, 1.4, 1.9, (10, 0, 0), (-8, 0, 0), (3.8, 0.7, 1.2), 1.2, 50.0, 0.2, 0.8),
            ("spear_skybreaker", "Skybreaker", 2.7, 1.0, 1.55, 1.6, (-30, 0, 0), (60, 0, 0), (-3.4, 0.3, -1.8), 1.6, 52.0, 0.2, 0.9),
        ],
    ),
}


def v3(t):
    return "Vector3(%g, %g, %g)" % t


def write(key, w):
    path = os.path.join(ROOT, "data", "weapons", key + ".tres")
    if os.path.exists(path) and not FORCE:
        print("keep", path, "(use --force to overwrite)")
        return
    lines = ['[gd_resource type="Resource" script_class="WeaponData" format=3]', '',
             '[ext_resource type="Script" path="res://scripts/combat/weapon_data.gd" id="1_weapon"]',
             '[ext_resource type="Script" path="res://scripts/combat/attack_data.gd" id="2_attack"]',
             '[ext_resource type="Script" path="res://scripts/combat/finisher_data.gd" id="3_finisher"]',
             '[ext_resource type="PackedScene" path="res://assets/weapons/models/%s" id="4_model"]' % w["model"]]
    if w["sheath"]:
        lines.append('[ext_resource type="PackedScene" path="res://assets/weapons/models/%s" id="5_sheath"]' % w["sheath"])
    if w["swing_light"]:
        lines.append('[ext_resource type="AudioStream" path="res://assets/audio/placeholders/%s" id="6_swl"]' % w["swing_light"])
    if w["swing_heavy"]:
        lines.append('[ext_resource type="AudioStream" path="res://assets/audio/placeholders/%s" id="7_swh"]' % w["swing_heavy"])
    lines.append('')
    for i, a in enumerate(w["attacks"]):
        (aid, name, kind, st, ac, rc, wo, wc, dmg, post, stun, kb, unp, nl, nh, lunge, thrust, f, t) = a[:19]
        skill = a[19] if len(a) > 19 else ""
        lines += ['[sub_resource type="Resource" id="Attack_%d"]' % i, 'script = ExtResource("2_attack")',
                  'id = &"%s"' % aid, 'display_name = "%s"' % name, 'kind = %d' % kind,
                  'startup = %g' % st, 'active = %g' % ac, 'recovery = %g' % rc,
                  'combo_window_open = %g' % wo, 'combo_window_close = %g' % wc,
                  'damage = %s' % float(dmg), 'posture_damage = %s' % float(post), 'hit_stun = %g' % stun,
                  'knockback = %g' % kb, 'unparryable = %s' % ("true" if unp else "false"),
                  'next_on_light = %d' % nl, 'next_on_heavy = %d' % nh, 'requires_skill = &"%s"' % skill,
                  'lunge_distance = %g' % lunge, 'thrust_distance = %g' % thrust,
                  'swing_from = ' + v3(f), 'swing_to = ' + v3(t), '']
    for i, fn in enumerate(w["finishers"]):
        (fid, name, dur, wu, sk, dist, wp, sp, cam, lh, fov, ss, stime) = fn
        lines += ['[sub_resource type="Resource" id="Finisher_%d"]' % i, 'script = ExtResource("3_finisher")',
                  'id = &"%s"' % fid, 'display_name = "%s"' % name, 'animation_name = &"finisher_%s"' % fid,
                  'duration = %g' % dur, 'windup_time = %g' % wu, 'strike_time = %g' % sk,
                  'attacker_distance = %g' % dist, 'windup_pose = ' + v3(wp), 'strike_pose = ' + v3(sp),
                  'camera_offset = ' + v3(cam), 'camera_look_height = %g' % lh, 'camera_fov = %g' % fov,
                  'slowmo_scale = %g' % ss, 'slowmo_time = %g' % stime, '']
    attacks = ", ".join('SubResource("Attack_%d")' % i for i in range(len(w["attacks"])))
    fins = ", ".join('SubResource("Finisher_%d")' % i for i in range(len(w["finishers"])))
    lines += ['[resource]', 'script = ExtResource("1_weapon")', 'weapon_id = &"%s"' % key,
              'display_name = "%s"' % w["name"], 'light_speed_mult = %g' % w["light_speed"],
              'reach_mult = %g' % w["reach"], 'parry_window = %g' % w["parry"],
              'light_stamina_cost = %s' % w["light_cost"], 'heavy_stamina_cost = %s' % w["heavy_cost"],
              'blade_length = %g' % w["blade_len"], 'blade_start = %g' % w["blade_start"],
              'blade_end = %g' % w["blade_end"], 'ideal_distance = %g' % w["ideal"],
              'close_range_distance = %g' % w["close_dist"], 'close_range_damage_mult = %g' % w["close_mult"],
              'model = ExtResource("4_model")']
    if w["sheath"]:
        lines.append('sheath_model = ExtResource("5_sheath")')
    lines.append('guard_pitch_deg = %g' % w["pitch"])
    if w["swing_light"]:
        lines.append('swing_light_sound = ExtResource("6_swl")')
    if w["swing_heavy"]:
        lines.append('swing_heavy_sound = ExtResource("7_swh")')
    lines += ['attacks = Array[ExtResource("2_attack")]([%s])' % attacks, 'light_start = 0', 'heavy_start = 3',
              'dash_attack = %d' % (6 if len(w["attacks"]) > 6 else -1),
              'riposte_attack = %d' % (8 if len(w["attacks"]) > 8 else -1),
              'finishers = Array[ExtResource("3_finisher")]([%s])' % fins, '']
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))
    print("wrote", path)


if __name__ == "__main__":
    for k, w in WEAPONS.items():
        write(k, w)
