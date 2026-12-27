# A café at work

Seven sounds from nine recordings, CC0, for `audio/place_sound.gd`: `murmur` and `murmur_more`, a small and a larger group talking in a room, and `full_house`, eighty people at a meal, 12 to 14 seconds each, that go round without a seam; the steam wand; the grinder; table silver and plates set down.

```gdscript
var bank := Bank.open("res://assets/sounds/cafe/sounds.json", "res://assets/sounds/cafe/sounds.bin")
here.setup(bank, voices, [
	{"clip": "murmur", "at": "court", "level": 52, "reach": 16},
	{"clip": "steam", "at": "machine", "level": 66, "reach": 14, "every": [35, 90], "inside": true},
], where)
```

At 1 m, dB(A): talk of a few people 50 to 55, a steam wand 65 to 72, an electric coffee grinder 70 to 76, a plate on a table 60 to 66. These are what such things usually measure, not what these recordings were made at.

`recipe.json` names every recording, the seconds used and the treatment, and `python3 tools/sound_bank.py` packs it. Voices are cut off above 4.5 to 5 kHz, so that they stay a murmur. The stretches were chosen for being even: a laugh that comes back every 12 seconds would give the loop away. Chosen by title, description, level and spectrum. Nobody has judged it by ear.
