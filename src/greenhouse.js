// The exterior shares the cockpit's seat profiles, but omits hidden cushions,
// individual stitches and powered controls. Batch these with the car shell.
import { sportSeat } from './seat'
import { driverSeat } from './cabinSystems.js'

export function seating({ mat, box, mesh, curve, rim, trim, cabin }) {
  const leather = mat(0xb3afa8, 0, 0.59)
  const panel = mat(0x93908c, 0, 0.72)
  const thread = mat(0x675f56, 0, 0.77)
  for (const side of [-1, 1]) {
    const x = side * 0.392,
      // The driver's seat is set forward on its rails.
      slide = side === Math.sign(driverSeat.eye[0]) ? driverSeat.slide : 0
    box(trim, x, 0.391, 0.149 - slide, 0.55, 0.139, 0.552, 0.064, cabin)
    box(
      leather,
      x,
      0.473,
      0.128 - slide,
      0.534,
      0.104,
      0.489,
      0.049,
      cabin,
    ).rotation.x = 0.061
    box(panel, x, 0.517, 0.112 - slide, 0.324, 0.029, 0.406, 0.014, cabin).rotation.x =
      0.062
    for (const s of [-1, 1]) {
      box(
        leather,
        x + s * 0.213,
        0.518,
        0.132 - slide,
        0.121,
        0.117,
        0.45,
        0.056,
        cabin,
      ).rotation.x = 0.095
      box(trim, x + s * 0.173, 0.34, 0.105, 0.032, 0.041, 0.616, 0.009, cabin)
    }
    box(rim, side * 0.673, 0.408, 0.044 - slide, 0.019, 0.02, 0.079, 0.009, cabin)
    box(
      rim,
      side * 0.674,
      0.415,
      0.123 - slide,
      0.015,
      0.046,
      0.021,
      0.007,
      cabin,
    ).rotation.x = 0.26
    box(trim, side * 0.717, 0.885, 0.327, 0.042, 0.609, 0.04, 0.015, cabin)
    box(trim, side * 0.708, 1.346, 0.313, 0.061, 0.118, 0.043, 0.015, cabin)
    box(rim, side * 0.701, 1.276, 0.309, 0.061, 0.019, 0.024, 0.008, cabin)
    sportSeat(x, 0.463 - slide, {
      seats: leather,
      insert: panel,
      trim,
      group: cabin,
      item: mesh,
      metal: rim,
      pipe: (m, r, ...pts) => curve(pts, m, r, cabin),
      stitchAlong: () => {},
      stitch: thread,
    })
    box(
      leather,
      side * 0.5,
      1.097,
      1.355,
      0.572,
      0.33,
      0.16,
      0.062,
      cabin,
    ).rotation.x = 0.22
    box(
      leather,
      side * 0.5,
      1.311,
      1.4,
      0.314,
      0.223,
      0.159,
      0.062,
      cabin,
    ).rotation.x = 0.21
    box(trim, side * 0.5, 1.213, 1.363, 0.284, 0.024, 0.104, 0.007, cabin)
    box(
      trim,
      side * 0.752,
      1.107,
      0.57,
      0.048,
      0.36,
      0.037,
      0.012,
      cabin,
    ).rotation.x = 0.11
  }
  box(trim, 0, 1.105, 1.739, 1.597, 0.073, 0.65, 0.022, cabin)
  box(leather, 0, 1.1, 1.355, 0.5, 0.311, 0.151, 0.03, cabin).rotation.x = 0.22
  box(leather, 0, 1.247, 1.327, 0.28, 0.132, 0.132, 0.036, cabin)
  box(trim, 0, 0.493, 0.043, 0.258, 0.182, 0.671, 0.049, cabin)
  box(panel, 0, 0.606, 0.261, 0.26, 0.085, 0.41, 0.042, cabin)
  box(trim, 0, 0.615, -0.33, 0.284, 0.061, 0.364, 0.024, cabin).rotation.x =
    0.27
  box(trim, 0, 0.878, -0.594, 1.601, 0.168, 0.217, 0.034, cabin)
  box(trim, 0, 0.685, 1.296, 1.408, 0.42, 0.209, 0.06, cabin)
  box(leather, 0, 0.498, 1.036, 1.406, 0.147, 0.512, 0.068, cabin)
  // Sensor pod and rear view mirror behind the front frit.
  box(trim, 0, 1.481, -0.563, 0.211, 0.061, 0.257, 0.026, cabin).rotation.x =
    -0.44
  box(trim, 0, 1.389, -0.485, 0.274, 0.087, 0.045, 0.022, cabin)
  box(trim, 0, 1.432, -0.52, 0.032, 0.115, 0.029, 0.007, cabin).rotation.x =
    -0.45
}

// Solar control coating. Keep the driver visible behind the windshield,
// deep privacy tint on the rear panes and a black ceramic edge under the roof.
export function solarGlass(shader, opening, side) {
  shader.uniforms.opening = opening
  shader.fragmentShader =
    'uniform float opening;\n' +
    shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
    vec3 p = shellXYZ;
    float sidePane = ${side ? '1.' : '0.'};
    float q = sidePane>.5 ? p.z-.285 : p.z+.366;
    float aft = smoothstep(-.026,.026,q);
    float frit = sidePane>.5 ? 1.-smoothstep(.012,.055,abs(q)) :
         max(1.-smoothstep(.035,.072,abs(q)),smoothstep(.924,.946,abs(p.x)/.8));
    float roof = sidePane>.5 ? 0. : aft*(1.-smoothstep(1.236,1.263,p.z));
    if(sidePane<.5){
       frit=max(frit,1.-smoothstep(.024,.052,abs(p.z-1.25)));
       frit=max(frit,1.-smoothstep(-1.31,-1.24,p.z));
    }
    float rim = 0.;
    if(sidePane>.5 && p.x<0. && q<0.){
       float edge=1.675-opening*.722-.045*p.z;
       if(p.y>edge && p.z>-1.085)discard;
       rim=smoothstep(edge-.006,edge-.002,p.y);
    }
    float alpha = mix(.462,.858,aft)+.135*roof;
    float glint=dot(outgoingLight,vec3(.25,.64,.11));
    alpha=clamp(alpha+.32*grazing+.42*glint+.19*bead,.12,1.);
    diffuseColor.a = mix(alpha,1.,frit);
    outgoingLight=mix(outgoingLight*(1.31-.48*aft),vec3(.009,.012,.014)+outgoingLight*.33,frit);
    outgoingLight+=rim*vec3(.11,.155,.154);
    #include <opaque_fragment>`,
    )
}
