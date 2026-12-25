# Realm of Protectors
[Download the latest release](https://github.com/GavinZhang2012/Realm-of-Protectors/releases/latest)

A 3D PC MOBA made with **Godot 4.8**. Matches are 4 vs 4, with three lanes and a jungle. In single player, the other 7 Protectors are bots.

Roles: **Vanguard** (top), **Arcanist** (mid), **Stalker** (jungle), **Ranger** (bottom). There is no dedicated support, but Vanguards carry **Teleport** so they can join fights anywhere, and the mid Arcanist roams to gank.

## Play
- Double-click `run_game.bat`. It needs Godot 4.8: `winget install GodotEngine.GodotEngine`.
- Or open `project.godot` in Godot and press F5.

## Menus (v1.5)
- Title screen: the winged-shield logo, then four big buttons, **PLAY**, **Profile**, **Skin Shop** and **Quit**, with the Ranked and Daily Missions panel bottom-right.
- **PLAY** (v1.5.2) opens a mode screen: **Training** and **Normal** (with Easy / Normal / Hard bots) in the left column, **Ranked** (your rank and its bot level) in the right column.
- Normal and Ranked open the Protector picker: lanes in a left sidebar, that lane's Protectors (easiest first, then FLEX picks), the chosen Protector's body turning on a pedestal with their skill icons, then their story, skills, ratings, loadout (with a big **LOADOUT** button) and skin. The bottom bar has the auto-level / auto-buy / attack-range options, Graphics and START MATCH. It opens on Vanguard / Brakka.
- Training shows 3 numbered step cards (How to Play, Hero Guides, Test Mode) and a strip with your current Protector; Change opens the same picker with a USE THIS PROTECTOR button. **Settings** is a tab in Profile (and Esc in a match).
- In windowed mode the window sizes itself to 94% of the screen it is on (16:9, centred), so the bottom never falls off a scaled or small screen.
- Debug: `--menushot=png --gallery=N` shows page N of every Protector in their default look (front) and skin (back); `--gallery-only=iskra` is a close-up.

## Publishing (v1.5)
- Build the player version: install the Godot 4.8 export templates (Editor > Manage Export Templates, or put `windows_release_x86_64.exe` in `%APPDATA%/Godot/export_templates/4.8.stable`), then run
  `godot --headless --export-release "Windows Desktop" export/windows/RealmOfProtectors.exe`.
- The preset (`export_presets.cfg`) packs everything into one `.exe` with the winged-shield icon and version 1.6.0, and leaves out the `.bat` files, `music/`, `export/` and `publish/`.
- Zip `RealmOfProtectors.exe` with `publish/README.txt` (use `tar -a -c -f name.zip folder` so the paths work everywhere). Store page text and an upload checklist are in `publish/store_page.md`.
- The released game starts fullscreen (F11 or Settings > Display switches), has a small Quit button, and ignores `--admin`.

## Browser version
- Needs the web templates too (`web_nothreads_release.zip` in the same templates folder). Run
  `godot --headless --export-release "Web" export/web/index.html`, then zip the *contents* of `export/web` (index.html at the top of the zip).
- It is single-threaded, so it works on any host without special headers (itch.io, GitHub Pages).
- Differences from the desktop game: it starts inside the page (F11 or Settings > Display goes fullscreen), has no Quit button, starts on Medium graphics, and builds each Protector's sounds over the first few seconds instead of on a background thread.
- Composing the music in code takes minutes, so the browser version plays ready-made copies: `web_music/*.ogg`. After changing a theme (and bumping `Music.CACHE_VER`), run the desktop game once so it composes and caches the new themes, then run `web_music/make_web_music.sh`. Only the Web preset includes `web_music/`.
- A browser can't use the PC's fonts. The game falls back to Godot's built-in font, plus `fonts/NotoSansSymbols2-Regular.ttf` for the rank stars and check marks (SIL Open Font License, `fonts/OFL.txt`).
- Saves and settings are kept in the browser's storage for that site.

## Play Online: friends and custom rooms (v1.6)
- Main menu > **Play Online** connects to the online server (`server/`, see `server/README.md` to put it on Render for free).
- **UID:** every player has a 9-digit UID, shown at the top (Copy button). It stays the same as long as `user://online.cfg` is kept.
- **Friends:** type a friend's UID and press Add Friend; they Accept on their side. Friends see each other online, in a room or in a match, and can Join or Invite each other. Remove takes someone off your list.
- **Custom rooms:** Create Room gives a 5-letter code. Friends join with the code or an invite. 8 places (4 roles per team), Move here to change team or role, pick your Protector at the bottom. The host chooses the bot level, can remove players, and starts the match. Empty places are bots.
- **Online matches** use lockstep: every game runs the same match, and only orders (move, attack, cast, level up, buy, sell, signals) go over the network, 20 turns a second. A checksum every 5 s checks the games still agree. A player who leaves is replaced by a bot. Online matches never pause and have no surrender vote.
- **Safety:** no chat. Others only see your name (3-16 letters/numbers, set on the Online screen) and UID.
- Code: `scripts/net/net.gd` (connection, UID, friends, rooms), `scripts/net/net_match.gd` (turns), `scripts/screens/online_screen.gd` (screens). All game rules use `game.rng` (seeded) and `hero.is_human`; looks and sounds keep `randf()` and `is_player`. Player controls go through `game.order()`.
- Test: `--nettest=host|join` plays a scripted online match between two copies of the game (see `server/README.md`).

## Controls
These are the default keys. **Settings** (Profile > Settings, or Esc in a match) lets you switch to **WASD movement**, use **Q W E R** or **Z X C V** for abilities, choose **quick cast** (cast the moment you press the key), and rebind any key. Settings are saved between sessions.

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
There are now **21 Protectors**: 5 per role, plus Iskra (v1.5), a 6th Stalker who can also play Mid Lane. Every Protector has a **difficulty** of 1–5 stars (Easy to Master) and ratings for **damage, survival, control and mobility**. They are shown on the setup screen (sorted easiest first) and in the Hero Guides.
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

## Every Protector sounds different (v1.5)
Each of the 21 Protectors has their **own attack sound and a sound for each of their 4 abilities** (105 in all), built in code from a sound family that fits them: stone for Brakka, wind for Lyra, hex for Morwen, star chimes for Solis, a gunshot with a shell clink for Grit, tide for Corsa, a dragon roar for Azhar, wing flutters for Iskra, and so on. They are built in the background when the game starts.

**Lyra early-game buff (v1.5):** +3.5 attack damage, +45 health, +2 armor and a little attack speed; Piercing Arrow does more damage early (58 at rank 1, was 40), costs less mana and has a shorter cooldown; Tumble's empowered attack is stronger at low ranks.

## New Protector: Iskra, the Wallwing (v1.5)
A winged hunter who fights from the walls. **Jungle** (Stalker), or **Mid Lane** as a flex pick. 5 stars: the hardest Protector to master.
- **Two forms.** On the ground: short-range strikes with a little lifesteal. On a wall: long-range bolts (about 10 m) and a different version of every skill. **Once he climbs a wall he stays there**: walking and stuns don't bring him down. Only skill 3 (Wall Drop) or 4 (the ultimate) do, or being knocked out of the sky during Wall Flight. Landing makes his next attack Swoop (bonus damage and a slow).
- **1 Talon Dive / Sky Dive**: a spirit hawk smashes a small area near you; from the wall it reaches 11 m.
- **2 Wall Climb / Wall Flight**: leap onto a wall (rocks, jungle walls, the map edge). On the wall you can walk and turn along it, and Wall Flight zooms you to another wall up to 30 m away with only a 0.3 s cooldown (chain walls to gank fast), shooting the nearest enemy - a stun, root, knock-up or silence on the way knocks you out of the sky.
- **3 Shadow Talon / Wall Drop**: leap onto an enemy; from the wall, drop onto an enemy or any spot within 12 m with a heavy slowing hit (free to cast - your way down).
- **4 Thousand Talons**: 7 strikes from the air, untargetable, then a dive. From a wall you drop down to do it.
- Skin: **Snow Owl**. Hero Guide and builds for both roles.

## Signals, death recap, surrender, Ranked and daily missions (v1.5)
- **Signals**: press **G** to ping what is under the cursor (an enemy = "Attack X!", your tower = "Defend!", the ground = "Gather here!", near the Drake = "Gather at the Storm Drake!"), **T** for "Retreat!". Works on the minimap too. Markers show in the world and on the minimap, and up to 2 nearby allied bots answer ("On my way!") and come to help. Keys can be changed in Settings.
- **Death recap**: while you wait to respawn, see who killed you and every source of damage in your last 15 seconds, split into physical, magic and true.
- **Surrender**: Esc > Surrender vote after 5:00 (3 of 4 votes; your bots agree when the team is clearly behind; one vote per 90 s). A crushed enemy team may surrender after 8:00.
- **Ranked**: choose "Ranked" as the Match type on the setup screen. Climb Bronze, Silver, Gold, Platinum, Diamond, Master and Mythic (5 stars per tier): win +1 star (+2 as MVP), lose -1 star (none as SVP). Bots are Easy in Bronze / Silver, Normal in Gold / Platinum, Hard from Diamond. Your rank shows on the title screen, the Profile and the match report.
- **Daily missions**: 3 new missions every day on the title screen (win a match, get 8 kills, deal 15,000 damage...), each paying coins.

## Loadouts (v1.5)
No arcanas: before a match press **Edit Loadout** on the setup screen (your current loadout is shown next to it). For each Protector and role you choose:
- **2 battle spells** from Flash, Heal, Barrier (shield), Purify (removes all crowd control, even while stunned), Sprint, Scorch (true-damage burn on an enemy Protector), Frostbite (slow + 30% less damage dealt), Smite (Stalkers only, always slot 2) and Teleport (Vanguards only).
- **A 6-item build** of finished items (one pair of boots, one jungle item and only with Smite). Quick buy (5), auto-buy and the shop follow it. "Use Recommended" puts the default build back.
Loadouts are saved with your profile; bots use the recommended ones.

## Loading screen, Profile and match results (v1.5)
- **Loading screen**: both teams face off (portrait, name, title, role, flex tag, skin) with loading bars and a tip while the map is built. The line-up is picked on the menu (`Protectors.pick_lineup`).
- **Match report** after every match: both teams with level, K/D/A, CS, gold, damage dealt, damage taken and tower damage, each with its share of the team as a bar and %, a score with MVP / SVP, items, and your highlights (damage / gold / taken share, kill participation, best multi-kill, XP, coins, new honors). Buttons: Play Again, Match History, Main Menu.
- **Profile** (main menu): **Info** (editable name, account level and XP, matches, win rate, MVPs, average K/D/A, role win rates, recent form), **Match History** (last 50 matches, click one for its full report) and **Honors** (20 achievements that pay coins once, plus a Bronze / Silver / Gold / Legend mastery tier for every Protector). Saved in `records.cfg` in the user folder (the admin copy uses `records_admin.cfg`). Test Mode and Hero Guides are not recorded.

## Menu music and announcer (v1.5)
- Two original themes composed in code (`scripts/audio/music.gd`), generated once on a background thread and cached in the user folder. Volume: Settings > Music.
  - Start screen: **Heart of the Realm**, an emotional anthem (72 BPM half-time, Bm G D A, piano verse, build, big chorus with wide synths, pumping bass and half-time drums, 53 s loop that starts at the build, so the chorus hits in ~7 s).
  - Training: **Protectors Rise**, a brave march (D major, 108 BPM, galloping strings, brass melody, timpani and snare, 35.6 s loop starting on the drum roll into the big half).
  - Skin Shop: **Moonlit Market**, calm (D minor, 80 BPM, harp and soft melody, 48 s loop starting where the drums come in).
- To use your own song instead, put `menu.ogg`, `training.ogg` or `shop.ogg` (or .mp3 / .wav) in a `music` folder. That folder is in `.gitignore`, so it is never uploaded.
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

## Attack range ring, monsters and the map (v1.5)
- **Your attack range** is shown as a ring under your Protector: faint all the time, brighter when an enemy is in reach. It follows range changes (items, Iskra on a wall). Turn it off with "Show my attack range" on the setup screen.
- **New monster models**: wolves with a fur ridge and bushy tail, proper raptors (long tail, claws, feather crest), and boulder golems with big fists (crystals on the Azure Sentinel, lava and flames on the Ember Brute).
- **Map**: 6 more rock walls and 5 more brush patches per side, plus 3 walls and 3 brush patches in each empty strip between a side lane and the map edge; calmer grass that blends into the ground; lusher brush; a clear teal river (no more tile lines) with flow, soft light patterns and glints; rowboats, docks, floating barrels and driftwood, and lantern buoys.
