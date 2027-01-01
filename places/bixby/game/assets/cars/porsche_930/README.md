# Porsche 911 Turbo (930), 1975

The one with the wide arches and the whale tail. For the road and the kerb. It has no cabin, and its glass is dark.

```gdscript
car.open("res://assets/cars/porsche_930", {"throws": false, "pigment": "#9d140e"})     # vehicles/car.gd
```

`streets/ride.gd` and `Fleet.beside()` find it by themselves once it lies beside the player's car. `sheet.json` holds the colours it is seen in (`paints`)
and how often it is met (`share`).

- **Real:** the published wheelbase sets the scale, and length, width and height are within 5 % of 4.291 x 1.775 x 1.311 m.
- **By its author's eye:** all shapes. The author's mistakes are still in it.
- Made by `tools/vehicles/adopt.py`. Credit is a condition of its licence: see `CREDITS.md`.

## Wheel alignment and clearance

The front wheels were drawn turned about 18.5 degrees. They now face forward before the game steers them. Both contact patches sit at the same station on their axle.

The dark inner faces of both front wheel housings move towards the centreline so the turned tyres clear them.
These clearances are estimates for the game. The rolling radius comes from the model. The published wheelbase sets its scale.

The front plate moves down 11 mm so its taller replacement clears the paint above the recess. This offset was measured on the adopted model. The two dark carriers are estimates fitted to the depth of the recesses.

After `adopt.py`, align a copy of the attributed asset and rebuild its distance meshes from the engine root.

```sh
python3 -m tools.vehicles.special_rolling assets/cars/porsche_930 --out ~/review/porsche_930
python3 -m tools.vehicles.arches ~/review/porsche_930 --lock .60
```

The destination must be new. Once the wheels, housings and travel match the recipe, repeating the fit keeps the body and sheet byte for byte. The two distance meshes are regenerated on every run. After thinning them, the builder matches each tyre’s resting height to the full model so the wheels keep touching the road when detail changes.
