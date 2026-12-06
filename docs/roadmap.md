# Roadmap

Milestone 1 is the offline duel in this repo: one small arena, two weapons, a shared ability kit, and an AI that plays by the same rules. Later milestones add players, then teams, then objectives. The sim already takes commands and steps at a fixed rate so those modes do not have to rewrite combat.

## M2 — Online 1v1

Server-authoritative. The server ticks `MatchSim`. Clients send the command stream from M1 (button edges, aim direction, move axes). They do not send positions or "I hit" events.

Prediction and rollback:

- The client runs the same sim ahead of the server from its own commands, and reconciles when a snapshot arrives.
- Snapshot the fighter fields that affect the next tick: position, yaw, health, stamina, posture, action, phase time, charge, cooldowns, crowd control, weapon index, projectile list.
- Inputs are small and already discrete. Buffer a few ticks of commands so a late packet becomes a late command, not a dropped attack.
- Roll back by restoring a snapshot and replaying the command log. The seeded per-fighter RNG has to be part of the snapshot or the bow's spread will diverge.
- Hitstop is local juice in M1 and it currently pauses the sim clock. Online, the server should not pause. Play hitstop, flashes, and damage numbers on the client only.

Lag compensation:

- Melee is short-range and committed, so rewinding the defender a few ticks when the server resolves a swing is enough.
- Arrows need it more. Store a short history of body and head poses and test the arrow segment against the pose at the shooter's timestamp, clamped to a max rewind (start around 150–200 ms).
- Deflect windows are 0.16 s, so the server must use the defender's block-press tick, not the time the packet was processed. Reject presses that are older than the rewind cap.
- Do not trust the client's hit result. The aim direction is a command; the server fires the projectile.

Also for M2: a reconnect snapshot, a visible ping, and a "waiting for rival" state. Still one arena, still 1v1. No new weapons required, though the netcode should not assume there are only two weapons.

## M3 — Arenas, 2v2 to 5v5

Team modes on the same combat sim. A match is N fighters, not a hard-coded pair. `MatchSim` already keeps a list of fighters and projectiles; the 1v1 hit loop is the part to generalize (teams, friendly fire off, projectiles ignoring allies).

Maps stay modest. The M1 arena is small because an open field hands the round to the bow. Team maps can be larger only where there is cover, a choke, or an objective that forces melee. Several small arenas with different pillar layouts are more useful than one big courtyard.

Healer weapon, third weapon on the same equip rules (still two equipped):

- A support kit: a short-range heal over time, a cleanse, and a weapon-ability that is not a damage button. Character abilities stay shared.
- Healing numbers live in a resource, same as damage.
- Arena healing debuff: in instanced arena modes, incoming healing is reduced (a starting proposal is 40%, tuned in data, not in code) so a healer does not erase trades. The debuff is a match rule, not a property of the weapon, so the same healer outside arenas (M4) is not stuck with it.
- Out-of-combat or respawn rules are a mode flag. Duel rounds reset state; a team arena might instead use a respawn timer and a shared life pool. Decide that in the mode resource, and keep the fighter sim unaware of it.

Role identity comes from the two equipped weapons: sword and shield is the tank line, the bow is ranged damage, the healer weapon is support. A player can still pair them (shield + healer, bow + healer).

Netcode from M2 has to carry more fighters. Interest can stay "everyone" at 5v5. The snapshot should be delta-compressed once the full state of ten fighters plus projectiles is the steady case. Rollback cost grows with fighter count; a server-only sim with client interpolation (no client rollback) is a reasonable 5v5 fallback if 1v1 rollback is already solid.

## M4 — Battlegrounds and objectives

Larger matches with a win condition that is not "eliminate the other team."

- Modes as data: capture points, a moving cart or relic, and a score timer. The combat sim does not know the mode. A mode script reads positions and writes score, and it can apply the arena healing rule or not.
- Battlegrounds can drop the M3 healing debuff so supports matter over a long fight, or use a weaker one. That choice is per mode.
- Spawns, vehicles, and siege weapons are new entities that still should not cheat the fighter rules. A player on foot is a `FighterSim`. A cart is a separate object with health that abilities can damage through the same hit query.
- Team size can grow past 5v5 here. That is the point where "simulate everyone" needs a server budget: tick rate, projectile caps, and a rule for how many arrows exist.
- Anti-snowball levers belong in the mode (respawn distance, a point that cannot be spawn-camped), not in hidden damage bonuses.

M1's command boundary is what makes this sequence possible. M2 teaches the server to own the tick. M3 teaches the match to hold more than two fighters and a third weapon. M4 teaches the match to score something other than a kill.
