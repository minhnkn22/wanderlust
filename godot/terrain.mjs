// Adapt the browser's dry, unmapped material. The GLBs carry normals and
// signed road distance, but omit the crop, cover, park and ortho attributes.
export function terrainRelief(section) {
  const relief = (start, end) => start + section('terrainRelief', start, end)
  const landscape = (start, end) => start + section('environment', start, end)
  return (
    [
      relief('vec3 slopes=', 'float d='),
      relief('vec3 variation='),
      landscape('vec3 hills=', 'vec3 photo='),
      'hills=mappedHills(hills,terrainP.xz,groundDx.xz,groundDy.xz,district.x,d,sage,granite);',
      landscape('hills*=', 'vec2 sandUV='),
      landscape('float edge=abs(district.x)', 'land=mix(land,strand'),
      relief('float rightOfWay=', '// On bare-earth'),
      relief('float hollow=', '// Filter field rows'),
      relief('float breeze=', '// Dry sand:'),
      relief('float localHeight=', 'vec2 duneGradient='),
    ]
      .map((block) => block.trim())
      .join('\n  ')
      .replaceAll('texture2D(stoneTex,', 'stoneScan(')
      .replaceAll('texture2D(brushTex,', 'brushScan(')
      .replace('1.e-9', '1.0e-9')
      // Reversed smoothstep edges are undefined in GLSL.
      .replace(
        'smoothstep(.46,.24,vergeNoise)',
        '(1.-smoothstep(.24,.46,vergeNoise))',
      )
  )
}
