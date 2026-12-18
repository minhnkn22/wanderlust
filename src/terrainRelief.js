// The class IDs follow the cover atlas baked in geodata/edges.py. Components
// interpolate independently. A field next to sand must not create a strip of
// concrete as interpolating a single numeric label would.
export function coverWeights(out, survey, label) {
  const moist =
    label === 1 || label === 10
      ? 1
      : label === 11
        ? 0.52
        : label === 2
          ? 0.23
          : label === 5 || label === 6
            ? -1
            : 0
  const exposed = label === 7 ? 1 : label === 9 ? -1 : 0
  out.push(survey, label === 4 ? 1 : 0, moist, exposed)
}

// Existing CC0 scans, no additional samplers. In the fragment stage recover a
// 512 m moving grid from the close-to-zero offset interpolated across a tile.
// Integral cycles per grid keep the material phase when the origin changes.
export const terrainBase = /* glsl */ `
  vec3 fineGrid = (eyeOffset + mod(cameraPosition,512.)) / 512.;
  vec2 fineXZ=fineGrid.xz;
  vec3 groundDx=dFdx(eyeOffset), groundDy=dFdy(eyeOffset);
  vec3 faceAxis=normalize(cross(groundDx,groundDy));
  vec3 slopeAxis=inverseTransformDirection(vNormal,viewMatrix);
  vec3 slopes=abs(slopeAxis);
  float grade=clamp(slopes.y,0.,1.);
  float d=length(vViewPosition);
  float scanWeight=max(0.,-terrainClass.x);
  float crop=terrainClass.x<0.?0.:terrainClass.y;
  float greenBelt=max(0.,terrainClass.z);
  float development=max(0.,-terrainClass.z);
  float openRock=max(0.,-terrainClass.w);
  float mappedSand=terrainClass.x<0.?0.:max(0.,terrainClass.w);
  vec3 variation=texture2D(groundTex,mat2(4.,1.,-1.,4.)*fineXZ).rgb;
  vec3 gravel=texture2D(groundTex,mat2(89.,21.,-21.,89.)*fineXZ).rgb*vec3(1.2,1.05,.93);

  // Triplanar rock. Project on all three principal axes, so an opposite
  // headland or a north-facing cut has the same texel density as a south bend.
  vec3 planes=slopes*slopes;
  planes*=planes;
  planes/=max(.001,planes.x+planes.y+planes.z);
  vec2 tilt=fineGrid.y*vec2(4.,-3.);
  vec3 granite=texture2D(stoneTex,mat2(22.,5.,-5.,22.)*fineXZ+tilt).rgb*planes.y;
  granite+=texture2D(stoneTex,mat2(14.,-2.,5.,23.)*fineGrid.zy).rgb*planes.x;
  granite+=texture2D(stoneTex,mat2(17.,3.,-4.,26.)*fineGrid.xy).rgb*planes.z;
  vec3 sage=texture2D(brushTex,mat2(23.,-9.,9.,23.)*fineXZ+tilt).rgb*vec3(1.25,1.,.85);
  float brushShade=smoothstep(.036,.122,texture2D(brushTex,mat2(6.,3.,-3.,6.)*fineXZ+tilt).g);
  float crust=clamp(.63*granite.r+1.89*granite.g+.84*granite.b,.03,1.);
  vec3 mountain=mix(granite*1.45,sage*1.6,smoothstep(.62,.96,grade));
`

// A dry bed can have pockets of cover. Preserve mapped colour as a low
// frequency guide and move the sub-texel edge with the detail scans.
export const terrainTone = /* glsl */ `
  if(scanWeight>0.) edge=max(edge,terrainClass.w*38.);
  float innerShore=smoothstep(13.,25.,-district.x)*(1.-abs(terrainClass.x))*smoothstep(-.5,0.,district.y);
  float beachZone=mix(max(innerShore,mappedSand),1.-smoothstep(11.,27.,coastal.x),coastal.z);
  float sandWeight=beachZone*smoothstep(.84,.985,grade);
  float rightOfWay=smoothstep(10.,20.,edge);
  float wild=rightOfWay*(1.-development)*(1.-.86*crop)*(1.-sandWeight);
  float strata=dot(fineGrid,vec3(21.,249.,-34.))*6.2831853;
  float foldAngle=6.2831853*dot(fineGrid,vec3(3.,5.,-7.));
  float warp=sin(foldAngle)+.45*cos(dot(fineGrid,vec3(11.,6.,15.))*6.2831853);
  // Fold the beds along the cliff. Fractures follow a second set
  // of inclined planes, with no axis-aligned striping on tall cuts.
  float fault=dot(fineGrid,vec3(45.,17.,-39.))*6.2831853;
  float cleft=sin(fault+warp+6.2*variation.r+2.2*crust);
  float notch=sin(strata+warp*4.14+2.32*cleft+8.3*variation.g+2.93*crust);
  float seam=smoothstep(.52,.99,cleft)*(1.-smoothstep(.57,2.46,fwidth(fault)));
  float layer=(smoothstep(.29,.93,notch)-.28)*(1.-smoothstep(.74,3.45,fwidth(strata)));
  float talusWindow=clamp(.18*(brushShade-.5)+.22*(variation.g-.15)+.17*(crust-.46),-.15,.2);
  float rockBand=max(openRock, smoothstep(.085,.385,1.-grade+talusWindow-.077*greenBelt));
  float exposedRock=rockBand*wild;
  float sunlightFace=clamp(.5+dot(slopeAxis,vec3(.28,0.,.41)),0.,1.);
  vec3 bedrock=mix(vec3(.256,.230,.194),vec3(.326,.251,.176),sunlightFace);
  bedrock*=mix(vec3(.88,.90,.93),vec3(.70,.77,.80),greenBelt);
  bedrock*=clamp(.376+1.37*crust+.11*layer+.078*warp+1.33*(variation.g-.145),.18,1.84);
  // Blue-grey weathered shadows under ledges, warm broken sandstone in sun.
  bedrock=mix(bedrock,land,clamp(.25+.11*greenBelt+.115*smoothstep(66.,181.,d),0.,.52));
  float woody=smoothstep(.1,.90,brushShade+.19*greenBelt+.24*(grade-.9)-.39*crust);
  float scrubCover=wild*(1.-rockBand)*(.24+.29*greenBelt);
  vec3 drySoil=mix(vec3(.252,.171,.091),vec3(.087,.102,.052),greenBelt);
  vec3 brushTone=mix(drySoil,vec3(.039,.062,.031),woody);
  brushTone*=clamp(.43+4.2*sage.g+1.6*variation.g,.35,1.77);
  land=mix(land,brushTone,scrubCover);
  // Resolve dark, clustered islands of chaparral across bluffs beyond the
  // instanced plants. Keep bare rock on scarps and the surveyed crop edges.
  float bluffCover=smoothstep(.665,.88,grade)*(1.-smoothstep(.96,1.,grade));
  float patches=smoothstep(.19,.63,brushShade+.19*greenBelt-.64*variation.g);
  float chaparral=bluffCover*wild*patches*(1.-openRock)*smoothstep(18.,70.,d);
  land=mix(land,bedrock,.86*exposedRock);
  land=mix(land,vec3(.045,.072,.027)*(.22+3.35*sage.g+1.43*variation.g),chaparral*.82);
  land*=1.-wild*exposedRock*.18;
  // On bare-earth scans use two survey cues, pale exposure and foliage.
  // Keep shadow direction, soil detail and broken faces independent of
  // the survey date. The deck has no imprint on the ravine below it.
  if(scanWeight>.001){
    float hollowBed=terrainClass.w;
    float tone=mix(terrainClass.y,.28,hollowBed);
    float foliage=mix(terrainClass.z,.54,hollowBed);
    float moss=smoothstep(.16,.67,foliage+.26*brushShade-.11*crust);
    float cliff=smoothstep(.04,.39,1.-grade+talusWindow+.31*tone-.52*moss);
    float face=clamp(.32+1.25*crust+.18*layer+.12*warp+.85*(variation.g-.14),.27,1.75);
    vec3 stoneColor=mix(vec3(.086,.079,.067),vec3(.264,.252,.233),smoothstep(.16,.81,tone));
    vec3 herb=mix(vec3(.237,.143,.075),vec3(.035,.072,.027),moss);
    herb*=clamp((.55+tone)*(.36+3.8*sage.g+1.9*variation.g),.28,1.96);
    // Dark streaks follow the same bed as the exposed granite above.
    stoneColor*=clamp(.70+1.17*variation.g+.44*granite.r+.12*layer,.56,1.12);
    vec3 bank=mix(herb,stoneColor*face,cliff);
    float sandPatch=(1.-smoothstep(3.2,8.8,terrainP.y))*smoothstep(.71,.98,grade)*(1.-moss);
    bank=mix(bank,mix(vec3(.51,.431,.339),strand,.37),sandPatch);
    float detailWeight=scanWeight*rightOfWay;
    land=mix(land,bank,.84*detailWeight);
    exposedRock=mix(exposedRock,cliff,detailWeight);
  }
  // Retain the survey's broad gradients on flats, but keep real beaches
  // sandy where a coarse aerial texel includes sea or a dark bluff shadow.
  land=mix(land,strand,mappedSand*sandWeight*rightOfWay*(1.-coastal.z)*.67);
  land*=1.+sandWeight*(.53*(variation.g-.155)+.21*(brushShade-.58));
  float hollow=clamp(dot(dFdx(slopeAxis),groundDx)/max(.0001,dot(groundDx,groundDx))+
                     dot(dFdy(slopeAxis),groundDy)/max(.0001,dot(groundDy,groundDy)),-.38,.38);
  land*=1.+wild*clamp(hollow*1.27,-.285,.13);
  // Break the even shoulder with grit and rain-darkened fines instead of
  // assigning the vegetation of an elevated plateau to its level pullout.
  float shoulderZone=(1.-smoothstep(9.,16.,edge))*(1.-sandWeight)*smoothstep(.83,.98,grade);
  land=mix(land,shoulder,shoulderZone*.62);
  // Filter field rows to the pixel footprint. Integral cycles per 512 m,
  // so crossing an origin boundary never slides the furrows.
  float rows=dot(fineXZ,vec2(81.,-163.));
  float rowWave=cos(6.2831853*rows)*(1.-smoothstep(.13,.49,fwidth(rows)));
  float field=crop*rightOfWay*smoothstep(.76,.99,grade);
  land*=1.+field*(.17*rowWave+.07*(brushShade-.5));
  float breeze=sin(dot(fineXZ,vec2(25.,13.)*6.2831853)+3.*variation.g);
  float coolSlope=clamp(.43+.48*slopeAxis.z+.27*brushShade+.11*breeze,0.,1.);
  vec3 meadow=mix(vec3(1.22,1.08,.85),vec3(.69,.88,.79),coolSlope);
  land*=mix(vec3(1.),meadow,wild*(1.-rockBand)*.94);
  // Dry ridges between patches of cooler brush. Follow the scanned
  // slopes rather than painting a sun direction into albedo. Subdued
  // on the valley floor, completely absent on paved and beach surfaces.
  float coverBreak=smoothstep(.18,.77,brushShade*.69+.21*crust+variation.g*.54);
  float grassSun=(1.-coverBreak)*(1.-greenBelt)*(1.-landRain);
  float bankMask=wild*rightOfWay*(1.-sandWeight)*(1.-development);
  vec3 thicket=mix(vec3(1.),vec3(.61,.74,.68),coverBreak);
  vec3 straw=vec3(1.52,1.19,.74);
  land*=mix(vec3(1.),mix(thicket,straw,grassSun),bankMask*(1.-rockBand));
  // Fine bedding and darker recesses in the cliff at road scale.
  land*=1.+rockBand*rightOfWay*clamp(.52*(crust-.43)+.068*layer+.42*hollow-.26*seam,-.32,.32);
  land*=mix(vec3(1.),vec3(.69,.711,.76),landRain*(1.-wetShore)*.81);
  // Stride-sized patches of dry thatch and darker fines on the inland verge.
  float vergeNoise=.5+1.6*(texture2D(brushTex,fineXZ*47.).g-texture2D(brushTex,fineXZ*47.+vec2(.37,.61)).g)+.8*(texture2D(brushTex,fineXZ*211.).g-texture2D(brushTex,fineXZ*211.+vec2(.53,.29)).g);
  float vergeZone=smoothstep(3.6,6.,district.x)*(1.-smoothstep(17.,26.,district.x))*smoothstep(.8,.97,grade)*(1.-sandWeight);
  float thatch=vergeZone*smoothstep(.52,.7,vergeNoise)*smoothstep(5.,8.5,district.x);
  land=mix(land,land*vec3(.7,.76,.42)+vec3(.01,.012,0.),thatch*.85);
  land*=1.-vergeZone*.3*smoothstep(.46,.24,vergeNoise);
  // Dry sand: wind-sorted drifts a few metres across and trodden hollows
  // near the camera, so a flat beach shelf is not one even tone.
  float drift=.5+1.7*(texture2D(brushTex,fineXZ*61.).g-texture2D(brushTex,fineXZ*61.+vec2(.41,.17)).g);
  float tread=.5+2.2*(texture2D(brushTex,fineXZ*613.).g-texture2D(brushTex,fineXZ*613.+vec2(.31,.53)).g);
  land*=1.+sandWeight*(.2*(smoothstep(.3,.7,drift)-.5)-.2*smoothstep(.56,.8,tread)*(1.-smoothstep(20.,75.,d)));
  diffuseColor.rgb*=max(vec3(.002),land);
  #ifdef GROUND_PROBE
  // Lab probe: red sand weight, green height in 2 m bands, blue sea side.
  diffuseColor.rgb=vec3(sandWeight,fract(terrainP.y*.5),coastal.z);
  #endif
`

// Reconstruct the surface gradient in the non-rotating world frame. Its
// screen differentials use metre units, so detail flattens with the mipchain
// and does not swim as the player approaches a cliff.
export const terrainNormals = /* glsl */ `
  float localHeight=mix(.012*gravel.r+.037*variation.g+.029*sage.g,
    .115*crust+.011*notch+.079*warp-.055*seam,exposedRock);
  vec3 gradX=cross(groundDy,faceAxis),gradY=cross(faceAxis,groundDx);
  vec3 gradient=(gradX*dFdx(localHeight)+gradY*dFdy(localHeight))/max(1.e-9,dot(gradX,groundDx));
  gradient*=inversesqrt(1.+dot(gradient,gradient)*16.)*(1.-.42*smoothstep(11.,73.,d));
  vec2 duneGradient=sandNormal.xy-vec2(.5)+mat2(.82,-.573,.573,.82)*relief*bed;
  duneGradient+=vec2(.091,.038)*cos(wave)*fine;
  gradient=mix(gradient,-vec3(duneGradient.x,0.,duneGradient.y)*1.82*(1.-.68*waterFilm),sandWeight);
  normal=normalize(normal-mat3(viewMatrix)*gradient*(1.-smoothstep(158.,429.,d)));
`
