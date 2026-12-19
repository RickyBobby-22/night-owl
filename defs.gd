extends RefCounted
# Every number worth tuning: guns, gadgets, what objects do, what loot is worth, what jobs pay.

# cd: seconds between shots. kick: camera punch in pixels. bloom: spread added per shot (degrees).
# push: how far a hit throws someone. noise: how far it carries in metres.
const WEAPONS := {
	"hands": {"name": "EMPTY HANDS", "melee": true, "cd": .24, "reach": .85, "arc": 1.15, "dmg": 0., "kick": 3.5, "push": 4.5, "noise": 3., "icon": "i_hands", "held": "", "about": "SHOVE. LOOKS INNOCENT."},
	"bat": {"name": "BASEBALL BAT", "melee": true, "cd": .30, "reach": 1.05, "arc": 1.25, "dmg": 1., "kick": 4.5, "push": 7., "noise": 4., "icon": "i_bat", "held": "h_bat", "about": "PUTS PEOPLE DOWN. BREAKS ANYTHING GLASS."},
	"crowbar": {"name": "CROWBAR", "melee": true, "cd": .36, "reach": .98, "arc": 1.0, "dmg": 1., "kick": 4.5, "push": 5.5, "noise": 4., "icon": "i_crowbar", "held": "h_crowbar", "price": 150, "about": "PRIES LOCKS AND REGISTERS IN HALF THE TIME."},
	"guitar": {"name": "GUITAR", "melee": true, "cd": .42, "reach": 1.2, "arc": 1.5, "dmg": 1., "kick": 6., "push": 8., "noise": 9., "icon": "i_guitar", "held": "h_guitar", "uses": 3, "about": "ENCORE."},
	"pistol": {"name": "9MM PISTOL", "mag": 12, "spare": 36, "cd": .16, "reload": 1.0, "dmg": 1.0, "pellets": 1, "spread": .9, "bloom": 2.6, "bloom_max": 9., "kick": 6.0, "shake": .2, "push": 3.2, "range": 20., "noise": 26., "snd": "pistol", "flash": 1.0, "recoil": 3., "icon": "i_pistol", "held": "h_pistol", "about": "QUICK AND HONEST."},
	"silent": {"name": "QUIET .22", "mag": 8, "spare": 24, "cd": .22, "reload": 1.15, "dmg": .55, "head": 2., "pellets": 1, "spread": .5, "bloom": 1.8, "bloom_max": 6., "kick": 2.6, "shake": .07, "push": 1.2, "range": 16., "noise": 4.5, "snd": "silent", "flash": .25, "recoil": 2., "icon": "i_silent", "held": "h_silent", "price": 1800, "about": "ONE SHOT DROPS ANYONE WHO HASN'T SEEN YOU."},
	"revolver": {"name": ".44 REVOLVER", "mag": 6, "spare": 18, "cd": .44, "reload": 1.7, "dmg": 3., "pellets": 1, "spread": .3, "bloom": 5., "bloom_max": 12., "kick": 12., "shake": .42, "push": 8., "range": 24., "noise": 32., "pierce": 3, "snd": "revolver", "flash": 1.6, "recoil": 6., "icon": "i_revolver", "held": "h_revolver", "price": 900, "about": "GOES THROUGH PEOPLE, DOORS AND LOCKS."},
	"smg": {"name": "MACHINE PISTOL", "mag": 30, "spare": 90, "cd": .07, "auto": true, "reload": 1.45, "dmg": .55, "pellets": 1, "spread": 1.6, "bloom": 1.25, "bloom_max": 13., "kick": 3.0, "shake": .12, "push": 1.6, "range": 16., "noise": 24., "snd": "smg", "flash": .8, "recoil": 2., "icon": "i_smg", "held": "h_smg", "price": 4000, "about": "THIRTY ROUNDS, TWO SECONDS. HANG ON."},
	"shotgun": {"name": "PUMP SHOTGUN", "mag": 6, "spare": 18, "cd": .68, "reload": .42, "shells": true, "dmg": .62, "pellets": 9, "spread": 6.2, "bloom": 0., "bloom_max": 0., "kick": 13., "shake": .5, "push": 2.1, "range": 13., "fall": 4.5, "noise": 30., "snd": "shotgun", "flash": 1.9, "recoil": 7., "pump": .30, "icon": "i_shotgun", "held": "h_shotgun", "price": 1500, "about": "PUTS PEOPLE THROUGH WINDOWS. UP CLOSE."},
	"smoke": {"name": "SMOKE", "gadget": true, "icon": "i_smoke", "held": "h_smoke", "price": 60, "free": 1, "max": 4, "about": "BLOCKS SIGHT. CAMERAS TOO."},
	"c4": {"name": "SHAPED CHARGE", "gadget": true, "icon": "i_c4", "held": "h_c4", "price": 250, "free": 0, "max": 3, "about": "DOORS, SAFES, WALLS. NOT SUBTLE."},
	"coin": {"name": "COINS", "gadget": true, "icon": "i_coin", "held": "h_coin", "price": 0, "free": 5, "max": 5, "about": "SOMEBODY ALWAYS GOES TO LOOK."},
}
# Clockwise from straight up. Letting go in the middle empties your hands.
const WHEEL := ["pistol", "silent", "revolver", "smg", "shotgun", "c4", "smoke", "coin", "crowbar", "bat"]
const SHOP := ["crowbar", "revolver", "silent", "shotgun", "smg"]
const SUPPLIES := ["smoke", "c4"]
const VEST := 300
const NPC_GUNS := {
	"pistol": {"cd": .42, "burst": 3, "rest": 1.0, "spread": 5., "speed": 21., "snd": "pistol", "pellets": 1, "held": "h_pistol", "drop": "pistol"},
	"revolver": {"cd": .7, "burst": 2, "rest": 1.1, "spread": 3.5, "speed": 25., "snd": "revolver", "pellets": 1, "held": "h_revolver", "drop": "revolver"},
	"shotgun": {"cd": 1.0, "burst": 1, "rest": 1.0, "spread": 9., "speed": 19., "snd": "shotgun", "pellets": 5, "held": "h_shotgun", "drop": "shotgun"},
	"smg": {"cd": .1, "burst": 7, "rest": 1.2, "spread": 8., "speed": 21., "snd": "smg", "pellets": 1, "held": "h_smg", "drop": "smg"},
}

# hp: hits before it goes. burst: what flies out. loud: noise when it breaks. nosolid: walk over it.
# tall: blocks sight standing up. Names match sprites; a kind covers every variant that starts with it.
const OBJ := {
	"cooler": {"hp": 1, "burst": "snack", "snd": "glass", "loud": 11., "x": true, "tall": true}, "gondola": {"hp": 3, "burst": "snack", "snd": "thud", "loud": 6., "x": true},
	"microwave": {"hp": 1, "snd": "spark", "loud": 6., "x": true}, "atm": {"hp": 8, "snd": "thud", "loud": 9., "x": true, "cash": 480, "tall": true},
	"cigs": {"hp": 3, "burst": "smokes", "snd": "thud", "loud": 5.}, "till": {"hp": 2, "snd": "till", "loud": 8.}, "case_": {"hp": 1, "snd": "glass", "loud": 13., "x": true},
	"crown": {"hp": 2, "snd": "glass", "loud": 14., "x": true}, "safe": {"hp": 99, "snd": "thud", "loud": 8.}, "deposit": {"hp": 99, "snd": "thud", "loud": 8., "tall": true}, "propane": {"hp": 1, "snd": "boom", "loud": 34., "x": true, "blast": 4.2},
	"extinguisher": {"hp": 1, "snd": "spray", "loud": 7., "x": true}, "camera": {"hp": 1, "snd": "spark", "loud": 4., "x": true}, "breaker": {"hp": 2, "snd": "spark", "loud": 5.}, "oddshelf": {"hp": 2, "burst": "odd", "snd": "crash", "loud": 10., "x": true},
	"rack": {"hp": 3, "burst": "box", "snd": "thud", "loud": 7., "x": true, "tall": true}, "target": {"hp": 1, "snd": "thud", "loud": 0., "x": true}, "cctv": {"hp": 2, "snd": "spark", "loud": 5.}, "security": {"hp": 3, "snd": "spark", "loud": 6.},
	"drumkit": {"hp": 4, "snd": "drum", "loud": 15.}, "amp": {"hp": 3, "snd": "spark", "loud": 8.}, "tvs": {"hp": 2, "snd": "glass", "loud": 8.}, "tv": {"hp": 1, "snd": "glass", "loud": 7.}, "guitars": {"hp": 3, "snd": "twang", "loud": 8.},
	"wet_sign": {"hp": 1, "nosolid": true, "snd": "thud", "loud": 3.}, "rope": {"hp": 1, "nosolid": true, "snd": "thud", "loud": 2.}, "vent": {"nosolid": true}, "trash": {"nosolid": true}, "spinner": {"hp": 2, "burst": "odd", "snd": "thud", "loud": 5.},
	"slush": {"hp": 1, "burst": "slush", "snd": "glass", "loud": 7., "tall": true}, "hotdogs": {"hp": 2, "burst": "snack", "snd": "thud", "loud": 5.}, "mags": {"hp": 2, "burst": "paper", "snd": "thud", "loud": 3.}, "icechest": {"hp": 2, "burst": "snack", "snd": "glass", "loud": 8.},
	"crates": {"hp": 3, "burst": "box", "snd": "thud", "loud": 4.}, "drum": {"hp": 5, "snd": "thud", "loud": 8.}, "newsbox": {"hp": 3, "burst": "paper", "snd": "thud", "loud": 5.}, "sink": {"hp": 3, "snd": "thud", "loud": 5.}, "toilet": {"hp": 3, "snd": "crash", "loud": 6.},
	"lamp": {"hp": 2, "snd": "spark", "loud": 6.}, "floorlamp": {"hp": 1, "snd": "glass", "loud": 4.}, "palm": {"hp": 2, "burst": "leaf", "snd": "thud", "loud": 3.}, "planter": {"hp": 3, "burst": "leaf", "snd": "thud", "loud": 3.}, "chair": {"nosolid": true}, "mop": {"nosolid": true}, "baskets": {"nosolid": true},
	"walllamp": {"hp": 1, "snd": "glass", "loud": 4.}, "sign_": {"hp": 3, "snd": "spark", "loud": 6.}, "gold": {}, "cash": {}, "payphone": {"hp": 4, "snd": "thud", "loud": 5., "tall": true}, "lockers": {"tall": true}, "fridge": {"tall": true}, "dumpster": {}, "arcade": {"tall": true},
	"jukebox": {"tall": true}, "detector": {"nosolid": true}, "strip": {"nosolid": true}, "bollard": {"hp": 99}, "hydrant": {"hp": 3, "burst": "water", "snd": "spray", "loud": 5.}, "wardrobe": {"tall": true}, "gembench": {"hp": 9}, "painting": {}, "bottle": {"hp": 1, "snd": "boom", "loud": 34., "blast": 3.6}, "lootsafe": {"hp": 99},
}
# What is inside, as [item, count]. Anything not listed is empty.
const CONTENTS := {
	"nite": {"till": [["cash0", 5, 44]], "cigs": [["smokes", 7, 20]], "safe": [["cash1", 6, 140], ["coin", 3, 20]], "atm": [["cash0", 8, 60]], "cctv": []},
	"pawn": {"till": [["cash0", 5, 68]], "safe": [["cash1", 6, 190], ["ring", 2, 180]], "case_ring": [["ring", 5, 140]], "case_watch": [["watch", 5, 170]], "case_gold": [["gold", 4, 260]], "case_neck": [["neck", 4, 210]], "case_gems": [["gem", 6, 190]],
		"crown": [["crown", 1, 2600]], "deposit": [["gem", 2, 190], ["cash1", 2, 170], ["ring", 1, 150]], "oddshelf": [["odd", 5, 45]], "gembench": [["gem", 2, 190]]},
}
const ITEM := {"cash0": ["p_cash0", 1.], "cash1": ["p_cash1", 1.], "coin": ["p_coin", .3], "ring": ["p_ring", .4], "watch": ["p_watch", .5], "neck": ["p_neck", .5], "gold": ["p_gold", 2.], "bar": ["p_bar", 3.], "gem": ["p_gem", .4], "smokes": ["p_smokes", .6], "odd": ["p_odd", 1.2], "crown": ["p_crown", 2.], "key": ["p_key", 0.], "note": ["p_note", 0.], "snack": ["p_snack", .1], "ammo": ["p_ammo", 0.], "vest": ["p_vest", 0.]}

const JOBS := {
	"nite": {"name": "NITE OWL", "kind": "CORNER STORE", "stars": 1, "guess": "$2,000", "par": 75., "brief": ["ONE CLERK, SHOTGUN UNDER THE COUNTER.", "SAFE IN THE BACK OFFICE, CODE IN THE CLERK'S HEAD.", "SOMEBODY LEFT THE KEYS IN THAT PICKUP."],
		"ways": {"till_smash": "SMASHED THE REGISTER", "till_open": "THE CLERK OPENED THE REGISTER", "code": "TALKED THE CODE OUT OF THEM", "crack": "CRACKED THE SAFE BY EAR", "blast": "BLEW THE SAFE", "carry": "LEFT WITH THE WHOLE SAFE", "power": "CUT THE POWER", "ram": "PARKED IN THE SNACK AISLE", "vent": "IN THROUGH THE RESTROOM VENT", "uniform": "DRESSED FOR THE SHIFT", "phone": "CALLED THE STORE", "micro": "METAL IN THE MICROWAVE", "propane": "PROPANE DOOR", "fire": "PULLED THE FIRE ALARM", "atm": "ROBBED THE ROBOT", "keys": "BORROWED THE KEYS", "tape": "WIPED THE TAPE", "window": "USED THE WINDOW AS A DOOR"}},
	"pawn": {"name": "CROWN PAWN", "kind": "PAWN & JEWELS", "stars": 2, "guess": "$12,000+", "par": 150., "brief": ["FRONT DOOR BUZZES FOR POLITE CUSTOMERS ONLY.", "TWO GUARDS. THE CASES ARE ALARMED WHILE THE POWER IS ON.", "VAULT CODE IS IN THE MANAGER'S OFFICE, OR BRING A BANG."],
		"ways": {"buzz": "BUZZED IN LIKE A CUSTOMER", "smash": "SMASH AND GRAB", "quiet_case": "CUT THE GLASS", "crown": "TOOK THE CROWN", "vault_code": "WALKED INTO THE VAULT", "vault_blast": "BLEW THE VAULT", "vault_drill": "CRACKED THE VAULT", "power": "CUT THE POWER", "ram": "REVERSE DELIVERY", "vent": "IN THROUGH THE VENT", "uniform": "DRESSED FOR THE SHIFT", "phone": "CALLED THE MANAGER", "propane": "PROPANE DOOR", "fire": "PULLED THE FIRE ALARM", "keys": "BORROWED THE KEYS", "tape": "WIPED THE TAPE", "art": "ART LOVER", "encore": "ENCORE", "amp": "SOUND CHECK", "roller": "OPENED THE LOADING DOOR"}},
}
const LATER := ["HALVORSEN JEWELS", "THE BLUE ROOM CASINO", "FIRST FEDERAL"]
const COATS := [["SLATE", "3f4a63"], ["OXBLOOD", "8a3038"], ["MUSTARD", "c98a2c"], ["PINE", "3f6b4c"], ["VIOLET", "6a4a94"], ["BONE", "c8c0ac"]]
const MASKS := [["BANDANA", "2c2c3a"], ["OWL", "a8743c"], ["SKULL", "e6e2d4"], ["HOT PINK", "f05a9c"], ["FOX", "e07a30"]]

static func odef(k: String) -> Dictionary:
	if OBJ.has(k):
		return OBJ[k]
	var best := ""
	for q: String in OBJ:
		if k.begins_with(q) and q.length() > best.length():
			best = q
	return OBJ[best] if best != "" else {}

static func money(v: float) -> String:
	var s := str(absi(roundi(v)))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-$" if v < -.5 else "$") + out
