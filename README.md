# Realm of Protectors

A 3D PC MOBA made with **Godot 4.8**. Matches are 4 vs 4, with three lanes and a jungle. In single player, the other 7 Protectors are bots.

Roles: **Vanguard** (top), **Arcanist** (mid), **Stalker** (jungle), **Ranger** (bottom). There is no dedicated support, but Vanguards carry **Teleport** so they can join fights anywhere, and the mid Arcanist roams to gank.

## Play
- Double-click `run_game.bat`. It needs Godot 4.8: `winget install GodotEngine.GodotEngine`.
- Or open `project.godot` in Godot and press F5.

## Controls
Right-click: move, or attack the red-outlined enemy (hold to keep moving) · Left-click: attack the outlined enemy, or attack-move ·
1 2 3 4: hold to aim, release to cast (left-click casts now, right-click cancels) · click the gold **+** or Ctrl+1/2/3/4: level up ·
D: Flash · F: Heal / Smite / Teleport (aim Teleport at an ally or on the minimap) · 5: buy next item · S: stop · B: recall · P: shop (anywhere) ·
hold left-click on minimap: look there · Tab: scores · Y: camera lock · Space: centre camera · M: sound on/off · Esc: pause · F12: screenshot

## Map rules
- **River:** the water hurts Protectors (4% max health per second). Cross on the three bridges (mid, and one between mid and each outer lane) or by the dry boss islands.
- **Brush:** tall grass hides you from enemies unless they step into the same brush, come right next to you, or you attack or cast.
- **Towers:** walk near one to see its range ring (red = it is shooting you). Hitting an enemy Protector under their tower makes it shoot you, even with minions around.
- **Crowd control:** stun, root, slow, knock-up and silence. Tenacity (from items) shortens them except knock-ups, Unstoppable abilities ignore them, and a long hard CC gives 1 s of CC immunity afterwards.

## Tests
```
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 30 -- --autotest   # full bot-vs-bot match
Godot_v4.8-stable_win64_console.exe --path . -- --uitest                               # player-controls test
Godot_v4.8-stable_win64_console.exe --path . -- --play --shot=out.png --shot-time=2 --shot-at=-17,-17   # screenshot at a spot
```

The full design notes and progress log are in the Obsidian vault: `Projects/Realm of Protectors/`.
