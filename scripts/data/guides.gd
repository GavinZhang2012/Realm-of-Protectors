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
}
