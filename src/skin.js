// Coordinates are millimetres in the relaxed hand. Pigment and folds stay
// attached through flexion and the same field works on the mirrored hand.
export function skinMaterial(base, axis) {
  const m = base.clone()
  m.userData.cabinOnly = true
  m.roughness = 0.55
  m.metalness = 0
  m.onBeforeCompile = (s) => {
    s.uniforms.forearm = { value: axis }
    s.vertexShader =
      'uniform vec3 forearm; attribute vec3 rest; varying vec3 tissue;\n' +
      s.vertexShader
        .replace(
          '#include <begin_vertex>',
          '#include <begin_vertex>\n tissue=rest;',
        )
        .replace(
          '#include <morphtarget_vertex>',
          `
      #include <morphtarget_vertex>
      float flex=smoothstep(-8.,34.,rest.z);
      vec3 zAxis=normalize(mix(vec3(0.,0.,1.),forearm,flex));
      vec3 xAxis=normalize(cross(vec3(0.,1.,0.),zAxis));
      mat3 joint=mat3(xAxis,cross(zAxis,xAxis),zAxis);
      transformed=joint*transformed;
      vNormal=normalize(normalMatrix*joint*objectNormal);
    `,
        )
    s.fragmentShader =
      `
      varying vec3 tissue;
      float pore(vec3 p){
        vec3 a=fract(p*.1031);
        a+=dot(a,a.yzx+33.33);
        return fract((a.x+a.y)*a.z);
      }
      float skinNoise(vec3 p){
        vec3 q=floor(p),u=fract(p);u*=u*(3.-2.*u);
        vec3 a=vec3(1.,0.,0.);
        return mix(mix(mix(pore(q),pore(q+a),u.x),mix(pore(q+a.yxz),pore(q+a+a.yxz),u.x),u.y),
         mix(mix(pore(q+a.yzx),pore(q+a+a.yzx),u.x),mix(pore(q+a.yzx+a.yxz),pore(q+1.),u.x),u.y),u.z)-.5;
      }
      void digit(vec3 p,vec3 root,vec3 axis,vec3 outward,float width,float joint,
        inout float nail,inout float ridge,inout float fold,inout float blush,inout float edge){
        vec3 d=normalize(axis), lateral=normalize(cross(d,outward));
        vec3 v=p-root;
        float x=dot(lateral,v),y=dot(d,v),z=dot(normalize(cross(lateral,d)),v);
        if(abs(x)>width*2.4||abs(z)>12.||y < -joint-12.)return;
        float a=(x/width),b=(y-1.4)/(width*1.36);
        float r=pow(pow(abs(a),2.6)+pow(abs(b),2.6),.3846);
        float top=smoothstep(.5,3.6,z);
        nail=max(nail,top*(1.-smoothstep(.84,1.04,r)));
        edge=max(edge,top*exp(-abs(r-1.035)*11.));
        ridge=max(ridge,top*smoothstep(.62,.85,b+.18*a*a));
        float crease=min(abs(y+joint-.043*x*x),abs(y+11.5-.036*x*x));
        float mask=(1.-smoothstep(width,2.*width,abs(x)));
        fold=max(fold,mask*(exp(-crease*1.3)+.6*exp(-abs(crease-2.)*2.1)));
        blush=max(blush,mask*(.74*exp(-.116*crease)+smoothstep(-7.,9.,y)));
      }
    ` +
      s.fragmentShader
        .replace(
          '#include <color_fragment>',
          `
      vec3 p=tissue;
      float nail=0.,ridge=0.,fold=0.,blush=0.,edge=0.;
      digit(p,vec3(21.,-52.,-138.),vec3(1.,-3.,-13.),vec3(-1.,-.19,0.),4.2,31.,nail,ridge,fold,blush,edge);
      digit(p,vec3(14.,-36.,-165.),vec3(1.,-3.,-13.),vec3(-1.,-.1,0.),5.,38.,nail,ridge,fold,blush,edge);
      digit(p,vec3(9.,-7.,-178.),vec3(0.,-1.,-13.),vec3(-1.,0.,0.),5.6,40.,nail,ridge,fold,blush,edge);
      digit(p,vec3(12.,19.,-169.),vec3(-1.,-2.,-12.),vec3(-1.,.14,0.),5.2,35.,nail,ridge,fold,blush,edge);
      digit(p,vec3(47.,77.,-90.),vec3(5.,11.,-12.),vec3(-.69,.68,.27),7.7,27.,nail,ridge,fold,blush,edge);
      // Millimetre-space mottling remains on the skin as fingers curl.
      float grain=skinNoise(p*1.42);
      float pig=skinNoise(p*.143+.63)+.48*skinNoise(p*.36);
      float freckles=smoothstep(.34,.47,skinNoise(p*.84));
      float softPalm=smoothstep(-4.,17.,p.x)*(1.-smoothstep(19.,48.,p.y));

      float thumb=smoothstep(49.,68.,p.y);
      float flexion=(exp(-abs(p.z+74.-.14*(p.y-77.))*1.51)+.58*exp(-abs(p.z+71.-.18*(p.y-78.))*1.65))*thumb;
      float knuckles=exp(-pow(abs((p.z+87.+.14*p.y)/12.),2.))*(1.-smoothstep(-7.,8.,p.x));
      float lines=exp(-abs(p.z+86.6+.12*p.y+.9*sin(p.y*.47))*1.58)*knuckles;
      fold=max(fold,.52*flexion+lines*.35);
      float tendons=sin(.325*p.y+.074*p.z+.7*sin(p.z*.082));
      float branch=abs(p.y-7.1+.25*p.z+1.76*sin(p.z*.28+p.y*.07)+1.21*sin(p.z*.14));
      diffuseColor.rgb*=1.+vec3(.265,.19,.143)*pig-vec3(.18,.25,.31)*freckles;
      diffuseColor.rgb*=1.+vec3(.15,-.132,-.115)*(knuckles+.36*thumb)+vec3(.26,.11,.065)*softPalm;
      diffuseColor.rgb*=mix(vec3(1.),vec3(.84,.95,.99),exp(-branch*.56)*(1.-softPalm));
      diffuseColor.rgb*=1.-.33*exp(-abs(p.z-29.)*.088);
      
      float tendon=sin(p.y*.36+p.z*.037+.34*sin(p.z*.14));
      float back=(1.-smoothstep(-8.,6.,p.x))*smoothstep(-112.,-80.,p.z);
      float vein=abs(p.y+8.+p.z*.18+2.*sin(p.z*.175)+1.3*sin(p.z*.37));
      diffuseColor.rgb*=1.+grain*.107+back*(.057*tendon+.024*sin(p.y*1.12));
      diffuseColor.rgb*=mix(vec3(1.),vec3(.73,.92,.97),back*exp(-vein*.78));
      diffuseColor.rgb*=1.+vec3(.1,-.095,-.057)*blush-.28*fold-.43*edge;
      diffuseColor.rgb*=1.-.35*smoothstep(15.,48.,p.x)*(1.-smoothstep(-12.,19.,p.y));
      diffuseColor.rgb=mix(diffuseColor.rgb,mix(vec3(.61,.291,.218),vec3(.74,.56,.432),ridge),nail);
    `,
        )
        .replace(
          '#include <roughnessmap_fragment>',
          `
      #include <roughnessmap_fragment>
      roughnessFactor=mix(.57+.12*grain,.31,nail);
    `,
        )
        .replace(
          '#include <normal_fragment_maps>',
          `
      #include <normal_fragment_maps>
      float relief=(grain*.058+pig*.012+back*(tendons*.047+.021*exp(-branch*.55)))*(1.-nail)-.144*fold-.181*edge+.12*nail;
      normal=normalize(normal+vec3(dFdx(relief),dFdy(relief),0.));
    `,
        )
        .replace(
          '#include <opaque_fragment>',
          `
      float wrap=1.-clamp(dot(normal,normalize(vViewPosition)),0.,1.);
      float radiant=dot(reflectedLight.directDiffuse+reflectedLight.indirectDiffuse,vec3(.33));
      outgoingLight+=vec3(.32,.053,.029)*wrap*wrap*min(.55,radiant*2.)+.031*diffuseColor.rgb;
      #include <opaque_fragment>
    `,
        )
  }
  return m
}
