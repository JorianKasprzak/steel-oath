# Combat spec (Milestone 1)

All of these numbers live in `data/`. The simulation reads the resources; it does not hard-code timings. Times are seconds. The sim steps at 60 Hz (`1/60` s). Script defaults on the resource types are `-1` or `0` so that Godot writes every tuned value into the `.tres` files.

`tools/bake_data.gd` is the script that first wrote those files. Editing a `.tres` is the way to tune. Re-running the baker overwrites the files with the original set.

## Global pools

Source: `data/tuning.tres`.

| Field | Value | Meaning |
| --- | --- | --- |
| max_health | 1000 | Round health |
| max_stamina | 100 | |
| max_posture | 100 | Empties into a knockdown |
| stamina_regen | 28 / s | After the delay, while not blocking or sprinting |
| stamina_regen_delay | 0.75 s | Restarts on any stamina spend |
| posture_regen | 18 / s | After the delay |
| posture_regen_delay | 1.6 s | |
| posture_break_reset | 30 | Posture after a break, so it does not chain instantly |
| posture_break_knockdown | 1.1 s | Hard CC. Uses diminishing returns |
| dodge_cost | 45 | |
| dodge_duration | 0.52 s | |
| dodge_iframes | 0.28 s | From the start of the roll. Later frames can be hit |
| dodge_distance | 4.6 m | |
| deflect_window | 0.16 s | Block age at the moment of impact |
| deflect_stamina_cost | 8 | Paid by the defender |
| deflect_posture_damage | 40 | Applied to the attacker |
| deflect_stagger | 0.70 s | Attacker hitstun, unless they have hyper-armor |
| guard_break_stagger | 1.05 s | Block while stamina is below the hit's drain |
| block_move_mult | 0.45 | |
| chip_light | 0 | Lights do not chip through a block |
| chip_heavy | 0.15 | Fraction of heavy damage that leaks through a block |
| swap_cooldown | 1.0 s | |
| swap_lock | 0.22 s | Cannot act during the swap itself |
| breakaway_cost | 45 | Dodge input during stun, root, or knockdown |
| breakaway_lockout | 6 s | |
| breakaway_immunity | 1 s | Hard CC immunity after a breakaway |
| cc_dr_multipliers | 1, 0.5, 0.25 | First, second, third hard CC |
| cc_immunity_duration | 4 s | After the third hard CC. Then the chain resets |
| cc_dr_reset | 10 s | A quiet gap clears a partial chain |
| walk_speed | 5.4 m/s | |
| sprint_speed | 7.6 m/s | Left Ctrl. Not available while attacking |
| sprint_stamina_per_sec | 10 | |
| tap_window | 0.15 s | Release before this to throw a light. Holding longer starts the heavy charge |
| heavy_hyper_armor_at | 0.15 s | Into the charge. Lasts through the heavy's active frames |
| ads_move_mult | 0.50 | Bow aim |
| bow_stamina | 6 | Per shot |
| head_height / head_radius | 1.58 / 0.22 | Head sphere |
| body_bottom / body_height / body_radius | 0.35 / 1.15 / 0.38 | Body capsule |
| muzzle_height | 1.45 | |
| gravity | 9.8 | m/s² on arrows |
| round_time | 90 s | Higher health wins. Exact tie replays the round with no point |
| rounds_to_win | 2 | Best of 3 |
| countdown | 3 s | Movement only |
| round_end_pause | 2.4 s | |
| hitstop_hit / heavy / deflect / headshot | 0.045 / 0.075 / 0.065 / 0.08 | Presentation pause of the local clock |

Between rounds, health, stamina, posture, cooldowns, and crowd control reset. The equipped weapon is kept.

## Hit rules

Order when something connects:

1. Already dead: ignore.
2. Invulnerable frames: the attack whiffs. Arrows pass through.
3. Iron Pulse active: the hit is negated, the attacker is stunned (`counter_stun`), and the defender gains the damage buff.
4. Blocking, and the attack is not unblockable:
   - Block age `<= deflect_window`: deflect. No health damage.
   - Otherwise, if stamina covers `block_drain` (times Bulwark's multiplier): block. Chip uses `chip_light` or `chip_heavy`.
   - Otherwise: guard break.
5. Anything else, including a gold attack into a block: full damage. Hyper-armor ignores hitstun but not damage and not hard CC. A posture break still knocks down through hyper-armor.

Melee hits once per swing, in an arc in front of the attacker (`range`, `arc_deg`) plus the target's body radius. Movement during the active frames is tested at the previous and current position so a dash does not tunnel.

Direct hits also shave a little posture (`0.35 × posture_damage`). A blocked hit applies the full posture damage.

## Crowd control

Hard CC is stun, root, and knockdown. They share one diminishing-returns chain. Slow does not.

| Application | Duration |
| --- | --- |
| 1st hard CC | 100% |
| 2nd | 50% |
| 3rd | 25%, then a 4 s immunity window |
| During immunity | 0 |

After the immunity ends, the chain resets. Ten seconds without a hard CC also resets a partial chain.

Root zeroes movement and blocks dodge and any ability with a dash. Attacks still come out. Stun and knockdown lock actions except breakaway.

Sources in this milestone:

| Effect | Source |
| --- | --- |
| Root 0.35 s | Aegis Rush hit |
| Slow 40% for 2.4 s | Hamstring |
| Stun 0.85 s | Iron Pulse catch |
| Knockdown 1.1 s | Posture break |
| Hitstun | Ordinary hits. Not on the DR chain |
| Guard-break stagger | Empty stamina while blocking. Not on the DR chain |

## Cancel table

Source: `data/cancel_table.tres`. A cancel is legal only when the row matches and `min ≤ time in that phase ≤ max`. No row means the action is committed.

Startup and active frames of lights, heavies, and abilities have no rows. That is the commitment.

| From | Phase | Into | Earliest (s) | Latest (s) |
| --- | --- | --- | --- | --- |
| light | recovery | dodge | 0.04 | 99 |
| light | recovery | ability | 0.06 | 99 |
| light | recovery | char_ability | 0.06 | 99 |
| light | recovery | swap | 0.00 | 99 |
| light | recovery | light | 0.08 | 0.30 |
| heavy | recovery | dodge | 0.22 | 99 |
| heavy | recovery | swap | 0.10 | 99 |
| ability | recovery | dodge | 0.05 | 99 |
| ability | recovery | ability | 0.08 | 99 |
| ability | recovery | char_ability | 0.05 | 99 |
| ability | recovery | swap | 0.04 | 99 |
| shot | recovery | dodge | 0.05 | 99 |
| shot | recovery | ability | 0.08 | 99 |
| shot | recovery | char_ability | 0.08 | 99 |
| shot | recovery | swap | 0.00 | 99 |
| draw | charge | dodge, swap, ability, char_ability | 0.00 | 99 |
| tap | windup | dodge, swap, ability, char_ability | 0.00 | 99 |

Extra rules that are not rows:

- Idle and move can begin anything.
- Block has no commitment. Attack, dodge, ability, or swap releases it. Releasing RMB also drops it. If RMB is still held when you return to idle, the guard comes back up.
- The heavy charge, once the 0.15 s tap window has passed, cannot be cancelled. Releasing the button fires the bash.
- Dodge, hitstun, crowd control, and the swap lock cannot be cancelled.
- The third light does not chain. `max_combo` on the weapon is 3, so the recovery of Hew does not accept another light.
- A rooted fighter cannot dodge or use an ability that has `dash_distance > 0`.

## Sword & Shield

`data/weapons/sword_shield.tres`. Role: Tank. Can block. Combo length 3.

Lights (`data/attacks/ss_light_*.tres`):

| | Cut | Cross | Hew |
| --- | --- | --- | --- |
| startup | 0.16 | 0.14 | 0.20 |
| active | 0.10 | 0.10 | 0.12 |
| recovery | 0.34 | 0.32 | 0.46 |
| damage | 72 | 78 | 112 |
| range | 2.15 | 2.25 | 2.45 |
| arc | 90° | 85° | 100° |
| stamina | 8 | 8 | 12 |
| block drain | 14 | 14 | 20 |
| posture | 10 | 12 | 16 |
| hitstun | 0.28 | 0.30 | 0.40 |
| lunge | 0.55 m | 0.70 m | 0.90 m |

Shield Bash (`ss_heavy.tres`). Hold LMB past the tap window. Charge completes at 0.70 s and fires on its own if you keep holding.

| | Partial → full |
| --- | --- |
| damage | 130 → 210, linear in charge time |
| startup / active / recovery after release | 0.10 / 0.14 / 0.48 |
| range / arc | 2.05 m / 70° |
| stamina | 18, paid when the charge starts |
| block drain / posture / hitstun | 34 / 28 / 0.55 |
| lunge | 0.45 m |
| hyper-armor | from 0.15 s of charge through the end of active |
| gold (unblockable) | only at a full charge |

Telegraph is red until the bash is fully charged, then gold.

### Sword abilities

| | Aegis Rush (1) | Bulwark (2) | Hamstring (3) |
| --- | --- | --- | --- |
| cooldown | 16 s | 22 s | 18 s |
| stamina | 15 | 8 | 12 |
| startup / active / recovery | 0.10 / 0.26 / 0.30 | 0.08 / 0.05 / 0.16 | 0.18 / 0.12 / 0.38 |
| kind | strike, dash 6.5 m | buff 3.5 s | strike |
| damage | 96 | — | 90 |
| range / arc | 2.3 m / 80° | — | 2.35 m / 70° |
| block drain / posture | 22 / 18 | — | 16 / 12 |
| hitstun | 0.35 | — | 0.30 |
| extra | root 0.35 s | block drain ×0.55, posture regen +20/s | slow 40% for 2.4 s |
| telegraph | red | none | red |

## Field Bow

`data/weapons/field_bow.tres`. Role: Ranged DPS. No block. RMB aims down sights (move ×0.50, spread tightens). No ammo. Free aim, no lock-on. One shot, then `shot_recovery` 0.32 s.

Base damage 86, before the draw multiplier and before a headshot.

| Draw | Hold time | Multiplier | Damage | Speed |
| --- | --- | --- | --- | --- |
| Hip | `< 0.32 s` | 0.60 | 51.6 | 40 m/s |
| Short | `0.32–0.78 s` | 1.00 | 86 | 52 m/s |
| Full | `≥ 0.78 s` | 1.50 | 129 | 64 m/s |

Headshot multiplier 1.3, applied on impact when the segment touches the head sphere. A body hit is 1×. Hip spread is 2.2°. Aiming is 0.15°. Arrows live 2.6 s, drain 16 stamina and 8 posture if blocked, and hitstun for 0.22 s. Gravity is 9.8. They are red: a deflect catches them and deletes the arrow.

Position at time `t` from the muzzle is `origin + velocity·t + (0, -½·g·t², 0)`.

### Bow abilities

| | Rain of Shafts (1) | Venom Barb (2) | Kite Shot (3) |
| --- | --- | --- | --- |
| cooldown | 24 s | 18 s | 14 s |
| stamina | 14 | 10 | 12 |
| startup / active / recovery | 0.20 / 0.12 / 0.40 | 0.16 / 0.08 / 0.30 | 0.06 / 0.24 / 0.22 |
| kind | volley, 5 arrows | shot | hop back 3.4 m, then shot |
| damage | 36 each | 55 + 16/s poison for 5 s | bow base × 1.0 (86) |
| speed | 34, lobbed | 50 | 52 |
| extra | gold, unblockable, ~2.8 m pattern | red, deflectable | 0.16 s invulnerability on the hop |
| telegraph | gold | red | red |

The five shafts aim at the ground point under the crosshair, offset by a fixed pattern (not a random scatter) so the volley is deterministic.

## Character abilities

Same on both weapons. `data/abilities/closing_step.tres`, `iron_pulse.tres`. They are implemented, and `data/settings.tres` currently sets `character_abilities_enabled` to false, so the duel does not offer C or V until that flag is turned back on.

| | Closing Step (C) | Iron Pulse (V) |
| --- | --- | --- |
| cooldown | 16 s | 26 s |
| stamina | 12 | 10 |
| startup / active / recovery | 0.04 / 0.22 / 0.12 | 0.06 / 0.38 / 0.40 |
| kind | dash 5.8 m | counter |
| invulnerability | 0.12 s | the 0.38 s active window catches hits |
| success | — | attacker stunned 0.85 s, you gain +15% damage for 3.5 s |
| telegraph | none | gold |

Direction for Closing Step and Aegis Rush is the movement input, or forward if you are standing still. Kite Shot always hops backward.

## Arena

`data/arena.tres`. The Circle. Playable half-extent 10 m (about 20 m across). Spawns at `x = ±6`, facing each other. Four pillars, radius 0.55, at `(±4.2, ±3.6)`. Pillars stop movement and arrows. The small size is deliberate: a large empty arena hands the fight to the bow.

## AI profiles

`data/ai/`. The rival does not have bonus health, damage, or cooldowns.

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| reaction_time | 0.48 | 0.28 | 0.16 |
| deflect_chance | 0.06 | 0.22 | 0.48 |
| dodge_chance | 0.40 | 0.62 | 0.80 |
| block_chance | 0.55 | 0.78 | 0.88 |
| aim_head_chance | 0.05 | 0.18 | 0.40 |
| preferred_bow_range | 12 | 11 | 10.5 |
| think_interval | 0.42 | 0.28 | 0.18 |

It swaps to the bow outside about 9 m, kites near its preferred range, and walks in with the sword. A telegraph in startup schedules a block, a deflect (timed so the guard is young when the hit lands), or a dodge, after the reaction delay. Gold attacks are dodged, not blocked.

## What a command is

Each tick the player and the AI enqueue the same dictionary commands:

- `locomotion`: move axes, look yaw, aim direction, sprint, block held
- `attack_down` / `attack_up`
- `block_down` / `block_up`
- `dodge`
- `ability` with slot 0–2 (weapon) or 3–4 (character)
- `swap` with a weapon index, or `swap_other`

The sim decides whether the command is legal. A client in a later milestone can send this stream and let the server tick `MatchSim`.
