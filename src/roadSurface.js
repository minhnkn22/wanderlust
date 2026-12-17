// High-frequency coordinates use local deck metres. A scanned finish and
// directional wear run along the road even when it curves under the camera.
// Every texture phase is continuous over the 2304 m coordinate wrap.
export const roadSurface = /* glsl */ `
  #include <map_fragment>
  float travelX=roadCoord.x;
  float run=roadCoord.y;
  float edgeDistance=roadCoord.z-abs(travelX);
  float narrowRoad=roadCoord.w;
  float expressMix=roadFinish.x;
  float ageMix=roadFinish.y;
  float soilLoad=roadFinish.z;
  float onDeck=roadFinish.w;
  float unitRun=run/2304.;
  float stamp=fwidth(run);
  float treadX=fwidth(travelX);
  float roadside=1.-onDeck;
  vec2 pebbleUv=vec2(travelX*.43,unitRun*991.);
  float aggregateSample=texture2D(aggregate,pebbleUv).r;
  float inset=clamp((aggregateSample-.298)*2.8,-.41,.48);
  vec3 grain=texture2D(map,vec2(travelX*.44,unitRun*1057.)).rgb;
  float rough=texture2D(map,vec2(travelX*.041,unitRun*91.)).r;
  vec3 chip=texture2D(worn,vec2(travelX*.275,unitRun*719.)).rgb;
  vec3 newMix=texture2D(patched,vec2(travelX*.107,unitRun*209.)).rgb;
  // Stagger the construction joints by lane and the two wheel tracks by
  // travel direction. A two-lane bridge has no phantom outer wheel tracks.
  float roadSide=abs(travelX);
  float wander=.043*sin(unitRun*446.10615)+.087*(rough-.1);
  float tireAxis=mix(min(abs(roadSide-1.56),abs(roadSide-4.37)),abs(roadSide-1.795),narrowRoad);
  float wheelBand=abs(tireAxis-.806+wander*sign(travelX));
  float rubber=1.-smoothstep(.056,.432,wheelBand+chip.r*.34);
  float finePolish=1.-smoothstep(.016,.112,wheelBand+abs(grain.g-.103)*.37);
  vec2 crackUV=vec2(travelX*.071+.5+rough*.12,unitRun*49.);
  vec2 fissure=texture2D(cracks,crackUV).rg;
  vec2 crack2=texture2D(cracks,vec2(.71-crackUV.x,unitRun*79.+.462)).rg;
  fissure=max(fissure,crack2*.69)*(.31+.96*ageMix)*(1.-.6*onDeck);
  vec3 pavingGrain=vec3(.73)+.9*grain+rough*.43;
  float tarEdge=smoothstep(.077,.175,rough+chip.r*.19);
  diffuseColor.rgb=mix(diffuseColor.rgb,vec3(1.,1.045,1.14)*newMix.rrr*.19,tarEdge*.54);
  diffuseColor.rgb*=pavingGrain*(.86+inset+.16*ageMix);
  diffuseColor.rgb*=.86+clamp(chip.r*3.6,.018,.63);
  diffuseColor.rgb*=mix(vec3(.75,.81,.91),vec3(1.21,1.17,1.09),ageMix);
  // Pavement seams, including a flush transverse seal at each deck joint.
  float seamX=travelX+.023*sin(6.283185*unitRun*889.)+.065*(grain.r-.11);
  float repairEdge=mix(abs(abs(seamX)-3.068),abs(seamX),narrowRoad);
  float longitudinal=(1.-smoothstep(.009,.036+treadX*.45,repairEdge))*
    (1.-smoothstep(.04,.17,treadX));
  float crossDist=abs(mod(run+sin(seamX*.8)*.135+.12*grain.r+.019*sin(12.*seamX),24.)-12.);
  float transverse=(1.-smoothstep(.006,.035+stamp*.36,crossDist))*smoothstep(.1,.205,rough);
  float seal=max(longitudinal,transverse)*(.55+.58*ageMix);
  // Motorway expansion slots with longitudinal brooming and small changes
  // in concrete tone across adjacent panels.
  float slots=abs(mod(run+.014*grain.r,4.5)-2.25);
  float jointWidth=clamp(stamp*.45,.013,.16);
  float saw=(1.-smoothstep(.002,jointWidth+.012,slots))*.022/(jointWidth+.008);
  float broom=texture2D(aggregate,vec2(3.65*travelX,unitRun*137.)).r;
  vec3 cement=(.116+.086*inset+.045*grain.r+.21*rough+.066*(broom-.27))*vec3(1.03,1.012,.983);
  cement*=1.-.67*saw-.34*longitudinal;
  diffuseColor.rgb=mix(diffuseColor.rgb,cement,.78*expressMix);
  diffuseColor.rgb*=1.-clamp(.43*seal+fissure.r*.64+fissure.g*.52,0.,.78);
  // Per-lot cold patches and utility covers. The occasional cut has a
  // different centre, width and length on every affected road segment.
  vec2 relCut=vec2(travelX-roadRepair.x,mod(run,72.)-roadRepair.y);
  vec2 cut=abs(relCut+vec2(.047*grain.g,.13*grain.r))-roadRepair.zw;
  float rim=max(cut.x,cut.y);
  float trench=(1.-smoothstep(-.028,.028,rim))*step(.01,roadRepair.w);
  diffuseColor.rgb=mix(diffuseColor.rgb,newMix*vec3(.106,.119,.139),trench*.64);
  diffuseColor.rgb*=1.-.53*(1.-smoothstep(.01,.053,abs(rim)))*step(.01,roadRepair.w);
  float disc=length(relCut);
  float lid=step(roadRepair.w,-.5)*(1.-smoothstep(.307,.34,disc));
  float ring=smoothstep(.249,.267,disc)*(1.-smoothstep(.278,.295,disc));
  vec2 hatch=abs(fract(relCut*mat2(19.,16.,-16.,19.))-.5);
  float ribs=step(.36,max(hatch.x,hatch.y))*(1.-smoothstep(.014,.075,stamp));
  diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.041,.039,.038)*(.86+.64*ribs-.65*ring),lid);
  float deckSeam=abs(mod(run,24.)-6.);
  float flange=(1.-smoothstep(.022,.081+stamp*.17,deckSeam))*onDeck;
  diffuseColor.rgb*=1.-.68*flange;
  diffuseColor.rgb*=1.-.19*rubber-.068*finePolish;
  // Silt at cultivated verges, pale sand blown along exposed coastline.
  float dustBand=(1.-smoothstep(.0,1.18,edgeDistance+.26*inset))*roadside;
  float ballast=(1.-smoothstep(.0,.42,edgeDistance+.18*inset))*roadside;
  vec3 silt=mix(vec3(.094,.086,.078),vec3(.234,.167,.094),soilLoad);
  diffuseColor.rgb=mix(diffuseColor.rgb,silt*(.48+1.83*grain.r+inset),dustBand*(.16+.37*soilLoad)+.25*ballast);
  // Intermittent milled grooves on paved freeway shoulders. Minify their
  // narrow edges independently to avoid strobing at highway speed.
  float grooveRun=mod(run,.375);
  float groove=1.-smoothstep(.033,.084,abs(grooveRun-.18));
  groove*=(1.-smoothstep(.085,.147,abs(edgeDistance-.194)))*expressMix*roadside*(1.-smoothstep(.05,.23,stamp));
  diffuseColor.rgb*=1.-.37*groove;
  float puddles=wet*smoothstep(.12,.31,rough+.11*grain.r);
  diffuseColor.rgb*=1.-.37*wet;
`
