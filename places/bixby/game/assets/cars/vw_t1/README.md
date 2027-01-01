# Volkswagen Type 2 T1 bus, 1960s

White above, any colour below. For the road and the kerb. It has no cabin, and its glass is dark.

```gdscript
car.open("res://assets/cars/vw_t1", {"throws": false, "pigment": "#2f8f96"})     # vehicles/car.gd
```

`streets/ride.gd` and `Fleet.beside()` find it by themselves once it lies beside the player's car. `sheet.json` holds the colours it is seen in (`paints`)
and how often it is met (`share`).

- **Real:** the published wheelbase sets the scale, and length, width and height are within 5 % of 4.28 x 1.72 x 1.94 m.
- **By its author's eye:** all shapes. The author's mistakes are still in it.
- Made by `tools/vehicles/adopt.py`. Credit is a condition of its licence: see `CREDITS.md`.

## Wheel alignment and clearance

The adopted wheels pointed inward by about 3 degrees. The whitewalls and hubs follow the corrected tyre axes. The coarse tread facets are subdivided to keep the contact height steady as the wheels turn.

The front housings share the paint finish. Their inner walls move towards the centreline and the underside of the return lifts up to 4 mm, tapering to zero before the lip. The body has 22 mm of travel at the wheels.
These clearances are estimates for the game. The rolling radius comes from the model. The published wheelbase sets its scale.

The dark front carrier is an estimate fitted to the depth of the recess. The rear seat moves 3 mm inwards to meet the existing panel, measured on this model.

After `adopt.py`, align a copy of the attributed asset and rebuild its distance meshes from the engine root.

```sh
python3 -m tools.vehicles.special_rolling assets/cars/vw_t1 --out ~/review/vw_t1
python3 -m tools.vehicles.arches ~/review/vw_t1 --lock .60
```

The destination must be new. Once the wheels, housings and travel match the recipe, repeating the fit keeps the body and sheet byte for byte. The two distance meshes are regenerated on every run. After thinning them, the builder matches each tyre’s resting height to the full model so the wheels keep touching the road when detail changes.
