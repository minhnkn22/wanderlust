# Volvo S90 Recharge, 2021

A long, quiet saloon of the 2020s. For the road and the kerb. It has no cabin, and its glass is dark.

```gdscript
car.open("res://assets/cars/volvo_s90", {"throws": false, "pigment": "#c9cbcc"})     # vehicles/car.gd
```

`streets/ride.gd` and `Fleet.beside()` find it by themselves once it lies beside the player's car. `sheet.json` holds the colours it is seen in (`paints`)
and how often it is met (`share`).

- **Real:** the published wheelbase sets the scale, and length, width and height are within 5 % of 4.963 x 1.89 x 1.443 m.
- **By its author's eye:** all shapes. The author's mistakes are still in it.
- Made by `tools/vehicles/adopt.py`. Credit is a condition of its licence: see `CREDITS.md`.

## Wheel alignment and clearance

The front left wheel sat about 3 mm higher than its partner. The hubs and wheels now share their axle stations and a 359.5 mm rolling radius.

The inner walls clear the turning front tyres. The underside of the trim over both axles rises towards the tread opening and blends back into the original lip. The body has 20 mm of travel at the wheels.
These clearances are estimates for the game. The rolling radius comes from the model. The published wheelbase sets its scale.

Dark carriers reach across the recesses behind both plates. Their depths come from the model. Their section and edge rounding are estimates.

The four rear lamp covers showed the inside of the glass towards the road. This gave
them the dim reflection meant for the inside of a cabin. The refit reverses their
triangle order and normals together, keeping every vertex in place. It checks
each cover with rays 2 mm apart from behind the car. The front lamps are unchanged.

After `adopt.py`, align a copy of the attributed asset and rebuild its distance meshes from the engine root.

```sh
python3 -m tools.vehicles.special_rolling assets/cars/volvo_s90 --out ~/review/volvo_s90
python3 -m tools.vehicles.arches ~/review/volvo_s90 --lock .60
```

The destination must be new. Once the wheels, housings and travel match the recipe, repeating the fit keeps the body and sheet byte for byte. The two distance meshes are regenerated on every run. After thinning them, the builder matches each tyre’s resting height to the full model so the wheels keep touching the road when detail changes.
