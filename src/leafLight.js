// Thin foliage transmits a little light when looking toward the sun.
// Use the directional light's actual intensity so the glow dies at night.
export function scatterLeaves(shader) {
  shader.fragmentShader = shader.fragmentShader.replace(
    '#include <lights_fragment_end>',
    `
    #include <lights_fragment_end>
    #if NUM_SUN_LIGHTS > 0
      #define COAST_KEY sunLights[0]
    #elif NUM_DIR_LIGHTS > 0
      #define COAST_KEY directionalLights[0]
    #endif
    #ifdef COAST_KEY
      float rimLeaf = max(0.,dot(normalize(-vViewPosition),COAST_KEY.direction));
      vec3 warmLeaf=diffuseColor.rgb*vec3(1.1,1.,.56);
      reflectedLight.directDiffuse+=warmLeaf*COAST_KEY.color*
        (.018+.13*rimLeaf*rimLeaf*rimLeaf);
      #undef COAST_KEY
    #endif
  `,
  )
}

// For scanned shrubs the roots use local Y and wind is evaluated in the
// world frame. Full and reduced meshes bend with the same phase.
export function swayShrub(material, span, seconds, seaWind) {
  material.onBeforeCompile = (s) => {
    scatterLeaves(s)
    s.uniforms.shrubTime = seconds
    s.uniforms.shrubGale = seaWind
    s.uniforms.shrubSpan = { value: Math.max(0.01, span) }
    s.vertexShader =
      'uniform float shrubTime,shrubGale,shrubSpan; varying float crown;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        `
      #include <begin_vertex>
      crown=clamp(position.y/shrubSpan,0.,1.);
      #ifdef USE_INSTANCING
       float gust=sin(1.36*shrubTime+dot(instanceMatrix[3].xz,vec2(.24,.39))+.915*position.x);
       float sway=crown*crown*(1.+2.14*shrubGale)*gust*.036*shrubSpan;
       // Counter-rotate the wind relative to each plant's local heading.
       transformed.x+=dot(normalize(instanceMatrix[0].xz),vec2(sway,.46*sway));
       transformed.z+=dot(normalize(instanceMatrix[2].xz),vec2(sway,.46*sway));
      #endif
    `,
      )
    s.fragmentShader =
      'varying float crown;\n' +
      s.fragmentShader.replace(
        '#include <color_fragment>',
        `
      #include <color_fragment>
      diffuseColor.rgb*=mix(vec3(.52,.56,.58),vec3(1.23,1.16,1.04),sqrt(crown));
    `,
      )
  }
}
