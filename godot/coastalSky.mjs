// Adapt the same HDR dome lookup for direct views, the sky probe and reflected
// rays on water. Preserve the photographed solar core and the fixed moon.
export function coastalSky(source) {
  const begin = source.indexOf('vec3 panorama(')
  if (begin < 0) throw Error('Missing panorama shader')
  return (
    source.slice(0, begin) +
    source.slice(begin).replace('vec3 panorama(', 'vec3 domeSample(') +
    `
vec3 panorama(float yaw,float altitude,float solarY,float dusk,float day,float lunar){
  float height=max(0.,altitude);
  float toward=max(0.,cos(yaw));
  float core=exp(-9.*abs(height-asin(clamp(solarY,-1.,1.))))*pow(toward,22.);
  // Slowly shear the photographed cloud deck above the low marine layer.
  float drift=.044*sin(oceanTime*.024)+.019*sin(oceanTime*.037+height*3.);
  float high=smoothstep(.02,.44,height);
  float angle=yaw+drift*high*(1.-core)*day;
  vec3 sky=domeSample(angle,height,solarY,dusk,day,lunar);
  float low=(1.-smoothstep(.05,.36,solarY))*day;
  float after=1.-smoothstep(-.093,.078,solarY);
  float belt=exp(-height*5.);
  float west=pow(toward,4.);
  float lum=dot(sky,vec3(.2126,.7152,.0722));
  // Compress only the photographed highlights. The real sun disc is added
  // separately. Hold cooler shadows in the upper clouds.
  float shoulder=1./(1.+max(lum-.38,0.)*mix(.09,.68,low));
  vec3 hue=mix(vec3(.72,.83,1.04),vec3(1.43,.74,.43),belt*(.45+.55*west));
  vec3 color=sky*shoulder*mix(vec3(1.),hue,low);
  color+=low*vec3(.36,.082,.021)*west*exp(-abs(height-.062)*10.);
  color+=low*after*vec3(.23,.051,.064)*(1.-west)*exp(-abs(height-.12)*13.);
  return mix(sky,color,day*(1.-cover));
}
`
  )
}
