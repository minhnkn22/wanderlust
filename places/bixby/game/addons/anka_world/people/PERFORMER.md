# Somebody at arm's length

`performer.gd` draws a person who holds up at a metre and a half: a pictured face that blinks, looks at things and speaks, hair of single strips, clothes of woven
cloth, hands. Forward+ and Compatibility, so also a browser. No head comes with the engine, and none may be added to this repository: whose face it is, is for the game's owner to answer.

```gdscript
const Performer := preload("res://addons/anka_world/people/performer.gd")
var plan := {"who": "somebody", "wears": "m_shirt", "moves": "typing", "dyes": {"top": Color("56636b")}, "stuffs": {"top": "fleece", "legs": "denim"}}
var held = await Performer.prepare(folder, plan)     # one large file in a frame. Keep it until open() is done
var host := Performer.new()
add_child(host)
if not host.open(folder, plan): host.queue_free()    # a file is missing: keep whoever stood there before
host.step(delta)                                     # every drawn frame
host.look(camera.global_position)                    # eyes first, then the head. null ends it
host.speaking = 1.0                                  # syllables of no language
```

| For | Use |
| --- | --- |
| passers-by, drivers, guests from three metres on | `standing.gd`, `seated.gd`: one draw each |
| whoever one talks to, and those at the next table | `performer.gd` |
| the player | `player.gd`, and over it `player_close.gd` |

`folders()` says which folders somebody needs, each to be fetched alone, so that nobody's clothes are fetched twice. `dye()`, `hair_as()` and `tint()` give other colours. A tint is reckoned from the skin that somebody has.
`stands_in(sky, lamp)` and `lit()` put them in baked light without a lamp. `shadows(on, locks)`: leave the locks out of the sun's shadow wherever nobody looks at the shadow of a head.

## As the player

`player_close.gd` lays a performer over the skeleton of `player.gd`, which goes on doing all the work: steps, hands on the wheel, chairs, doors.

```gdscript
var you := preload("res://addons/anka_world/people/player_close.gd").new()
you.open("res://assets/people/players/pf")      # as before, and all there is without packs
you.become(folder, {"who": "somebody", "wears": "f_jacket"})
you.be_plain()                                   # the figure of player.gd again
```

## How it works

- The recorded bones are one small picture, and the graphics card bends the mesh. There is no skeleton in the scene, unless `follow(skeleton)` gives one.
- The face moves by shapes, also in a picture: 18,000 points, of which 10,000 move. The bytes stay below 1.2 MB a head.
- Hair is at most 36,000 triangles of strips, then 8,000 to 18,000, then 2,000 to 6,000. Body and head have four levels.
- Skin, hair and cloth follow the models in the [README](README.md), written for one pass and both renderers. Cloth is a small woven tile in metres, a light and dark of the folds, and a colour.

## Cost

M2, Compatibility, 1080p, one person: 1.8 ms at 1.5 m, 0.7 ms at 4 m, 0.3 ms at 12 m. Script 0.03 ms. A head with its hair and pictures is 1.2 to 1.3 MB, an outfit 0.3 to 0.5 MB, which others can wear too, and a recording 0.1 to 0.9 MB.

## Making one

[tools/people](../../../tools/people/README.md#somebody-at-arms-length) says how. Then `godot --headless --script tests/anka_performer.gd -- FOLDER` checks all of it on
people made of balls, whom `tools/people/made_up.gd` writes.

Limits: lips move with syllables and not with words. Hair does not swing. Cloth does not fold anew. Two people with the same clothes have the same folds. Heads are fitted to one female and one male body.
