// District +X runs back along the highway, -Z heads inland.
export function junction(plan, anchor) {
  const gateway = plan.gateway
  const { x, z } = gateway
      ? { x: gateway.center[0], z: gateway.center[1] }
      : plan.junction,
    angle = anchor.angle - (gateway?.bearing ?? Math.PI / 2)
  const c = Math.cos(angle),
    s = Math.sin(angle)
  const local = (p) => ({
    x: x + c * (p.x - anchor.x) - s * (p.z - anchor.z),
    z: z + s * (p.x - anchor.x) + c * (p.z - anchor.z),
    angle: (p.angle || 0) - angle,
  })
  const global = (p) => ({
    x: anchor.x + c * (p.x - x) + s * (p.z - z),
    z: anchor.z - s * (p.x - x) + c * (p.z - z),
    angle: (p.angle || 0) + angle,
  })
  return { local, global, angle, x, z, plan, gateway }
}

// Sample the same alignment the driver uses and reserve its swept footprint
// in district space. No street-name or city-specific mesh corrections.
export function approachLine(link, along) {
  if (!link?.gateway) return []
  const points = []
  for (let d = 0; d <= 740; d += 4) {
    const q = link.local(along(link.plan.station + d * link.gateway.direction))
    points.push(q)
  }
  return points
}
