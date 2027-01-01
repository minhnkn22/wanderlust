# Land Rover Defender 110 Station Wagon

With roof rack, bull bar, a spare wheel and a cream roof over any body colour. For the road and the kerb. It has no cabin, and its glass is dark.

```gdscript
car.open("res://assets/cars/defender_110", {"throws": false, "pigment": "#46523f"})     # vehicles/car.gd
```

`streets/ride.gd` and `Fleet.beside()` find it by themselves once it lies beside the player's car. `sheet.json` holds the colours it is seen in (`paints`)
and how often it is met (`share`).

- **Real:** the published wheelbase sets the scale, and length, width and height are within 5 % of 4.6 x 1.791 x 2.032 m.
- **By its author's eye:** all shapes. The author's mistakes are still in it.
- Made by `tools/vehicles/adopt.py`. Credit is a condition of its licence: see `CREDITS.md`.

## Wheel alignment and clearance

The adopted front tyres sat about 5 mm above the road. Both axles now use the 384.4 mm radius measured on the tread. Splitting the coarse tyre facets keeps the contact height steady as the wheels turn.

The front liners and inner metal returns now clear the turning tread. All four wheel openings have dark backings against the inside of the flares. Each strip follows the lip positions in the recipe, given as distance from the axle, half-width and height above the road in metres.

The side windows had gaps at the edges and a diamond-shaped hole in the left front pane. Each new piece fills the difference between the existing glass and the window opening, leaving one thickness of glass. Small returns behind the header and front pillar close the view over the glazing. The original panels and window triangles stay in place.

The right headlamp and lower lamp showed the inside of their covers to the road.
Both now face outwards like the left pair. The change leaves every glass vertex
and all of the light sources in their original positions.

For the far mesh the silhouette grid uses 18 mm cells to keep the fine trim within the triangle budget.
These clearances are estimates for the game. The rolling radius comes from the model. The published wheelbase sets its scale.

Both shallow number plate seats follow the original trim. The front plate moves 2 mm inwards and the rear one 3 mm. Both offsets were measured on the adopted model.

After `adopt.py`, align a copy of the attributed asset and rebuild its distance meshes from the engine root.

```sh
python3 -m tools.vehicles.special_rolling assets/cars/defender_110 --out ~/review/defender_110
python3 -m tools.vehicles.arches ~/review/defender_110 --lock .60
```

The destination must be new. Once the wheels, housings and travel match the recipe, repeating the fit keeps the body and sheet byte for byte. The two distance meshes are regenerated on every run. After thinning them, the builder matches each tyre’s resting height to the full model so the wheels keep touching the road when detail changes.
