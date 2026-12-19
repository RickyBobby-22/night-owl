extends RefCounted
# Every number worth tuning: guns, gadgets, what objects do, what loot is worth, what jobs pay.

# cd: seconds between shots. kick: camera punch in pixels. bloom: spread added per shot (degrees).
# push: how far a hit throws someone. noise: how far it carries in metres.
const WEAPONS := {
	"hands": {"name": "EMPTY HANDS", "melee": true, "cd": .24, "reach": .85, "arc": 1.15, "dmg": 0., "kick": 3.5, "push": 4.5, "noise": 3., "icon": "i_hands", "held": "", "about": "SHOVE. LOOKS INNOCENT."},
	"bat": {"name": "BASEBALL BAT", "melee": true, "cd": .30, "reach": 1.05, "arc": 1.25, "dmg": 1., "kick": 4.5, "push": 7., "noise": 4., "icon": "i_bat", "held": "h_bat", "about": "PUTS PEOPLE DOWN. BREAKS ANYTHING GLASS."},
	"crowbar": {"name": "CROWBAR", "melee": true, "cd": .36, "reach": .98, "arc": 1.0, "dmg": 1., "kick": 4.5, "push": 5.5, "noise": 4., "icon": "i_crowbar", "held": "h_crowbar", "price": 150, "about": "PRIES DOORS, REGISTERS AND CASH MACHINES."},
	"guitar": {"name": "GUITAR", "melee": true, "cd": .42, "reach": 1.2, "arc": 1.5, "dmg": 1., "kick": 6., "push": 8., "noise": 9., "icon": "i_guitar", "held": "h_guitar", "uses": 3, "about": "ENCORE."},
	"pistol": {"name": "9MM PISTOL", "mag": 12, "spare": 36, "cd": .16, "reload": 1.0, "dmg": 1.0, "pellets": 1, "spread": .9, "bloom": 2.6, "bloom_max": 9., "kick": 6.0, "shake": .2, "push": 3.2, "range": 20., "noise": 26., "snd": "pistol", "flash": 1.0, "recoil": 3., "icon": "i_pistol", "held": "h_pistol", "about": "QUICK AND HONEST."},
	"silent": {"name": "QUIET .22", "mag": 8, "spare": 24, "cd": .22, "reload": 1.15, "dmg": .55, "head": 2., "pellets": 1, "spread": .5, "bloom": 1.8, "bloom_max": 6., "kick": 2.6, "shake": .07, "push": 1.2, "range": 16., "noise": 4.5, "snd": "silent", "flash": .25, "recoil": 2., "icon": "i_silent", "held": "h_silent", "price": 1800, "about": "ONE SHOT DROPS ANYONE WHO HASN'T SEEN YOU."},
	"revolver": {"name": ".44 REVOLVER", "mag": 6, "spare": 18, "cd": .44, "reload": 1.7, "dmg": 3., "pellets": 1, "spread": .3, "bloom": 5., "bloom_max": 12., "kick": 12., "shake": .42, "push": 8., "range": 24., "noise": 32., "pierce": 3, "snd": "revolver", "flash": 1.6, "recoil": 6., "icon": "i_revolver", "held": "h_revolver", "price": 900, "about": "GOES THROUGH PEOPLE, DOORS AND LOCKS."},
	"smg": {"name": "TEK-9", "mag": 32, "spare": 96, "cd": .066, "auto": true, "reload": 1.2, "dmg": .5, "pellets": 1, "spread": 2.6, "bloom": 1.5, "bloom_max": 17., "kick": 2.6, "shake": .12, "push": 1.3, "range": 13., "noise": 24., "snd": "smg", "flash": .75, "recoil": 2.6, "icon": "i_smg", "held": "h_smg", "price": 2400, "about": "ONE HAND, THIRTY-TWO ROUNDS, NO MANNERS."},
	"shotgun": {"name": "PUMP SHOTGUN", "mag": 6, "spare": 18, "cd": .68, "reload": .42, "shells": true, "dmg": .62, "pellets": 9, "spread": 6.2, "bloom": 0., "bloom_max": 0., "kick": 13., "shake": .5, "push": 2.1, "range": 13., "fall": 4.5, "noise": 30., "snd": "shotgun", "flash": 1.9, "recoil": 7., "pump": .30, "icon": "i_shotgun", "held": "h_shotgun", "price": 1500, "about": "PUTS PEOPLE THROUGH WINDOWS. UP CLOSE."},
	"smoke": {"name": "SMOKE", "gadget": true, "icon": "i_smoke", "held": "h_smoke", "price": 60, "free": 1, "max": 4, "about": "NOBODY SEES THROUGH IT. NOBODY SHOOTS INTO IT."},
	"flash": {"name": "FLASHBANG", "gadget": true, "icon": "i_flash", "held": "h_flash", "price": 90, "free": 0, "max": 4, "about": "BLINDS A ROOM FOR FOUR SECONDS. YOU TOO."},
	"jam": {"name": "SIGNAL JAMMER", "gadget": true, "icon": "i_jam", "held": "h_jam", "price": 350, "free": 0, "max": 2, "about": "NO CALLS, ALARMS OR CAMERAS FOR 25 SECONDS."},
	"c4": {"name": "SHAPED CHARGE", "gadget": true, "icon": "i_c4", "held": "h_c4", "price": 250, "free": 0, "max": 3, "about": "DOORS, SAFES, WALLS. NOT SUBTLE."},
	"coin": {"name": "COINS", "gadget": true, "icon": "i_coin", "held": "h_coin", "price": 0, "free": 5, "max": 5, "about": "SOMEBODY ALWAYS GOES TO LOOK."},
}
# Clockwise from straight up. Letting go in the middle empties your hands.
const WHEEL := ["pistol", "silent", "revolver", "smg", "shotgun", "c4", "flash", "smoke", "jam", "coin", "crowbar", "bat"]
const SHOP := ["crowbar", "revolver", "silent", "shotgun", "smg"]
const SUPPLIES := ["smoke", "flash", "c4", "jam"]
# Tools you buy once. They are never in your hands: owning one changes what the use key offers.
const KIT := {
	"picks": {"name": "BENT PICKS", "price": 0, "about": "OPENS AN ORDINARY LOCK, PIN BY PIN."},
	"cutter": {"name": "GLASS CUTTER", "price": 200, "about": "CASES AND WINDOWS, WITHOUT THE NOISE."},
	"shoes": {"name": "SOFT SHOES", "price": 250, "about": "RUN WITHOUT BEING HEARD."},
	"stetho": {"name": "STETHOSCOPE", "price": 300, "about": "CRACK A SAFE BY EAR."},
	"bag": {"name": "BIG BAG", "price": 400, "about": "HEAVY LOOT SLOWS YOU HALF AS MUCH."},
	"propicks": {"name": "LOCKSMITH'S PICKS", "price": 450, "about": "FEWER PINS, WIDER GAPS."},
	"grinder": {"name": "ANGLE GRINDER", "price": 600, "about": "STEEL DOORS, SHUTTERS, CASH MACHINES. LOUD."},
	"scanner": {"name": "POLICE SCANNER", "price": 700, "about": "SHOWS EVERY OFFICER, WALLS OR NOT."},
	"drill": {"name": "CORE DRILL", "price": 900, "about": "VAULTS, SAFES AND DEPOSIT BOXES."},
}
# What a body costs at the end: a share of the take, or the flat sum if that is more.
const BILL := {"civ": [.12, 300.], "armed": [.04, 100.], "cop": [.05, 150.]}
const BILL_MAX := .6
const LEFT := [.25, 500.]        # leaving a friend on the floor, each
const VEST := 300
const NPC_GUNS := {
	"pistol": {"cd": .42, "burst": 3, "rest": 1.0, "spread": 5., "speed": 21., "snd": "pistol", "pellets": 1, "held": "h_pistol", "drop": "pistol"},
	"revolver": {"cd": .7, "burst": 2, "rest": 1.1, "spread": 3.5, "speed": 25., "snd": "revolver", "pellets": 1, "held": "h_revolver", "drop": "revolver"},
	"shotgun": {"cd": 1.0, "burst": 1, "rest": 1.0, "spread": 9., "speed": 19., "snd": "shotgun", "pellets": 5, "held": "h_shotgun", "drop": "shotgun"},
	"smg": {"cd": .1, "burst": 7, "rest": 1.2, "spread": 8., "speed": 21., "snd": "smg", "pellets": 1, "held": "h_carbine", "drop": ""},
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
		"ways": {"till_smash": "SMASHED THE REGISTER", "till_open": "THE CLERK OPENED THE REGISTER", "code": "TALKED THE CODE OUT OF THEM", "crack": "CRACKED THE SAFE BY EAR", "blast": "BLEW THE SAFE", "carry": "LEFT WITH THE WHOLE SAFE", "power": "CUT THE POWER", "ram": "PARKED IN THE SNACK AISLE", "vent": "IN THROUGH THE RESTROOM VENT", "uniform": "DRESSED FOR THE SHIFT", "phone": "CALLED THE STORE", "micro": "METAL IN THE MICROWAVE", "propane": "PROPANE DOOR", "fire": "PULLED THE FIRE ALARM", "atm": "ROBBED THE ROBOT", "keys": "BORROWED THE KEYS", "tape": "WIPED THE TAPE", "window": "USED THE WINDOW AS A DOOR", "cutwin": "CUT A HOLE IN THE GLASS", "jam": "JAMMED THE PHONES"}},
	"pawn": {"name": "CROWN PAWN", "kind": "PAWN & JEWELS", "stars": 2, "guess": "$12,000+", "par": 150., "brief": ["FRONT DOOR BUZZES FOR POLITE CUSTOMERS ONLY.", "TWO GUARDS. THE CASES ARE ALARMED WHILE THE POWER IS ON.", "VAULT CODE IS IN THE MANAGER'S OFFICE, OR BRING A BANG."],
		"ways": {"buzz": "BUZZED IN LIKE A CUSTOMER", "smash": "SMASH AND GRAB", "quiet_case": "OPENED A CASE QUIETLY", "crown": "TOOK THE CROWN", "vault_code": "WALKED INTO THE VAULT", "vault_blast": "BLEW THE VAULT", "vault_drill": "DRILLED THE VAULT", "power": "CUT THE POWER", "ram": "REVERSE DELIVERY", "vent": "IN THROUGH THE VENT", "uniform": "DRESSED FOR THE SHIFT", "phone": "CALLED THE MANAGER", "propane": "PROPANE DOOR", "fire": "PULLED THE FIRE ALARM", "keys": "BORROWED THE KEYS", "tape": "WIPED THE TAPE", "art": "ART LOVER", "encore": "ENCORE", "amp": "SOUND CHECK", "roller": "OPENED THE LOADING DOOR", "grind": "CUT THE SHUTTER", "cutwin": "CUT A HOLE IN THE GLASS", "jam": "JAMMED THE PHONES"}},
}
const LATER := ["HALVORSEN JEWELS", "THE BLUE ROOM CASINO", "FIRST FEDERAL"]
# name, colour, price, extras for People.look
const COATS := [["SLATE", "3f4a63", 0, {}], ["OXBLOOD", "8a3038", 0, {}], ["MUSTARD", "c98a2c", 0, {}], ["PINE", "3f6b4c", 0, {}], ["VIOLET", "6a4a94", 0, {}], ["BONE", "c8c0ac", 0, {}],
	["HI-VIS", "e8902c", 250, {"hood": false, "pat": "vis", "pants": "39465a"}], ["CHEF", "f0ece4", 300, {"hood": false, "pat": "chef", "hat": "ffffff", "pants": "3a3a48"}], ["TRACKSUIT", "2f9a70", 400, {"hood": false, "sleeve": "f0ece0", "pat": "zip", "pants": "2f9a70"}],
	["HAWAII", "e0629a", 450, {"hood": false, "pat": "dots", "patc": "ffe08a", "pants": "d8c8a0"}], ["JAILBIRD", "f0ece4", 500, {"hood": false, "pat": "bars", "patc": "2a2a36", "pants": "dcd8cc"}], ["LEOPARD", "d8a050", 900, {"pat": "dots", "patc": "5a3420"}],
	["TUXEDO", "1e1e28", 1200, {"hood": false, "pat": "tux", "pants": "1a1a22"}], ["SOLID GOLD", "f0c040", 3000, {"pat": "shine", "patc": "fff6c0", "pants": "c8902c"}]]
# name, colour, price, features for People.mask_front
const MASKS := [["BANDANA", "2c2c3a", 0, {}], ["OWL", "a8743c", 0, {"ears": "7a4c24", "eyes": "f2c14e", "nose": "f2a03c"}], ["SKULL", "e6e2d4", 0, {"teeth": "3a3440"}], ["HOT PINK", "f05a9c", 0, {}], ["FOX", "e07a30", 0, {"ears": "e07a30", "jaw": "f4ece0", "nose": "2a1c18"}],
	["PIG", "f09aa8", 200, {"ears": "e07a8c", "nose": "d8607a"}], ["PANDA", "f4f2ec", 250, {"ears": "22222c", "patch": "22222c", "nose": "22222c"}], ["HOCKEY", "f0ece0", 350, {"marks": "d8303c"}], ["WOLF", "7a8498", 400, {"ears": "5a6274", "jaw": "c8d0dc", "nose": "1c1c24"}],
	["CLOWN", "f6f2ea", 500, {"hair": "4ac86a", "nose": "e83c3c", "teeth": "e83c3c"}], ["PUMPKIN", "f08a2c", 600, {"eyes": "ffe060", "teeth": "ffe060", "stem": "4a8a3c"}], ["VISITOR", "8ae08a", 800, {"bigeyes": "14141c"}], ["GOLD SKULL", "f2c440", 2500, {"teeth": "6a4010", "eyes": "ff5a5a"}]]
const FINISH := [["BLUED", "ffffff", 0], ["OLIVE", "b8d890", 300], ["HOT PINK", "ff8ad0", 600], ["MINT", "8affdc", 600], ["BLOOD", "ff7060", 800], ["GOLD", "ffd04a", 2500]]
const PAINT := [["TAXI", "e0a020", 0], ["NAVY", "3a5fb4", 400], ["HOT PINK", "e0508c", 500], ["MIDNIGHT", "343444", 700], ["MINT", "6fc8a8", 500], ["CREAM", "e8e2d2", 400]]
const CREW := ["6fe0ea", "ff9ad0", "ffd060", "9cf08a"]     # one colour per seat, for names and marks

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
