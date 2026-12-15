# Realm of Protectors

A 3D PC MOBA made with **Godot 4.8**. Matches are 4 vs 4, with three lanes and a jungle. In single player, the other 7 Protectors are bots.

Roles: **Vanguard** (top), **Arcanist** (mid), **Stalker** (jungle), **Ranger** (bottom). There is no dedicated support, but Vanguards carry **Teleport** so they can join fights anywhere, and the mid Arcanist roams to gank.

## Play
- Double-click `run_game.bat`. It needs Godot 4.8: `winget install GodotEngine.GodotEngine`.
- Or open `project.godot` in Godot and press F5.

## Controls
These are the default keys. **Settings** (main menu, or Esc in a match) lets you switch to **WASD movement**, use **Q W E R** or **Z X C V** for abilities, choose **quick cast** (cast the moment you press the key), and rebind any key. Settings are saved between sessions.

Right-click: move, or attack the red-outlined enemy (hold to keep moving) · Left-click: attack the outlined enemy, or attack-move ·
1 2 3 4: hold to aim, release to cast (left-click casts now, right-click cancels) · with a skill point, press 1-4 out of combat (Ctrl+1-4 in a fight) or click the gold **+** to level up ·
D: Flash · F: Heal / Smite / Teleport (aim Teleport at an ally or on the minimap) · 5: buy next item · S: stop · B: recall · P: shop (anywhere) ·
target abilities on an enemy out of range: you walk into range and cast Â· hold left-click on minimap: look there · Tab: scores · Y: camera lock · Space: centre camera · M: sound on/off · Esc: pause · F12: screenshot

## Test Mode
On the setup screen, pick a Protector and press **TEST MODE**. You stand in mid lane facing 4 enemy dummy Protectors (one per role) and a minion pack. None of them can move. A panel lets you change your level, turn off cooldowns, let the dummies hit back, swap them, and read a damage meter (DPS, combo, last hit, total).

## Passives
Every Protector has a passive (hover the small icon on your portrait), for example Brakka **Bedrock**, Kaida **Third Strike**, Morwen **Witch's Mark**, Solis **Astral Charge**, Vex **Predator**, Thorne **Oakheart**, Lyra **Tailwind** and Grit **Headshot**. The v1.4 Protectors are described below.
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

## Stalker mobility (v1.0)
- **Jungle Stride:** Stalkers move faster (+0.9 speed) in the jungle and river.
- **Vex - Shadow Leap:** blink 8.5 m, even over walls; cleanse, speed boost, and your next attack hits harder.
- **Thorne - Wild Leap:** leap up to 11 m, even over walls, stunning enemies where you land.

## Hero Guides (v1.1)
Main menu > **Hero Guides** (or **HERO GUIDE** on the setup screen, or **Watch the Hero Guide** in Test Mode) plays a tutorial for any Protector. It's like a video, but played live: the Protector performs everything on the Test Mode dummies while a panel explains it.
- Chapters: intro and how to win, the passive (shown working), every skill with a tip, when they are strong (early/mid/late damage and health chart), two combos (the keys light up as they're used), and a summary.
- Controls: Prev / Pause / Next / Replay, the chapter buttons 1-10, **Try it yourself** (take over on the same dummies), **Next Protector**, and Exit.
- Key names follow your Settings (1234, QWER or ZXCV).
- The guide scripts live in `scripts/data/guides.gd`. Test one directly with `-- --guide=vex`.

## Effects, animations and skins (v1.2)
- **Animations:** Protectors have moving arms and legs. They walk, sway when idle, swing, bash, slam, draw a bow, fire with recoil, raise their hands to cast, lean into dashes, wobble when stunned and topple over when they die. Melee and magic weapons leave a glowing trail during swings.
- **Effects:** magic circles under every cast, star flares on hits, flowing energy columns, real light flashes, burnt ground, rays of light, and a signature effect for each ultimate. When you cast your own ultimate, a banner sweeps across the screen, the screen flashes and the game freezes for a split second on the hit.
- **Skins:** one for each Protector (Magma Core, Celestial Blade, Frost Witch, Eclipse, Neon Phantom, Autumn Ancient, Starlight, Golden Outlaw). Each skin recolours the model and every effect, adds themed parts (wings, crowns, orbiting rings, antlers...) and a floating aura.
  - **Coins:** you earn them only by **winning** a match: +80 on Easy, +120 on Normal, +160 on Hard. Skins cost 500-600 coins.
  - Buy and equip skins in main menu > **Skin Shop** (with a turning 3D preview). Choose Default or your skin on the setup screen. In Test Mode, the **Skin** button switches between them.
  - About 1 in 4 bots wear their Protector's skin.
- **Late game:** towers hit Protectors much harder after 6:00 (up to +8% of the target's max health per shot), and the Vanguard's late-game health and damage reduction were trimmed.

### Admin copy
`run_game_admin.bat` starts the same game in admin mode: **infinite coins**, **every skin unlocked**, and an **EFFECTS LAB** button on the main menu and setup screen. The lab is Test Mode at level 15 with no cooldowns, so you can fire every ability and ultimate straight away. The admin copy keeps its own save file (`profile_admin.cfg`), so your real coins and skins are never touched.

## Advanced Protectors, difficulty and ratings (v1.4)
There are now **20 Protectors, 5 per role**. Every Protector has a **difficulty** of 1–5 stars (Easy to Master) and ratings for **damage, survival, control and mobility**. They are shown on the setup screen (sorted easiest first) and in the Hero Guides.
- The original 8 are the easier ones (1–3 stars). The 12 new ones (3–5 stars) have harder, Honor of Kings-inspired mechanics with original names and looks:
  - **Vanguard:** Rhogar (throw enemies into walls), Corsa (a wave that carries enemies), Ysolde (two stances that change her skills).
  - **Arcanist:** Veyl (rune traps and a board enemies cannot leave), Lirael (triple dash, a boomerang fan, healing), Kestrel (a long-range sniper whose ultimate fires 3 times).
  - **Stalker:** Kaelen (double vault over walls, a spinning ultimate), Ryn (cooldown cuts on hit, an untargetable flurry), Selka (mark enemies and chain her ultimate, which resets on marked targets).
  - **Ranger:** Azhar (Fury fire breath, turns into a dragon), Tamsin (loaded shots, a knockback cannon), Faen (switches between bow and twin blades).
- **Recast** skills glow on the ability bar with the time left and the casts left. Press the key again before it runs out.
- Each new Protector has a skin (600 coins), a Hero Guide and its own recommended build.

## Fortified towers, Training menu and new trees (v1.5)
- **Fortified towers**: towers and the Core take only 30% damage from Protectors unless the attacker's own minions are near them. Push with a minion wave to take towers. Hitting a Fortified tower flashes a blue shield, and the label "Fortified - bring minions" shows above it.
- **Training**: the start screen is now Play, Training, Skin Shop, Settings and Quit. Training holds How to Play, Hero Guides and the Effects Lab (admin copy) or Test Mode.
- **Graphics**: rebuilt trees (layered drooping pines, clumpy oaks on branches, a new tall cypress), shading toward the ground, colour patches across the forest, light through leaves, softer greens, and ambient occlusion on High quality.

## Menu music and announcer (v1.5)
- The start screen plays an original theme composed in code (`scripts/audio/music.gd`: D minor, 80 BPM, a 48 s loop with pad, bass, harp, melody and drums). It is generated once on a background thread and cached in the user folder. Volume: Settings > Music.
- To use your own song instead, put `menu.ogg`, `menu.mp3` or `menu.wav` in a `music` folder. That folder is in `.gitignore`, so it is never uploaded.
- **Kill announcer**: First Blood, Double / Triple / Quadra Kill (kills within 10 s), Ace (whole enemy team down), Killing Spree / Rampage / Legendary (3 / 5 / 7 in a row) and Shutdown show a big banner with a fanfare (a darker one when the enemy scores). Optional voice lines: add `sounds/announcer/<first_blood|double|triple|quadra|ace|spree|shutdown>.ogg`.

## Signature effects and flex roles (v1.5)
- Every Clash Lane Protector has its own effect style and colour: Kaida fire, Brakka amber stone, Rhogar molten rock, Corsa water, Ysolde pink petals or steel-blue blades depending on her stance.
- **Rhogar** is now a real giant: bigger, tougher and slower, with heavy wind-up skills, and he cannot be knocked back.
- **Corsa** rides her Tidal Voyage 34 m, far enough to gank another lane and Teleport back.
- **Flex picks:** Corsa, Kaida and Faen can also jungle, Thorne can also play Clash Lane, Kestrel can also play Gold Lane (marked FLEX on the setup screen).
- **Gold Lane heroes** now deal most of their damage with basic attacks. Azhar loads Fire, Ash and Lance Rounds into his attacks and dives in as a dragon.
- **Reworked kits:** Kaelen (light, four movement skills), Ryn (refunds on any hit, double dash), Selka (ranged Moon Disc, resetting dash ultimate), Kestrel (backward hop), Lirael (short-cooldown dashes, a flower on the ground), Veyl (stun line).

## Equipment (v1.3, Honor of Kings style)
- **Recipes in 3 tiers** (Basic, Intermediate, Advanced). Buy the parts whenever you can afford them: they merge into the finished item and their cost is subtracted.
- **Unique Passives** on every Advanced item, for example Charged Edge, Venom Storm, Rend, Armor Breaker, Witchfire, Chill, Guardian, Frostbite and **Rebirth** (Phoenix Plume revives you once every 150 s).
- **Jungle items** (Stalkers with Smite only) evolve after 12 monster stacks.
- **Quick buy:** the card beside your abilities, or key **5**, buys the next piece of your Protector's 6-item build.
- **The Armory** (P) has tabs (Recommended, Attack, Magic, Defense, Movement, Jungle), items sorted by tier, and a detail pane with the recipe (parts you own glow green), "Builds into", and Buy / Sell. Double-click or right-click an item to buy it.
- Rules: 6 slots, one pair of boots, one jungle item, and selling refunds 60%.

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
Godot_v4.8-stable_win64_console.exe --path . -- --play --shot=out.png --shot-zoom=0.45                  # close-up screenshot
Godot_v4.8-stable_win64_console.exe --path . -- --menushot=out.png --settings                          # Settings screen screenshot
```
A bot match ends by printing each Protector's K/D/A, CS, damage to Protectors, damage to towers and damage taken. Balance from the average of many matches, not from one.

The full design notes and progress log are in the Obsidian vault: `Projects/Realm of Protectors/`.
