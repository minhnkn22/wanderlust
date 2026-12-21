# Pier contact and lighting controls

The walking controller shares a 0.63 m centre clearance with registered residents. A walker changes course around a stationary player. Movement away from existing overlap remains possible. Player release damping is separate from airborne inertia, with a short transition to the standing clip. A camera-only height filter follows the smoothed foot instead of subtracting its step offset, and ignores a low guardrail above its top. No camera smoothing is applied to a flight or a car.

While moving into a parked player car or the roadside guardrail, Space checks for a supported landing along the direction of travel. The controller borrows the assisted obstacle concept from src/leap.js. It follows a gravity arc with a timed horizontal crossing and uses the vehicle profile height, not triangle-level contact. Walk on the central roof, then face an open side and move plus Space to get down. A save during traversal stores the last safe support. Roof saves infer support on load using the local car position. Normal jumps, driving and the home stay separate.

Limits include the assisted arc rather than a hand-planted vault, approximation of the roof, and no mounting moving traffic, arbitrary props, or jumping through outer pier railings into deep water. The path checks traffic at launch, not predictive motion. The previous performance and art issues remain open.

O opens the lighting panel. Drag time to hold it and use the switch to resume. Comma and period step by one minute or 15 with Shift. L keeps its seven presets and V toggles rain. Time and weather use existing trip fields. The hold switch is session-only.
