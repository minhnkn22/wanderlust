import { shoreSun } from './environment'
import { cover } from './weather'
import * as T from 'three'

// Project the footprint of the glass onto a receiving floor, in room metres.
// One extra term in the existing surface shader, no auxiliary shadow pass.
export function daylightFloor(material, yaw) {
  material.onBeforeCompile = (shader) => {
    shader.uniforms.lightBearing = { value: shoreSun }
    shader.uniforms.roomBasis = {
      value: new T.Vector2(Math.cos(yaw), Math.sin(yaw)),
    }
    shader.uniforms.cloudiness = cover
    shader.vertexShader =
      'varying vec2 roomUV;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nroomUV=vec2(position.x+6.,-position.y);',
      )
    shader.fragmentShader =
      'varying vec2 roomUV;uniform vec3 lightBearing;uniform vec2 roomBasis;uniform float cloudiness;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
    float incidence=dot(lightBearing.xz,vec2(-roomBasis.x,roomBasis.y));
    float along=dot(lightBearing.xz,roomBasis.yx);
    float dist=roomUV.x/max(.12,incidence);
    float ht=.125+lightBearing.y*dist;
    float u=abs(roomUV.y+dist*along);
    float pen=.026+.012*dist;
    float glass=smoothstep(.87-pen,.87+pen,ht)*(1.-smoothstep(2.86-pen,2.86+pen,ht));
    float mullion=abs(fract((u-1.14)/1.37+.5)-.5)*1.37;
    float beam=smoothstep(.035,.065+pen,mullion)*glass*smoothstep(1.14-pen,1.14+pen,u)*(1.-smoothstep(6.65-pen,6.65+pen,u));
    beam*=smoothstep(.08,.56,incidence)*smoothstep(.035,.34,lightBearing.y)*(1.-clamp(cloudiness,0.,1.));
    float edge=min(8.-abs(roomUV.y),min(roomUV.x,12.-roomUV.x));
    outgoingLight*=.62+.38*smoothstep(0.,.84,edge);
    outgoingLight+=diffuseColor.rgb*vec3(1.26,.82,.43)*beam;
    #include <opaque_fragment>`,
      )
  }
  return material
}
export function plaster(height) {
  const mat = new T.MeshLambertMaterial({
    vertexColors: true,
    side: T.DoubleSide,
  })
  mat.onBeforeCompile = (s) => {
    s.uniforms.ceiling = { value: height }
    s.vertexShader =
      'varying vec3 localWall;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        '#include <begin_vertex>\nlocalWall=position;',
      )
    s.fragmentShader =
      'varying vec3 localWall;uniform float ceiling;\n' +
      s.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
    float h=localWall.y;
    float ambient=.62+.38*smoothstep(.02,.86,h);
    ambient*=.77+.23*smoothstep(.02,.62,abs(h-ceiling+.10));
    float indirect=max(0.,1.-localWall.x*.17)*smoothstep(.25,1.8,h);
    outgoingLight=outgoingLight*ambient+diffuseColor.rgb*vec3(.096,.113,.15)*indirect;
    #include <opaque_fragment>`,
      )
  }
  return mat
}

// Project the slats from a side window onto static room-local geometry.
// Keep the projection continuous across different receivers and materials.
export function slattedLight(mesh, aperture) {
  const m = mesh.material
  mesh.updateMatrix()
  const previous = m.onBeforeCompile
  const key = m.customProgramCacheKey()
  m.customProgramCacheKey = () => key + '|slatted'
  m.onBeforeCompile = function (shader, renderer) {
    previous.call(this, shader, renderer)
    Object.assign(shader.uniforms, {
      insideFrame: { value: mesh.matrix },
      sash: { value: aperture },
      skyLight: { value: shoreSun },
      overcast: cover,
    })
    shader.vertexShader =
      'varying vec3 insidePoint; uniform mat4 insideFrame;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
      #include <begin_vertex>
      insidePoint=(insideFrame*vec4(position,1.)).xyz;
    `,
      )
    shader.fragmentShader =
      'varying vec3 insidePoint;uniform vec4 sash;uniform vec3 skyLight;uniform float overcast;\n' +
      shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        `
      vec3 q=insidePoint-sash.xyz;
      float distanceIn=-q.z;
      float penumbra=.006+.009*distanceIn;
      float projectedX=q.x-distanceIn*(.38+.14*skyLight.x);
      float projectedY=q.y+distanceIn*(.14+.63*skyLight.y);
      float edgeX=sash.w-abs(projectedX);
      float edgeY=.674-abs(projectedY);
      float mask=smoothstep(.0,.05,distanceIn)*smoothstep(-.08,.08,min(edgeX,edgeY));
      float slat=abs(fract(projectedY/.083)-.5)*.083;
      float band=smoothstep(.012-penumbra,.028+penumbra,slat);
      float divider=smoothstep(.006,.058,abs(projectedX))*smoothstep(.008,.065,abs(projectedY));
      float morning=smoothstep(.02,.32,skyLight.y)*smoothstep(.0,.52,skyLight.x)*(1.-clamp(overcast,0.,1.));
      vec3 warm=vec3(1.,.69,.39);
      outgoingLight += warm * (diffuseColor.rgb+.024) * morning * mask * (.14+band*1.63*divider);
      #include <opaque_fragment>
    `,
      )
  }
}
