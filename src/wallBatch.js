import { Int16BufferAttribute } from 'three'
import { Batch } from './geometry.js'
import { shellKind } from './finishCodes.js'

// One coord per existing shell vertex. Integer bay counts keep a regular
// opening rhythm on oblique survey edges and avoid world-space swimming.
const families = { court: 1, tile: 2, sash: 3, board: 4, steel: 5 }
const materials = [new WeakMap(), new WeakMap()]
export class WallBatch extends Batch {
  constructor(furnish) {
    super()
    this.furnish = furnish
  }
  ranges = []
  wall(a, b, c, d, finish, n, floors, face, base = 0) {
    const first = this.p.length / 3
    this.quad(a, b, c, d, finish.face ?? finish.wall)
    this.ranges.push({
      first,
      n,
      base,
      top: floors + base,
      kind: shellKind(families[finish.family], finish.surface),
      salt: (finish.seed + face * 353) % 30001,
    })
  }
  // A wall without openings that still carries the building's surface.
  blank(a, b, c, d, finish) {
    const first = this.p.length / 3
    this.quad(a, b, c, d, finish.face ?? finish.wall)
    const kind = shellKind(0, finish.surface)
    if (kind) this.ranges.push({ first, n: 0, base: 0, top: 0, kind, salt: 0 })
  }
  // A pitched roof plane in the family's cap colour and roof surface.
  roof(a, b, c, d, finish) {
    const first = this.p.length / 3
    this.quad(a, b, c, d, finish.cap)
    const kind = shellKind(0, finish.roof)
    if (kind) this.ranges.push({ first, n: 0, base: 0, top: 0, kind, salt: 0 })
  }
  mesh(group, material, cast = true) {
    if (!this.ranges.length) return super.mesh(group, material, cast)
    const furnish = this.furnish,
      cache = materials[furnish ? 1 : 0]
    if (!cache.has(material)) {
      const m = material.clone()
      m.onBeforeCompile = (shader) => {
        material.onBeforeCompile(shader)
        furnish?.(shader)
        shader.vertexShader =
          'attribute vec4 elevation; varying vec4 bays;\n' +
          shader.vertexShader.replace(
            '#include <begin_vertex>',
            '#include <begin_vertex>\n bays=elevation;',
          )
        shader.fragmentShader =
          '#define SHELL_KIND bays.z\nvarying vec4 bays;\n' +
          shader.fragmentShader.replace('#include <opaque_fragment>', openings)
      }
      m.customProgramCacheKey = () =>
        material.customProgramCacheKey() +
        (furnish ? '-rooms-' : '-bays-') +
        '4'
      cache.set(material, m)
    }
    const attr = new Int16Array((this.p.length / 3) * 4)
    for (const { first, n, base, top, kind, salt } of this.ranges) {
      const uv = (u, v) => [u, v, kind, salt]
      const a = uv(0, base),
        b = uv(0, top),
        c = uv(n, top),
        d = uv(n, base)
      attr.set([...a, ...b, ...c, ...a, ...c, ...d], first * 4)
    }
    this.ranges = []
    const mesh = super.mesh(group, cache.get(material), cast)
    mesh.geometry.setAttribute('elevation', new Int16BufferAttribute(attr, 4))
    return mesh
  }
}

const openings = `
#ifndef SHELL_FLAT
#define SHELL_FLAT normal
#endif
vec2 blur=clamp(fwidth(bays.xy)*.55,vec2(.0025),vec2(.32));
float kind=mod(floor(bays.z+.5),8.);
if (kind>.5) {
  vec2 cell=floor(bays.xy),st=fract(bays.xy);
  float salt=floor(bays.w+.5)*.011;
  float room=fract(52.982*fract(dot(cell,vec2(.06711,.00583))+salt));
  bool court=kind==1.,tile=kind==2.,sash=kind==3.,clap=kind==4.,shed=kind==5.;
  bool lobby=cell.y<.5 && (court||sash);
  bool door=cell.x==0. && cell.y==0. && !shed;
  float u=abs(st.x-.5);
  vec3 plasterWall=outgoingLight;
  // Plinth, wet sill, weatherboards or folded galvanized sheets.
  vec2 line=clap?vec2(bays.y,blur.y)*16.:vec2(bays.x,blur.x)*19.;
  if(clap||shed){
    float groove=smoothstep(.33,.5,abs(fract(line.x)-.5));
    plasterWall*=1.-.27*groove*(1.-smoothstep(.12,.52,line.y));
  }
  plasterWall*=.66+.34*smoothstep(.08,.134,bays.y);
  float w=lobby?.438:(tile?.213:(sash?.29:(court?.36:.255)));
  float y0=lobby?.093:.231,y1=.794;
  if(shed){w=.433;y0=.713;y1=.868;}
  if(door){w=lobby?.30:.18;y0=.008;y1=.762;}
  float top=y1;
  if(tile) top-=.143*(1.-sqrt(max(0.,1.-pow(u/w,2.))));
  vec2 edge=vec2(w-u,min(st.y-y0,top-st.y));
  float dist=min(edge.x,edge.y);
  float feather=max(blur.x,blur.y);
  // Occlusion around a recessed reveal, a pale return, and a bottom sill.
  vec2 frame=smoothstep(-blur-.033,blur-.033,edge);
  float cut=frame.x*frame.y;
  plasterWall*=.65+.35*smoothstep(-.02,.08,-dist);
  vec3 casing=plasterWall*(sash||clap?1.43:.35);
  float sill=(1.-smoothstep(w+.012,w+.052,u))*(1.-smoothstep(.011,.031,abs(st.y-y0+.033)));
  plasterWall=mix(plasterWall,casing,cut);
  plasterWall=mix(plasterWall,outgoingLight*1.07,sill);
  vec2 glassMask=smoothstep(-blur,blur,edge);
  float facing=abs(dot(normalize(vViewPosition),SHELL_FLAT));
  float shade=smoothstep(.45,.48,room)*(1.-smoothstep(.28,.94,room));
  float curtain=1.-smoothstep(.32,.348,st.y-.58+shade*.54);
  float fold=.82+.16*cos(st.x*91.+room*23.)*(1.-smoothstep(.01,.06,blur.x));
  float drape=smoothstep(.42,.66,room)*smoothstep(.53,.83,u/w);
  float reveal=1.-.59*smoothstep(.56,.81,st.y)-.31*smoothstep(.73,1.,u/w);
  float trim=1.-smoothstep(.004,.014+blur.x,u);
  if(sash||tile)trim=.0;
  float sashBar=1.-smoothstep(.006,.019+blur.y,abs(st.y-(lobby?.612:(sash?.511:.648))));
  float mullion=max(trim,sashBar)*(1.-smoothstep(.016,.16,feather));
  float glow=night*smoothstep(.51,.54,room)*(lobby?1.16:.83);
  vec3 sky=vec3(.048,.093,.145)*(.15+.81*(1.-night))*(1.2-facing*.52)*(.75+st.y*.48);
  vec3 cloth=vec3(.57,.46,.35)*(.18+room*.38)*(1.-night*.88);
  vec3 glass=sky+cloth*max(1.-curtain,drape*fold);
  glass+=vec3(1.,.56,.23)*glow*(.32+.61*room)*(.83+.17*fold);
  #ifdef BAY_ROOMS
  if(glassMask.x*glassMask.y>.002 && feather<.093){
    vec2 uv=vec2(.5+(st.x-.5)/(2.*w),(st.y-y0)/(y1-y0));
    if(gl_FrontFacing)uv.x=1.-uv.x;
    vec2 size=vec2((lobby?3.2:2.6)*2.*w,(y1-y0)*3.14);
    vec3 furnished=streetWindow(uv,size,normalize(vViewPosition),SHELL_FLAT,room,night,feather*2.,lobby||door||shed);
    glass=mix(furnished,glass,smoothstep(.038,.093,feather));
  }
  #endif
  if(door){
    float kick=1.-smoothstep(.08,.16,st.y);
    glass=mix(glass,casing*.66,kick);
    float handle=(1.-smoothstep(.006,.014+blur.x,abs(u-.06)))*(1.-smoothstep(.067,.083,abs(st.y-.32)));
    glass=mix(glass,vec3(.45,.39,.27)*(1.-.8*night),handle);
  }
  glass*=reveal*(1.-.21*smoothstep(.32,.44,u));
  glass=mix(glass,casing*.88,mullion);
  outgoingLight=mix(plasterWall,glass,glassMask.x*glassMask.y);
}
#include <opaque_fragment>
`
