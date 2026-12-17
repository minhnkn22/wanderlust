import * as T from 'three'
const mat = new T.MeshBasicMaterial({ color: new T.Color(3.8, 1.21, 0.011) })
const lamp = new T.BoxGeometry(0.234, 0.062, 0.045)
export function indicators(root, type, baked) {
  // Street cars merge the body scale into their geometry.
  const scale =
    baked === 1
      ? [1.025, 1.12, 1.07]
      : baked === 2
        ? [0.92, 1, 0.87]
        : [1, 1, 1]
  const pair = [-1, 1].map((side) => {
    const wing = new T.Group()
    for (const s of [1, -1]) {
      const light = new T.Mesh(lamp, mat)
      light.position.set(
        side * 0.726,
        s > 0 ? (type === 3 ? 0.994 : 0.829) : 0.666,
        s * (type === 3 ? 2.36 : 2.259),
      )
      if (type === 3) {
        light.position.set(
          side * 0.699,
          s > 0 ? 0.946 : 0.608,
          s > 0 ? 2.387 : -2.397,
        )
        light.scale.set(0.9, 0.39, 0.72)
        light.rotation.y = side * s * 0.34
      }
      light.position.multiply(new T.Vector3(...scale))
      if (baked === 1) light.position.y += 0.1
      wing.add(light)
    }
    wing.visible = false
    root.add(wing)
    return wing
  })
  return (direction, t) => {
    for (let i = 0; i < 2; i++)
      pair[i].visible =
        t % 0.78 < 0.425 && (direction === 2 || direction === i * 2 - 1)
  }
}
