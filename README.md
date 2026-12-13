# Realm of Protectors

A 3D PC MOBA made with **Godot 4.8**. Matches are 4 vs 4, with three lanes and a jungle. In single player, the other 7 Protectors are bots.

Roles: **Vanguard** (top), **Arcanist** (mid), **Stalker** (jungle), **Ranger** (bottom). There is no support or roamer.

## Play
- Double-click `run_game.bat`. It needs Godot 4.8: `winget install GodotEngine.GodotEngine`.
- Or open `project.godot` in Godot and press F5.

## Controls
Left-click: basic attack (auto-locks) · Right-click: move/attack · Q W E R: abilities at the cursor · Ctrl+Q/W/E/R: level up · D: Flash · F: Heal/Smite ·
S: stop · B: recall · P: shop (anywhere) · hold left-click on minimap: look there · Tab: scores · Y: camera lock · Space: centre camera · Esc: pause · F12: screenshot

## Tests
```
Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 30 -- --autotest   # full bot-vs-bot match
Godot_v4.8-stable_win64_console.exe --path . -- --uitest                               # player-controls test
```

The full design notes and progress log are in the Obsidian vault: `Projects/Realm of Protectors/`.
