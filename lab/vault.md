# Guardrails and vehicle roofs

Walk or run toward a steel beam or the side of a stopped car and press **Space**. Keep moving to clear the obstacle. Release movement above a car to land on the roof. Walk off the edge or jump again. The keyboard guide includes the controls. Entry, manual saves and Autopilot require feet on the ground. Automatic saves defer while airborne or on a vehicle.

The approach probe uses the intended walking direction even against a solid. An ordinary jump keeps its original launch velocity. Near an obstacle, the simulation assists takeoff to leave 34 cm of extra height at the apex, with stronger in-air braking. This favors freedom over athletic realism. The steel beam can be crossed where there is terrain on both sides. Protected bridge spans retain their hard limits.

The vehicle renderer samples the neutral chassis once, before world placement or mesh reduction. A 10 cm longitudinal profile records highest vertices above the wheel line. These samples drive a continuous upper surface with an estimated crown and walkable half width. Positive Y is up and negative Z is forward. Fleet instances share the same profiles. The district spatial index follows each displaced parking bay. NPC drivers brake and hold for a pedestrian in contact. This supports standing on stopped vehicles. Moving stunts, animated glass or roof-panel deformation and precise ankle contact on tilted bodies remain approximate. No additional meshes or textures are loaded.

A glancing impact projects travel along the road tangent and eases steering away from the beam. When the other driver cannot be pushed away, the manual drive checks for a short, clear sideways escape. Neither response overrides blocked terrain or bypasses the hard stop for a fully enclosed space.

Run `node lab/vault.mjs` for forward and reverse contact, a moved parking bay and the simulated route and district. The browser test uses a fixed 60 Hz frame clock. The route checks a walking vault, a running vault, a stationary SUV, and a W-beam near station 15502. The district checks a courtyard car. Run `node lab/opening.mjs` for existing spatial displacement and parking checks.
