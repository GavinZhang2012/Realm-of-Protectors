# Realm of Protectors

A 3D PC MOBA made with **Godot 4.8**. Matches are 4 vs 4, with three lanes and a jungle. In single player, the other 7 Protectors are bots.

Roles: **Vanguard** (top), **Arcanist** (mid), **Stalker** (jungle), **Ranger** (bottom). There is no dedicated support, but Vanguards carry **Teleport** so they can join fights anywhere, and the mid Arcanist roams to gank.

## Play
- Double-click `run_game.bat`. It needs Godot 4.8: `winget install GodotEngine.GodotEngine`.
- Or open `project.godot` in Godot and press F5.

## Controls
Right-click: move, or attack the red-outlined enemy (hold to keep moving) · Left-click: attack the outlined enemy, or attack-move ·
1 2 3 4: hold to aim, release to cast (left-click casts now, right-click cancels) · with a skill point, press 1-4 out of combat (Ctrl+1-4 in a fight) or click the gold **+** to level up ·
D: Flash · F: Heal / Smite / Teleport (aim Teleport at an ally or on the minimap) · 5: buy next item · S: stop · B: recall · P: shop (anywhere) ·
hold left-click on minimap: look there · Tab: scores · Y: camera lock · Space: centre camera · M: sound on/off · Esc: pause · F12: screenshot

## Test Mode
On the setup screen, pick a Protector and press **TEST MODE**. You stand in mid lane facing 4 enemy dummy Protectors (one per role) and a minion pack. None of them can move. A panel lets you change your level, turn off cooldowns, let the dummies hit back, swap them, and read a damage meter (DPS, combo, last hit, total).

## Passives
Every Protector has a passive (hover the small icon on your portrait): Brakka **Bedrock**, Kaida **Third Strike**, Morwen **Witch's Mark**, Solis **Astral Charge**, Vex **Predator**, Thorne **Oakheart**, Lyra **Tailwind**, Grit **Headshot**.
Your abilities are ready again by the time you respawn, and Heal has a 40 s cooldown.

## Role power curves (v0.9)
Each role peaks at a different time. The line under the match timer shows how strong your role is right now.
| | Early (0-3 min) | Mid (3-7 min) | Late (7+ min) |
|---|---|---|---|
| **Vanguard** | strong: wins 1v1 vs the Stalker | very tanky (~2x a carry's health) | huge health wall, low damage |
| **Arcanist** | most damage, best ganker (+20% on enemies an ally just hit) | tower guard (+15% damage, -15% damage taken near own towers) | fastest wave clear, team fights |
| **Stalker** | weak | strongest: ganks and takes towers | weak in fights, +30% vs lone targets, fast split-pusher |
| **Ranger** | weak | ramps up fast | massive damage and tower damage, fragile |

Vanguards can now **taunt** (Brakka's Quake and Kaida's Battle Cry): taunted enemies must walk to and attack the Vanguard and cannot cast. Battle Cry also buffs nearby allies. Flash cooldown 60 s, Teleport 75 s. In Test Mode, the Phase button pins early / mid / late values.

## Map rules
- **Lanes:** every lane has 3 towers (outer, inner, base). Breaking **any** lane's base tower opens the enemy Core, and your minions in that lane become Empowered (+50% health and damage).
- **Sustain:** after 5 s without taking damage you regenerate 1.2% health and 1.5% mana per second. Stalkers heal 11% (16% from big monsters) and get 10% mana back for each monster they kill; other roles heal 4%.
- **River:** the water hurts Protectors (4% max health per second). Cross on the three bridges (mid, and one between mid and each outer lane) or by the dry boss islands.
- **Brush:** tall grass hides you from enemies unless they step into the same brush, come right next to you, or you attack or cast.
- **Towers:** walk near one to see its range ring (red = it is shooting you). Hitting an enemy Protector under their tower makes it shoot you, even with minions around.
- **Crowd control:** stun, root, slow, knock-up and silence. Tenacity (from items) shortens them except knock-ups, Unstoppable abilities ignore them, and a long hard CC gives 1 s of CC immunity afterwards.

## Tests
```
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 30 -- --autotest   # full bot-vs-bot match
Godot_v4.8-stable_win64_console.exe --path . -- --uitest                               # player-controls test
Godot_v4.8-stable_win64_console.exe --headless --path . -- --passivetest               # checks every passive + Test Mode
Godot_v4.8-stable_win64_console.exe --path . -- --practice --role=ranger               # jump straight into Test Mode
Godot_v4.8-stable_win64_console.exe --path . -- --play --shot=out.png --shot-time=2 --shot-at=-17,-17   # screenshot at a spot
```

The full design notes and progress log are in the Obsidian vault: `Projects/Realm of Protectors/`.
