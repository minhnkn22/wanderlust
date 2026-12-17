// Meter an off-centre area of the road. Weight log luminance so narrow
// headlights and the sun cannot drive exposure. A pair of 1px buffers
// carries EV between frames without a GPU readback.
export const metering = `
 uniform sampler2D lastMeter;
 uniform float deltaTime;
 uniform vec3 climate;
 void main(){
    float sum=0.,total=0.;
    for(int i=0;i<9;i++)for(int j=0;j<7;j++){
      vec2 q=vec2(float(i)-4.,float(j)-3.)/vec2(4.5,3.5);
      vec2 at=vec2(.5,.46)+q*vec2(.48,.4);
      float w=1.12-.47*dot(q,q);
      float lum=coastLuma(texture2D(inputColor,at).rgb);
      sum+=clamp(log2(max(.008,lum)),-6.5,1.25)*w;
      total+=w;
    }
    float base=mix(-4.8,-2.28,climate.x)-.44*climate.z;
    float ev=clamp((base-sum/total)*.4,-.82,.65);
    float old=texture2D(lastMeter,vec2(.5)).r*2.-1.;
    float rate=ev<old?3.85:1.5;
    float adapted=deltaTime<0.?ev:mix(old,ev,1.-exp(-rate*deltaTime));
    gl_FragColor=vec4(.5+.5*adapted,0.,0.,1.);
 }`

// View-space ambient obscurance. Reconstruct the geometric plane from depth.
// A coplanar sample gives zero occlusion even on a steep, receding road.
export const contact = `
 float contactShade(vec2 uv,float z){
   vec3 center=vec3((uv*2.-1.)*fovScale,-1.)*z;
   vec3 plane=cross(dFdx(center),dFdy(center));
   // At a silhouette the hardware derivatives can connect a roof
   // to a distant mountain. Reject these spans before shading the edge.
   float pixel=2.*z*texel.y*fovScale.y;
   float jump=max(abs(dFdx(z)),abs(dFdy(z)));
   if(z>102.||dot(plane,plane)<1.e-17)return 1.;
   vec3 n=normalize(plane);
   if(dot(n,center)>0.)n=-n;
   float scale=pixel;
   float radius=clamp(.19+.078*z,.19,3.8);
   float r=min(42.,radius/scale);
   float sum=0.;
   vec2 dir=vec2(.933,.36);
   for(int i=0;i<12;i++){
      float s=(float(i)+1.)/12.;
      vec2 offset=dir*floor(1.5+s*s*r);
      vec2 at=clamp(uv+round(offset)*texel,.5*texel,1.-.5*texel);
      vec3 delta=vec3((at*2.-1.)*fovScale,-1.)*zAt(at)-center;
      float d2=max(dot(delta,delta),.000001);
      float cosine=dot(delta,n)*inversesqrt(d2);
      float bias=.105+min(.23,scale*.72*inversesqrt(d2));
      sum+=max(cosine-bias,0.)*max(0.,1.-d2/(radius*radius));
      dir=mat2(-.73737,.67549,-.67549,-.73737)*dir;
   }
   float valid=1.-smoothstep(9.,34.,jump/pixel);
   return 1.-min(.68,sum*.255)*valid*(1.-smoothstep(48.,102.,z));
 }`
