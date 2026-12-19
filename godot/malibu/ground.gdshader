shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grass : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D beach : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D beachN : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shellTone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D shellFine : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D groundTex : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D damp : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D tidalMap : filter_linear, repeat_disable;
uniform vec3 origin;
uniform vec3 shoreSun;
uniform vec3 coastGain;
uniform float shoreClock;
uniform float shoreDay;
uniform float shoreWind;
uniform float shoreCloud;

// WAVES
varying vec3 world;
varying vec3 up;
void vertex(){
 world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 up = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
 vec2 localXZ=world.xz;
 float shore = smoothstep(-25.,-10.,UV.x)*(1.-smoothstep(0.4,3.8,world.y));
 float beachMask = (1.-smoothstep(-16.,-7.,UV.x))*(1.-smoothstep(0.5,4.,world.y));
 vec3 rock=texture(stone,(localXZ+world.y*vec2(.28,.11))*.074).rgb;
 vec3 scrub=texture(grass,localXZ*.063).rgb*vec3(1.15,1.22,.95);
 float grade=smoothstep(.58,.96,abs(normalize(up).y));
 vec3 dirt=mix(rock*1.3,scrub,grade);
 dirt=mix(dirt,texture(beach,localXZ*vec2(.27,-.27)).rgb*vec3(1.29,1.32,1.37)*.73,shore*.62);
 ALBEDO=dirt;
 ROUGHNESS=.96;

 SPECULAR=.5;
 vec3 groundDx=dFdx(world),groundDy=dFdy(world);
 if(beachMask>0.){
   // Use local derivatives and integral texture periods to retain the phase
   // of the browser scans without losing sub-centimetre precision.
   vec3 terrainP=world+origin;
   vec2 fineXZ=(world.xz+mod(origin.xz,512.))/512.;
   float d=distance(CAMERA_POSITION_WORLD,world);
   vec2 district=vec2(UV.x,1.);
   // STRAND
   vec3 land=strand;
   // BACKWASH
   float sandWeight=beachMask*grade;
   vec2 duneGradient=sandNormal-.5+mat2(vec2(.82,-.573),vec2(.573,.82))*relief*bed;
   duneGradient+=vec2(.091,.038)*cos(wave)*fine;
   vec3 bump=vec3(duneGradient.x,0.,duneGradient.y)*1.82*(1.-.68*waterFilm);
   NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*bump*sandWeight*(1.-smoothstep(158.,429.,d)));
   land*=mix(vec3(1.),vec3(.69,.711,.76),shoreCloud*(1.-wetShore)*.81);
   // Native fill, shadow and ACES response differ from the browser Lambert pass.
   float sunset=1.-smoothstep(.1,.45,shoreSun.y);
   land*=mix(vec3(.44,.44,.425),vec3(1.04,1.29,1.44),sunset);
   land*=mix(vec3(1.),vec3(1.,1.06,1.17),wetShore);
   ALBEDO=mix(dirt,mix(rock,land,grade),beachMask);
   SPECULAR=.5*(1.-sandWeight);
   if(wetShore>.001){
     // Split the browser post-light mix between native diffuse and emission.
     vec3 toEye=normalize(CAMERA_POSITION_WORLD-world);
     // REFLECTION
     float fade=gloss*reflection;
     ALBEDO*=1.-fade;
     EMISSION=bank*(.028+light*.7)*fade;
     EMISSION+=gloss*light*(1.-shoreCloud)*vec3(1.,.77,.44)*(.27*pow(shiny,36.)+.35*pow(shiny,196.));
     if(washDepth>-.24){
       vec4 wash=swashEdge(damp,terrainP.xz,washDepth,washPhase,shoreClock,
                           shoreSun,shoreCloud,toEye,groundDx.xz,groundDy.xz);
       // Keep the sea's night tint across the last centimetres of foam.
       // MOONLIGHT
       float opacity=wash.a*wetShore;
       ALBEDO*=1.-opacity;
       EMISSION=mix(EMISSION,mix(night,wash.rgb,shoreDay),opacity);
     }
     EMISSION*=coastGain;
   }
 }
}
