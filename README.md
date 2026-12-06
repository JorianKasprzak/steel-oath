# Steel Oath

Offline 1v1 action-combat prototype. Milestone 1 is a best-of-3 duel against an AI rival in a small arena. You and the rival use the same character, the same two weapons, and the same abilities.

Godot **4.7.2** stable, GDScript, text scenes and resources. The engine is not vendored.

This is an original game. It does not include New World, Amazon, Where Winds Meet, or Mistfall Hunter assets or code. Characters, animations, the courtyard, and sound effects are third-party CC0 packs listed in [CREDITS.md](CREDITS.md).

## Run

Install [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) (standard build, not .NET).

```bash
godot --path .
```

Press **Enter** or **Enter the Circle**. Esc pauses. From the pause menu you can rebind keys, change the rival's difficulty (Easy / Normal / Hard), or rematch. The binding file is `user://input_bindings.cfg`.

The rival is an AI that uses the same fighter code. It can block, dodge, deflect, swap weapons, and keep distance with the bow. Difficulty changes reaction time and how often it deflects.

## Controls

All of these are InputMap actions, so they can be changed in the editor or in the pause menu.

| Action | Default |
| --- | --- |
| Move | W A S D |
| Camera | Mouse |
| Light attack / heavy | LMB tap / LMB hold |
| Block (sword) or aim (bow) | RMB hold |
| Dodge roll | Shift or Space |
| Sprint | Left Ctrl |
| Weapon abilities | 1 2 3 |
| Swap weapons | Q, or the mouse wheel |
| Weapon 1 / Weapon 2 | Unbound. Assign them in the pause menu if you want a direct select. |
| Pause | Esc or P |
| Tab | Unbound. Reserved for a future combo swap. |

Closing Step and Iron Pulse stay in the sim and in `data/abilities/`, but they are switched off. `data/settings.tres` has `character_abilities_enabled = false`, which hides their keys, HUD slots, pause-menu bindings, and AI use. Set that flag to true to bring C and V back without changing combat code.

In a browser, click the game to capture the mouse (that is what makes mouse-look work). Esc leaves pointer lock and pauses. P pauses without depending on that browser shortcut. The page also swallows Space, Tab, and the arrow keys so they do not scroll the host page.

A well-timed block, raised as the hit lands, is a deflect: the attacker staggers and loses posture. Holding block normally soaks the hit and spends stamina. A fully charged shield bash and Rain of Shafts are gold and cannot be blocked; dodge them. Dodge has a short invulnerable window. At 0 stamina a block breaks your guard.

## Tests

Headless, no display required:

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/test_runner.gd
```

Or `GODOT=/path/to/godot tools/run_tests.sh`.

The suite checks stamina cost and regen delay, dodge i-frames, deflect versus block versus guard break, bow draw multipliers, headshots, projectile drop, ballistic aim, cooldowns, the cancel table, crowd-control diminishing returns, breakaway, heavy hyper-armor, and that the AI actually attacks. Exit code 0 means every check passed.

## Play in a browser

The **Web** export preset writes `build/web/index.html`. Thread support is off and cross-origin isolation headers are not required, so the build can sit on GitHub Pages or itch.io.

```bash
godot --headless --path . --export-release "Web" build/web/index.html
python3 -m http.server --directory build/web 8080
```

Open that URL, click the game, then Enter. `.github/workflows/pages.yml` exports the same preset and deploys `build/web` to GitHub Pages when `main` is pushed. In the repository settings, set Pages to deploy from GitHub Actions.

## Windows export

`export_presets.cfg` has a **Windows Desktop** preset that writes `build/SteelOath.exe` (64-bit, pck embedded).

1. Install Godot 4.7.2 on Windows, or use the same version you use to edit the project.
2. Open this folder as a project.
3. **Editor → Manage Export Templates** and install the 4.7.2 templates. The editor can download them. The Linux machine used to develop this prototype does not ship the Windows export templates.
4. **Project → Export… → Windows Desktop → Export Project**.
5. Run `SteelOath.exe`. The first launch creates the binding file under the game's user data folder.

Export from the command line after templates are installed:

```bash
godot --headless --path . --export-release "Windows Desktop" build/SteelOath.exe
```

The project uses the GL Compatibility renderer so it runs on the Godot 4.7.2 compatibility path on Windows and under a software GL driver on Linux.

## Architecture

The duel is split the way a later server would want it:

- **Input** turns keys and the mouse into commands (`attack_down`, `attack_up`, `dodge`, `ability`, `swap`, plus a locomotion sample). The AI emits the same commands. Nothing in the simulation reads the keyboard.
- **Simulation** (`scripts/sim/`) steps at a fixed 60 Hz. `FighterSim` holds one fighter. `MatchSim` owns both fighters, projectiles, and the round. Hits, stamina, posture, cooldowns, and crowd control are resolved here. Presentation is not required for this to run; the tests construct a `MatchSim` and tick it directly.
- **Data** (`data/*.tres`) holds health, stamina, timings, weapons, abilities, the cancel table, the arena, and AI profiles. Change those files to tune combat. Do not re-run `tools/bake_data.gd` unless you mean to overwrite them; that script only stamps the original values.
- **Presentation** (`scripts/view/`) reads the sim and draws the characters, arena, telegraphs, HUD, damage numbers, and camera. Hitstop briefly holds the local sim clock so both fighters freeze together. Trails, sparks, and shake are presentation-only. A future server should not replicate that pause; clients can play it on top of an authoritative tick.

Projectiles use a closed-form gravity step, so drop does not depend on frame rate as long as the tick is `1/60`. Each fighter's spread RNG is seeded, so the same command history produces the same shots.

## Layout

```
data/            weapons, attacks, abilities, tuning, cancel table, arena, AI
scenes/          main.tscn, fighter.tscn
scripts/sim/     fighter, projectiles, match
scripts/combat/  hit tests, ballistics, crowd control
scripts/ai/      rival brain
scripts/game/    input, match flow, demo recorder
scripts/view/    arena, camera, HUD, avatars
tests/           headless suite
docs/            combat spec, roadmap, screenshots
```

## Docs

- [Combat spec](docs/combat_spec.md) — every tuned number and the cancel table.
- [Roadmap](docs/roadmap.md) — milestones 2 through 4.
- Screenshots and a short clip are in `docs/screenshots/`.

## Licenses

- Game code, scenes, and combat data: original, [MIT](LICENSE).
- Godot Engine 4.7.2: MIT, installed separately, not included in this repo.
- Characters, animations, dungeon props, and sound effects: CC0. See [CREDITS.md](CREDITS.md).

## Placeholder / known limits

- Fighters are rigged KayKit characters. Sword and shield, or the bow, follow the equipped weapon. Clips are driven by the sim action and phase.
- Telegraphs are red (deflectable) or gold (must dodge).
- If the machine has no audio device, Godot falls back to a silent driver and the duel still runs.
- Damage numbers can be turned off from the pause menu.
- One offline arena, one AI, best of 3. No networking.
- Hitstop freezes the local 60 Hz clock for a few hundredths of a second. That is fine for a couch duel and should become client-only juice before online play.
- The camera keeps a minimum distance, but a pillar directly behind you can still shove the view.
- Bow hip-fire has a small random spread inside the seeded RNG. Aim-down-sights tightens it.
- Cooldowns, health, stamina, posture, and crowd control reset each round. The weapon you had equipped stays equipped.
