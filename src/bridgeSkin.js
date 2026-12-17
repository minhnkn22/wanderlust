import * as T from 'three'
import { swatch } from './textiles'
import { wet } from './weather'

let concrete
// Reuse the game concrete scan for fine pores. UVs are face-local metres,
// measured in the authored frame before the road bends the structure.
export function concreteFinish() {
  if (concrete) return concrete
  concrete = new T.MeshStandardMaterial({
    ...swatch('stone'),
    side: T.DoubleSide,
    vertexColors: true,
    roughness: 0.87,
    normalScale: new T.Vector2(0.33, 0.33),
  })
  concrete.onBeforeCompile = (shader) => {
    shader.uniforms.archRain = wet
    shader.fragmentShader =
      'uniform float archRain;\n' +
      shader.fragmentShader
        .replace(
          '#include <map_fragment>',
          /* glsl */ `
        vec2 wall=vMapUv;
        vec2 grain=wall*.31;
        vec3 pores=texture2D(map,grain).rgb;
        float archPores=dot(pores,vec3(1.72,3.62,1.16));
        float archTone=texture2D(map,wall*.089+vec2(.17,.42)).g;
        float streak=texture2D(map,wall*vec2(.71,.019)).r;
        float dust=texture2D(map,wall*vec2(.26,.032)+.21).r;
        // Horizontal lift lines, narrower vertical formwork joints and
        // dark runoff accumulating beneath each change of pour.
        vec2 course=wall/vec2(1.21,2.37);
        vec2 dd=max(fwidth(course),vec2(.001));
        vec2 gap=abs(fract(course+.5)-.5);
        vec2 joint=(1.-smoothstep(vec2(.001),dd+.007,gap))*min(vec2(1.),vec2(.014)/dd);
        float grime=clamp(.98-(streak+.66*dust)*2.36,0.,.78);
        float stain=grime*(.25+.54*exp(-gap.y*15.));
        float archLight=clamp(.70+archPores*.22+archTone*.40,.55,1.27);
        archLight*=1.-joint.x*.20-joint.y*.33;
        diffuseColor.rgb*=archLight*mix(vec3(1.),vec3(.45,.52,.50),stain);
      `,
        )
        .replace(
          '#include <roughnessmap_fragment>',
          /* glsl */ `
        #include <roughnessmap_fragment>
        roughnessFactor=mix(roughnessFactor,.48,archRain);
        diffuseColor.rgb*=1.-.21*archRain;
      `,
        )
  }
  return concrete
}
