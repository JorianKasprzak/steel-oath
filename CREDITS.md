# Credits

Steel Oath's code, combat data, and scenes are original and licensed under the [MIT license](LICENSE).

The art and audio below are third-party assets dedicated to the public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). CC0 allows use in free and commercial games, including this prototype. Attribution is not required by the license; it is listed here anyway.

No New World, Amazon, Where Winds Meet, Mistfall Hunter, Mixamo, or other commercial assets are included.

## Characters and weapons

| Asset | Author | Source | License |
| --- | --- | --- | --- |
| KayKit Character Pack: Adventurers 2.0 (Knight, Barbarian, 1H sword, square shield, round shield, bow with string, arrow) | Kay Lousberg | https://kaylousberg.itch.io/kaykit-adventurers | CC0 1.0 |

Files: `assets/models/characters/knight.glb`, `assets/models/characters/barbarian.glb`, `assets/models/weapons/sword.glb`, `assets/models/weapons/shield.glb`, `assets/models/weapons/shield_round.glb`, `assets/models/weapons/bow.glb`, `assets/models/weapons/arrow.glb`.

The weapon glTF files were packed into self-contained `.glb` files (same meshes and textures, no other edits).

## Animations

| Asset | Author | Source | License |
| --- | --- | --- | --- |
| KayKit Character Animations 1.1, Rig_Medium libraries General, Movement Basic, Movement Advanced, Combat Melee, Combat Ranged | Kay Lousberg | https://kaylousberg.itch.io/kaykit-character-animations | CC0 1.0 |

Files: `assets/models/anims/general.glb`, `move_basic.glb`, `move_advanced.glb`, `melee.glb`, `ranged.glb`.

These clips share the Adventurers skeleton (`Rig_Medium`). The duel plays idle, walk, run, strafe, backpedal, bow locomotion, the 1H light chain, shield bash / block, bow draw / aim / release, dodges, hit reactions, and death from this set.

## Arena

| Asset | Author | Source | License |
| --- | --- | --- | --- |
| KayKit Dungeon Remastered 1.0 (floor tiles, walls, corners, pillars, barrels, crates, chest, banners, torches, rubble, barrier) | Kay Lousberg | https://kaylousberg.itch.io/kaykit-dungeon-remastered and https://github.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0 | CC0 1.0 |

Files under `assets/models/dungeon/`. A subset of the pack is included. Each model keeps the pack's embedded gradient texture.

## Audio

| Asset | Author | Source | License |
| --- | --- | --- | --- |
| Impact Sounds (metal and plate impacts, punches, concrete footsteps) | Kenney | https://kenney.nl/assets/impact-sounds | CC0 1.0 |
| RPG Audio (chop, knife slice, creak, cloth) | Kenney | https://kenney.nl/assets/rpg-audio | CC0 1.0 |
| Interface Sounds (confirmation click) | Kenney | https://kenney.nl/assets/interface-sounds | CC0 1.0 |

Files under `assets/sfx/`. Swings use the RPG chop and knife slices. Hits, blocks, and the deflect use Impact Sounds metal and plate hits. Bow draw is a creak, the release and dodge are cloth. Footsteps are the concrete set. The UI sting is the interface confirmation.

## Engine

Godot Engine 4.7.2 is MIT licensed, installed separately, and is not included in this repository. https://godotengine.org/
