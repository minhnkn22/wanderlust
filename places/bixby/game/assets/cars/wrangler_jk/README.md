# Jeep Wrangler JK, two doors, 2010s

Off-road tyres and a black hard top, without the spare wheel on its tail. For the road and the kerb. It has no cabin, and its glass is dark.

```gdscript
car.open("res://assets/cars/wrangler_jk", {"throws": false, "pigment": "#e4e5e3"})     # vehicles/car.gd
```

`streets/ride.gd` and `Fleet.beside()` find it by themselves once it lies beside the player's car. `sheet.json` holds the colours it is seen in (`paints`)
and how often it is met (`share`).

- **Real:** the published wheelbase sets the scale, and length, width and height are within 5 % of 4.173 x 1.872 x 1.801 m.
- **By its author's eye:** all shapes. The author's mistakes are still in it.
- Made by `tools/vehicles/adopt.py`. Credit is a condition of its licence: see `CREDITS.md`.

## Wheel alignment and clearance

The adopted wheels were offset sideways by up to 6 mm and the two sides of each axle did not line up. The wheels now sit symmetrically about the centre plane and align on each axle.

The inner walls move towards the centreline at both axles to clear the tread. For the far mesh the silhouette grid uses 15 mm cells to bring the detailed underbody within the triangle budget.
These clearances are estimates for the game. The rolling radius comes from the model. The published wheelbase sets its scale.

The front plate has a dark carrier fitted to the 46 mm central gap at the bumper. The rear seat moves 3 mm inwards to meet the existing trim. The gap and shift were measured on the model. The carrier is an estimate.

The red border of each rear combination light is about 6 mm wide. A traffic mesh can lose that strip or spread it over the adjacent panel. Each distance copy reserves 44 triangles per light, including the dark case. Eight points carry the border around the corners so it crosses more pixel centres in a rear view. Its luminous area and outer spans come from the full model. The 75 mm case depth and 24 mm allowance in front of the original light are estimates to clear the coarser shell. The close lights keep their original shapes.

After `adopt.py`, align a copy of the attributed asset and rebuild its distance meshes from the engine root.

```sh
python3 -m tools.vehicles.special_rolling assets/cars/wrangler_jk --out ~/review/wrangler_jk
python3 -m tools.vehicles.arches ~/review/wrangler_jk --lock .60
```

The destination must be new. Once the wheels, housings and travel match the recipe, repeating the fit keeps the body and sheet byte for byte. The two distance meshes are regenerated on every run. After thinning them, the builder matches each tyre’s resting height to the full model so the wheels keep touching the road when detail changes.
