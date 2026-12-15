class_name Guides
extends RefCounted
## v1.1 Hero Guides: the script for each Protector's tutorial "video" (played by guide.gd).
##
##   how     - one line: how this Protector wins fights
##   passive - extra explanation shown under the passive's own description
##   tips    - one tip per ability (1, 2, 3, ultimate)
##   strong  - [early, mid, late] text for the "When are they strong?" chapter
##   combos  - list of {name, desc, steps}. Steps (run on the dummies):
##       ["approach", m]       walk until m metres from the target dummy
##       ["cast", slot]        cast at the target dummy (slot 0-3)
##       ["cast", slot, "away"/"side"/"self"]   aim somewhere else
##       ["attack", n]         land n basic attacks
##       ["low", f]            set the target dummy's health to f (to show finishers)
##       ["wait", s]

const ROLE_STRONG := {
	"vanguard": ["Strong. Your damage is good and your taunts win short trades.",
		"Much more health than everyone else. Start fights and protect your carries.",
		"A wall: lots of health, but low damage. Your job is to soak damage and lock down enemies."],
	"arcanist": ["Your best time. High damage and ganks: walk to the side lanes and help.",
		"Still strong. Protect your towers and catch enemies with crowd control.",
		"Your spells still hurt, but you are fragile. Stay behind your Vanguard."],
	"stalker": ["Weak in fights. Farm the jungle camps and get levels.",
		"Your peak. Gank every lane: you are the strongest fighter on the map.",
		"You fall off. Split-push a side lane or ambush lonely enemies."],
	"ranger": ["Weak. Last-hit minions and don't take long fights.",
		"Getting stronger. Fight next to your team.",
		"The strongest damage in the game, and you break towers twice as fast. Stay safe and keep attacking."],
}

const LIST := {
	"brakka": {
		"how": "Jump in first, taunt everyone and take the hits so your team can win the fight.",
		"passive": "When enemies focus you, Bedrock gives you a big shield. It's a second health bar that lets you stay in the fight.",
		"tips": [
			"Shield Bash stops on the first Protector it hits. Use it to start a fight, or to stop an enemy who is running away.",
			"Use Granite Skin when you get slowed or rooted, or just before you walk under an enemy tower.",
			"Quake's TAUNT forces every enemy nearby to attack you instead of your carries.",
			"Mountain Fall makes you Unstoppable. Aim it at the middle of the enemy team to knock up as many as possible."],
		"combos": [
			{"name": "Big engage", "desc": "Mountain Fall knocks up the group, Quake taunts them as they land, and Shield Bash stuns anyone trying to escape.",
				"steps": [["approach", 12.0], ["cast", 3], ["wait", 1.3], ["cast", 2], ["wait", 0.5], ["cast", 0], ["attack", 2]]},
			{"name": "Tower dive", "desc": "Turn on Granite Skin first so the tower and enemies can't hurt you, then Bash in and Quake.",
				"steps": [["approach", 8.0], ["cast", 1], ["wait", 0.3], ["cast", 0], ["wait", 0.4], ["cast", 2], ["attack", 2]]},
		],
	},
	"kaida": {
		"how": "Win duels by stacking Third Strike, healing with Cleave and finishing with Executioner.",
		"passive": "Count your attacks: 1, 2, BIG HIT. The 3rd attack hits hard and heals you, so short trades win you the lane.",
		"tips": [
			"Cleave heals you for 25% of the damage, so hitting minions too heals you more.",
			"Battle Cry TAUNTS enemies close to you and speeds up your whole team. Great for chasing.",
			"Lunge slows everything it passes through. Use it to catch someone, then attack.",
			"Executioner hits harder the lower the enemy's health is. Save it to finish someone off."],
		"combos": [
			{"name": "All-in", "desc": "Lunge in, Battle Cry for attack speed, land a Third Strike, Cleave, then Executioner to finish.",
				"steps": [["approach", 9.0], ["cast", 2], ["wait", 0.3], ["cast", 1], ["attack", 3], ["cast", 0], ["low", 0.4], ["cast", 3], ["attack", 1]]},
			{"name": "Short trade", "desc": "Cleave, land your Third Strike for the heal, then walk away before they hit back.",
				"steps": [["approach", 3.0], ["attack", 2], ["cast", 0], ["attack", 1], ["cast", 2, "away"]]},
		],
	},
	"morwen": {
		"how": "Silence enemies, root them in place and burn them with Witchfire Storm.",
		"passive": "After you hit an enemy with a spell, walk up and attack them once to pop the mark for extra damage.",
		"tips": [
			"Hex Bolt SILENCES: hit an enemy before they use their combo and they can't fight back.",
			"Bog Snare has a short delay. Aim where the enemy is going, not where they are.",
			"Shadow Step is your escape. Keep it ready when you're not fighting.",
			"Witchfire Storm burns for 3 seconds. Root enemies with Bog Snare first so they can't walk out."],
		"combos": [
			{"name": "Root and burn", "desc": "Bog Snare roots them, Witchfire Storm lands on top, Hex Bolt silences, then one attack pops the mark.",
				"steps": [["approach", 11.0], ["cast", 1], ["wait", 0.6], ["cast", 3], ["wait", 0.3], ["cast", 0], ["attack", 1]]},
			{"name": "Poke and leave", "desc": "Hex Bolt, pop the mark with an attack, then Shadow Step back to safety.",
				"steps": [["approach", 10.0], ["cast", 0], ["attack", 1], ["cast", 2, "away"]]},
		],
	},
	"solis": {
		"how": "Cast often to build Astral Charge, then drop an empowered Supernova on the whole team.",
		"passive": "Every ability adds a charge (shown by a ring). With 3 charges your next spell is 25% stronger, so plan to use your big spell 4th.",
		"tips": [
			"Starfall is cheap and lands after 0.6 s. Aim ahead of moving enemies and use it often to build charges.",
			"Radiant Ward also counts as a cast, so it's a free charge and a shield.",
			"Comet Lance goes through every enemy in a line and stuns them all. Line it up!",
			"Supernova explodes after 1 second. Cast it on enemies who are already stunned so they can't run."],
		"combos": [
			{"name": "Charged nuke", "desc": "Ward, Starfall and Comet Lance give 3 charges. Comet Lance stuns, then the empowered Supernova lands.",
				"steps": [["approach", 14.0], ["cast", 1], ["cast", 0], ["wait", 0.4], ["cast", 2], ["wait", 0.2], ["cast", 3], ["wait", 1.2]]},
			{"name": "Stun and strike", "desc": "Comet Lance stuns, so Starfall can't miss.",
				"steps": [["approach", 13.0], ["cast", 2], ["wait", 0.15], ["cast", 0], ["wait", 0.8]]},
		],
	},
	"vex": {
		"how": "Wait for an enemy to get low or alone, then jump in and finish them before they can react.",
		"passive": "Vex hits 15% harder on enemies below half health, and a takedown resets Pounce so you can jump to the next target.",
		"tips": [
			"Pounce works on minions and monsters too. Use it to get in, or to jump away onto a minion.",
			"Bloodlust's life steal keeps you alive in the jungle and in long fights.",
			"Shadow Leap goes over walls. Use it to gank from places enemies don't expect, or to escape.",
			"Hunter's Mark has 12 m range and hits harder on low enemies. It's your finisher."],
		"combos": [
			{"name": "Gank", "desc": "Shadow Leap in for the empowered attack, Pounce, Bloodlust, attack, and Hunter's Mark when they're low.",
				"steps": [["approach", 10.0], ["cast", 2], ["attack", 1], ["cast", 0], ["cast", 1], ["attack", 3], ["low", 0.3], ["cast", 3], ["attack", 1]]},
			{"name": "Reset chain", "desc": "Finish a low enemy with Hunter's Mark: the takedown resets Pounce, so you can jump straight to the next one.",
				"steps": [["approach", 10.0], ["low", 0.12], ["cast", 3], ["attack", 1], ["wait", 0.4], ["cast", 0, "next"], ["attack", 2]]},
		],
	},
	"thorne": {
		"how": "A tough jungler: slow your target, leap on them, and roar to knock up the whole fight.",
		"passive": "Thorne heals in brush and near jungle camps, so you can farm and fight longer without going home.",
		"tips": [
			"Thorn Whip slows the first enemy hit, so it's easy to follow up with Wild Leap.",
			"Bark Hide gives a shield and armor. Use it when you jump in, not after you are already low.",
			"Wild Leap goes over walls and stuns where you land. It's great for ganks.",
			"Primal Roar makes you Unstoppable. Leap into the middle first, then roar to knock up everyone."],
		"combos": [
			{"name": "Leap and roar", "desc": "Wild Leap into the group, Primal Roar knocks everyone up, Thorn Whip slows, then attack.",
				"steps": [["approach", 10.0], ["cast", 2], ["wait", 0.8], ["cast", 3], ["wait", 0.4], ["cast", 0], ["attack", 2]]},
			{"name": "Catch", "desc": "Thorn Whip slows from range, Wild Leap closes the gap and stuns, and Bark Hide keeps you safe.",
				"steps": [["approach", 11.0], ["cast", 0], ["wait", 0.3], ["cast", 2], ["wait", 0.8], ["cast", 1], ["attack", 2]]},
		],
	},
	"lyra": {
		"how": "Stay at max range and keep attacking. Every attack makes you faster, so enemies can't catch you.",
		"passive": "Keep attacking to stay fast: 4 Wind stacks give +2 move speed and +20% attack speed.",
		"tips": [
			"Piercing Arrow hits everything in a line. Hit minions AND the enemy Protector behind them.",
			"Rapid Fire is great on towers. Late game, a tower melts in seconds.",
			"Tumble dodges skillshots, and your next attack hits harder. Roll, then shoot.",
			"Arrow Storm slows everything inside. Use it to finish enemies who are running away."],
		"combos": [
			{"name": "Kite", "desc": "Attack, Tumble sideways to dodge, land the empowered shot, then Rapid Fire to finish the fight.",
				"steps": [["approach", 9.0], ["attack", 1], ["cast", 2, "side"], ["attack", 1], ["cast", 1], ["attack", 4]]},
			{"name": "Siege", "desc": "Arrow Storm slows the group, then Piercing Arrow hits everyone in the line.",
				"steps": [["approach", 12.0], ["cast", 3], ["wait", 0.4], ["cast", 0], ["attack", 2]]},
		],
	},
	"grit": {
		"how": "Count to five: every 5th shot is a Headshot. Burst with Buckshot up close and snipe low enemies with Deadeye.",
		"passive": "Every 5th attack is a Headshot for big bonus damage. Start fights with 4 shots already stacked.",
		"tips": [
			"Buckshot hits hardest up close. It's a cone, so it hits several enemies at once.",
			"Focus gives +3 range, so you can attack from where enemies can't reach you.",
			"Roll removes slows and roots and gives attack speed. Use it to escape, or to dodge.",
			"Deadeye flies 40 m and hits the first enemy Protector. Snipe enemies running away with low health."],
		"combos": [
			{"name": "Burst", "desc": "Focus, shoot until the Headshot lands, Buckshot point-blank, then shoot again.",
				"steps": [["approach", 10.0], ["cast", 1], ["attack", 5], ["approach", 6.0], ["cast", 0], ["attack", 1]]},
			{"name": "Escape and snipe", "desc": "Roll away from danger, then Deadeye the enemy who chased you.",
				"steps": [["approach", 7.0], ["attack", 1], ["cast", 2, "away"], ["wait", 0.4], ["low", 0.35], ["cast", 3], ["wait", 0.8]]},
		],
	},
	# ================================================================ v1.4 advanced Protectors
	"rhogar": {
		"how": "Get between the enemy and a wall, then throw them into it. Wall stuns win fights.",
		"passive": "Unyielding gets stronger as you get lower, so don't panic at half health. You are tougher than you look.",
		"tips": [
			"Overrun pushes enemies aside. Use it to get through minions or to scatter a group.",
			"War Banner buffs your whole team nearby. Plant it right before a fight starts.",
			"Hurl is your key skill: aim so the enemy flies INTO a wall for a 1.5 s stun.",
			"Conqueror's Charge launches one Protector 8 m. Charge from the open side so they hit a wall, or throw them back into your team."],
		"combos": [
			{"name": "Wall slam", "desc": "Overrun in, Hurl them backwards, then charge with the ultimate while they are stunned.",
				"steps": [["approach", 8.0], ["cast", 0], ["wait", 0.4], ["cast", 2], ["wait", 0.5], ["cast", 3], ["attack", 2]]},
			{"name": "Team buff", "desc": "War Banner first, then walk in and Hurl the enemy to your allies.",
				"steps": [["approach", 6.0], ["cast", 1], ["approach", 3.0], ["cast", 2], ["attack", 2]]},
		],
	},
	"corsa": {
		"how": "Start fights by sweeping the enemy team along with Tidal Voyage, then hold them with your anchor.",
		"passive": "Every ability loads an Undertow wave into your next attack. Cast, attack, cast, attack: you'll hit the whole group.",
		"tips": [
			"Anchor Guard is TWO skills: first a shield, then RECAST (press it again) to swing the anchor and knock enemies back.",
			"Riptide Leap goes over walls. Use it to jump onto the backline.",
			"Breaker Charge pushes the first Protector 5 m further. Charge them into a wall for a stun.",
			"Tidal Voyage carries every enemy it touches. Ride it toward your tower or your team, or into a wall for an extra second of stun."],
		"combos": [
			{"name": "Shipwreck", "desc": "Ride the wave through them, leap on the drop point, then guard and swing the anchor.",
				"steps": [["approach", 10.0], ["cast", 3], ["wait", 1.3], ["cast", 1], ["wait", 0.9], ["cast", 0, "self"], ["wait", 0.3], ["cast", 0], ["attack", 2]]},
			{"name": "Breaker", "desc": "Breaker Charge, attack with the Undertow wave, then guard against their reply.",
				"steps": [["approach", 8.0], ["cast", 2], ["wait", 0.5], ["attack", 1], ["cast", 0, "self"], ["attack", 1], ["cast", 0]]},
		],
	},
	"ysolde": {
		"how": "Dance between two stances: Swift to chase and burst, Iron to tank and stun. Every switch gives a shield and a strong attack.",
		"passive": "Switching stance (W) is free and has a 3 s cooldown. Switch often: each switch gives a shield and an empowered attack.",
		"tips": [
			"Swift Q dashes twice. Iron Q is a short-range STUN. Learn both!",
			"Switch Stance changes Q, E and R. Look at your ability icons: they change too.",
			"Swift E knocks up around you. Iron E slows and gives 25% damage reduction.",
			"Swift R flashes to a low enemy to finish them. Iron R is an Unstoppable leap that knocks up a group."],
		"combos": [
			{"name": "Stance dance", "desc": "Swift dash in twice, switch to Iron (shield + strong hit), stun with Iron Q, then Iron Whirl.",
				"steps": [["approach", 9.0], ["cast", 0], ["wait", 0.3], ["cast", 0], ["wait", 0.3], ["cast", 1, "self"], ["attack", 1], ["cast", 0], ["cast", 2], ["attack", 2]]},
			{"name": "Finisher", "desc": "Rising Cut to knock up, attack, then Blade Tempest when they are low.",
				"steps": [["approach", 3.0], ["cast", 2], ["attack", 2], ["low", 0.35], ["cast", 3], ["attack", 1]]},
		],
	},
	"veyl": {
		"how": "Cover the ground in rune traps, stun enemies with Checkline, and lock them inside the Grand Board.",
		"passive": "Every ability hit adds a Rune Mark. The 3rd one explodes and roots, so land three hits quickly.",
		"tips": [
			"Rune Trap lasts 6 s and you can have 3. Put them where enemies will walk: in brush, on escape paths.",
			"Castling teleports you to your newest rune and blows it up. It is also your escape.",
			"Checkline goes through every enemy and STUNS them all for 0.75 s. Aim along a line of enemies.",
			"Grand Board traps enemy Protectors for 5 s. Stand inside it yourself: your cooldowns run twice as fast."],
		"combos": [
			{"name": "Checkmate", "desc": "Trap, stun with Checkline (the trap goes off), then lock them in the Grand Board and keep trapping.",
				"steps": [["approach", 12.0], ["cast", 0], ["wait", 0.5], ["cast", 2], ["wait", 0.5], ["cast", 3], ["wait", 0.6], ["cast", 0], ["wait", 0.8]]},
			{"name": "Castling", "desc": "Put a rune next to them, then Castling onto it for an instant explosion.",
				"steps": [["approach", 12.0], ["cast", 0], ["wait", 0.3], ["cast", 1], ["attack", 2]]},
		],
	},
	"lirael": {
		"how": "Keep moving. Dash around enemies, cut them with Petal Fan, and heal off every hit.",
		"passive": "Every ability hit on a Protector heals you and cuts Dance Step's cooldown. More hits = more dashes = more healing.",
		"tips": [
			"Petal Fan comes back to you. Stand so it hits on the way out AND on the way back.",
			"Dance Step dashes 3 times within 3 s and has a short cooldown that every hit cuts further. Keep moving and keep hitting: you can fight for a long time.",
			"Moonlit Bloom stuns after 0.8 s. Cast it where the enemy will be, not where they are.",
			"Petal Storm follows you for 5 s and doubles your cooldown speed. Dance through the enemy team while it is on."],
		"combos": [
			{"name": "Petal dance", "desc": "Fan, dash in, Bloom, dash through, then the Petal Storm.",
				"steps": [["approach", 10.0], ["cast", 0], ["cast", 1], ["wait", 0.3], ["cast", 2], ["wait", 0.9], ["cast", 3], ["cast", 1], ["wait", 0.3], ["cast", 0], ["cast", 1]]},
			{"name": "Poke and run", "desc": "Throw Petal Fan, then dash away while it flies back.",
				"steps": [["approach", 11.0], ["cast", 0], ["wait", 0.2], ["cast", 1, "away"], ["wait", 1.0]]},
		],
	},
	"kestrel": {
		"how": "Stay VERY far away. Your abilities hit 35% harder and come back faster from long range. Hop back whenever someone gets close.",
		"passive": "Far Sight rewards distance: hit from at least 65% of the ability's range for +35% damage and a 30% cooldown refund.",
		"tips": [
			"Needle Ray is thin and fast. Aim at slow targets, or at enemies who are pulled or stunned.",
			"Recoil Hop jumps AWAY from where you aim. Aim at the enemy chasing you and you hop out of reach.",
			"Gravity Well pulls enemies together. Follow it with Starpiercer down the middle.",
			"Starpiercer fires 3 times within 8 s across the map. Use it to finish runners or to hit a whole team in a lane."],
		"combos": [
			{"name": "Gravity snipe", "desc": "Pull them together with Gravity Well, then fire Starpiercer and Needle Ray from far away.",
				"steps": [["approach", 15.0], ["cast", 2], ["wait", 0.8], ["cast", 3], ["wait", 0.5], ["cast", 3], ["cast", 0], ["wait", 0.5], ["cast", 3]]},
			{"name": "Hop and shoot", "desc": "Someone is on you: Recoil Hop away, then Needle Ray them from the edge of your range.",
				"steps": [["approach", 4.0], ["cast", 1], ["wait", 0.4], ["cast", 0], ["wait", 0.5]]},
		],
	},
	"selka": {
		"how": "Mark enemies with Moon Disc and your other skills, then dash through them with Eclipse Rush. Every marked enemy gives the dash back.",
		"passive": "Lunar Mark: your abilities mark enemies for 5 s. Your first attack on a mark pops it for bonus damage. Eclipse Rush through any marked enemy (marked by any skill) is ready again.",
		"tips": [
			"Moon Disc is thrown from range. Hit someone first to mark them from safety.",
			"Moon Veil is a small shield and marks everyone around you. Use it in the middle of a group before Eclipse Rush.",
			"Lunar Step marks every enemy you dash through.",
			"Eclipse Rush is a dash. Through a marked enemy it is ready again at once: dash from mark to mark."],
		"combos": [
			{"name": "Moon chain", "desc": "Moon Disc to mark, Eclipse Rush through them (reset), Moon Veil, Eclipse Rush again.",
				"steps": [["approach", 10.0], ["cast", 0], ["wait", 0.5], ["cast", 3], ["wait", 0.4], ["cast", 1], ["wait", 0.2], ["cast", 3], ["wait", 0.4]]},
			{"name": "Step and pop", "desc": "Lunar Step through them to mark, then attack to pop the mark.",
				"steps": [["approach", 6.0], ["cast", 2], ["wait", 0.4], ["attack", 2]]},
		],
	},
	"kaelen": {
		"how": "Never stand still. Vault, dash and lunge in and out of fights: you have four movement skills and you are light and fast.",
		"passive": "Every 4th attack, and your first attack after Spear Vault, deals bonus damage and knocks the target up for a moment.",
		"tips": [
			"Spear Vault goes over walls and can be used twice. Vault in, then vault out.",
			"Wind Step dashes twice, and a Protector hit refunds some of its cooldown. Use it to chase or to dodge.",
			"Piercing Lunge jumps onto any enemy unit, even a minion or monster, so you can use it to escape too.",
			"Whirlwind Spear makes you Unstoppable and fast. Press it again for Skyward Thrust, a long dash to finish or to leave."],
		"combos": [
			{"name": "Vault and lunge", "desc": "Spear Vault in, attack for the knock-up, Piercing Lunge, then Wind Step away.",
				"steps": [["approach", 8.0], ["cast", 0], ["wait", 0.5], ["attack", 1], ["cast", 2], ["wait", 0.3], ["attack", 1], ["cast", 1], ["wait", 0.4]]},
			{"name": "Storm and thrust", "desc": "Lunge in, spin with Whirlwind Spear, then finish with Skyward Thrust through them.",
				"steps": [["approach", 7.0], ["cast", 2], ["wait", 0.3], ["cast", 3], ["wait", 1.2], ["cast", 3], ["wait", 0.6]]},
		],
	},
	"ryn": {
		"how": "Chain Phase Cuts: every hit (even on minions and monsters) gives most of the cooldown back. Build 3 Rift stacks on a Protector to burst them.",
		"passive": "Riftcut: attacks and abilities on a Protector add Rift stacks. At 3 stacks they burst for 6% of the target's max health.",
		"tips": [
			"Phase Cut refunds 60% of its cooldown when it hits ANY enemy. Cut through camps and minion waves again and again.",
			"Rift Step dashes twice. Use the first to go in, keep the second to get out.",
			"Crescent Kick knocks up enemies in front of you. Use it right after a dash.",
			"Thousand Cuts makes you untargetable. Use it to dodge a big ultimate and hit back at the same time."],
		"combos": [
			{"name": "Rift chain", "desc": "Phase Cut, Rift Step back through, Phase Cut again (refunded), kick.",
				"steps": [["approach", 7.0], ["cast", 0], ["wait", 0.3], ["cast", 1], ["wait", 0.3], ["cast", 0], ["wait", 0.3], ["cast", 2], ["attack", 1]]},
			{"name": "Thousand Cuts", "desc": "Dash in, then vanish into Thousand Cuts and finish with attacks.",
				"steps": [["approach", 7.0], ["cast", 0], ["wait", 0.3], ["cast", 3], ["wait", 1.3], ["attack", 2]]},
		],
	},
	"azhar": {
		"how": "Your damage is in your basic attacks. Load ammo with your first three skills and keep shooting; turn into a dragon for big fights.",
		"passive": "Dragon Fury: attacks build Fury (loaded attacks give 2). At 5 Fury your next attack breathes fire on everything around the target.",
		"tips": [
			"Fire Rounds: 3 attacks that burst onto enemies around the target. Great for minion waves and team fights.",
			"Ash Rounds: 3 attacks that slow. Load them when you need to chase or keep someone away.",
			"Lance Rounds: 3 attacks that pierce enemies behind the target, plus attack speed. Load all three ammo types for one huge volley.",
			"Dragon Ascent flies up and dives onto a spot, then you are a dragon for 10 s. Use it to jump into a fight or to escape."],
		"combos": [
			{"name": "Full volley", "desc": "Load Fire, Ash and Lance rounds, then shoot: every attack bursts, slows and pierces.",
				"steps": [["approach", 9.0], ["cast", 0], ["cast", 1], ["cast", 2], ["attack", 3]]},
			{"name": "Dragon dive", "desc": "Dragon Ascent onto them, load Fire Rounds and keep attacking as a dragon.",
				"steps": [["approach", 11.0], ["cast", 3], ["wait", 0.8], ["cast", 0], ["attack", 3]]},
		],
	},
	"tamsin": {
		"how": "Keep shooting. Your skills make space and slow enemies; your basic attacks (and Loaded Rounds) do the damage.",
		"passive": "Loaded Round: after every skill, your next attack has +4 range and bonus damage. Attacks also cut Flip Shot's cooldown.",
		"tips": [
			"Flip Shot is your escape. Attacks shorten its cooldown, so keep shooting while you kite.",
			"Sticky Bomb blasts enemies away from its centre. Throw it behind an enemy to push them toward you, or in front to keep them off you.",
			"Bolas slow the first enemy by 50%. Then shoot them while they cannot run.",
			"Siege Cannon knocks the first Protector far back. Aim so they fly into a wall for a stun."],
		"combos": [
			{"name": "Slow and shoot", "desc": "Bolas to slow, Loaded Round attack, Flip Shot, another Loaded Round.",
				"steps": [["approach", 9.0], ["cast", 2], ["wait", 0.4], ["attack", 2], ["cast", 0], ["wait", 0.3], ["attack", 2]]},
			{"name": "Cannon to the wall", "desc": "Sticky Bomb to push them, then Siege Cannon them into the wall.",
				"steps": [["approach", 10.0], ["cast", 1], ["wait", 1.2], ["cast", 3], ["wait", 0.6], ["attack", 2]]},
		],
	},
	"faen": {
		"how": "Shoot from far in Bow Form, switch to Blade Form to finish or survive. Every switch empowers an attack.",
		"passive": "Switching form (W) gives an empowered attack and 30% attack speed. Blade Form is melee with life steal and armor.",
		"tips": [
			"Bow Q is a piercing arrow. Blade Q is a dash. Same key, different skill: check your icons.",
			"Shift (W) has a 2.5 s cooldown. Switch when an enemy dives you (to Blade) or runs away (to Bow).",
			"Bow E roots after 0.6 s. Blade E spins and heals you for 30% of its damage.",
			"Bow R rains arrows on an area. Blade R pounces on a low Protector to finish them."],
		"combos": [
			{"name": "Shift strike", "desc": "Thorn Trap to root, Split Arrow, then switch to Blade, dash in, spin and pounce.",
				"steps": [["approach", 10.0], ["cast", 2], ["wait", 0.7], ["cast", 0], ["cast", 1, "self"], ["cast", 0], ["cast", 2], ["low", 0.35], ["cast", 3], ["attack", 2]]},
			{"name": "Volley", "desc": "Rain Verdant Volley on them and keep shooting from Bow Form.",
				"steps": [["approach", 12.0], ["cast", 3], ["attack", 4]]},
		],
	},
	"iskra": {
		"how": "Two heroes in one. On the ground: leap in and strike up close. On a wall: shoot from far away, dive with your hawk, then drop on a target to finish them.",
		"passive": "Wallwing: Wall Climb puts you on a wall and you STAY there - you can't walk off. Your attacks become long-range bolts and every skill changes (watch the icons). The only ways down are Wall Drop (3) or your ultimate (4), or being knocked out of the sky during Wall Flight. Landing makes your next attack Swoop.",
		"tips": [
			"Talon Dive: your hawk smashes a spot. Short range on the ground, 11 m from the wall (Sky Dive).",
			"Wall Climb: aim at rocks, a jungle wall or the map edge. On the wall it becomes Wall Flight: fly to another wall while you shoot - but any stun, root or silence knocks you out of the sky.",
			"Shadow Talon leaps onto any enemy (great for jungle camps). On the wall it is Wall Drop, your way down: drop onto an enemy or any spot within 12 m with a heavy, slowing hit (free to cast).",
			"Thousand Talons: 7 strikes from the air, untargetable, then a dive. From a wall you drop down to use it."],
		"combos": [
			{"name": "Leap and dive", "desc": "Leap in with Shadow Talon, smash them with Talon Dive and keep striking.",
				"steps": [["approach", 8.0], ["cast", 2], ["wait", 0.3], ["cast", 0], ["attack", 3]]},
			{"name": "Thousand Talons", "desc": "Slow them with Talon Dive, then finish with your ultimate from the air.",
				"steps": [["approach", 5.0], ["cast", 0], ["attack", 2], ["low", 0.4], ["cast", 3], ["wait", 1.8], ["attack", 2]]},
		],
	},
}
