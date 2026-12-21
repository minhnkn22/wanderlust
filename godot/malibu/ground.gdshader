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
uniform float sunAccess;
uniform float shoreWind;
uniform float shoreCloud;

#include "res://tracks.gdshaderinc"
#include "res://relief.gdshaderinc"
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
uniform vec3 coastSun;
// ORTHOPHOTO
// WAVES
varying vec3 world;
varying vec3 up;

// Scenery loads these two repeating scans with unflipped rows. GroundTex
// already has the same orientation as the browser's TextureLoader.
vec4 stoneScan(vec2 p){ return texture(stone,p*vec2(1.,-1.)); }
vec4 brushScan(vec2 p){ return texture(grass,p*vec2(1.,-1.)); }

void vertex(){
 world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 up = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
 float stamp=0.;
 // Sky share, canopy sun share, canopy height and ground height here.
 vec4 env=anka_field(world);
 float beachMask = (1.-smoothstep(-16.,-7.,UV.x))*(1.-smoothstep(0.5,4.,world.y));
 // Integral periods keep the browser phase without differentiating large
 // survey coordinates. Only the beach uses the absolute XZ position.
 vec3 terrainP=world+origin;
 vec3 fineGrid=(world+mod(origin,512.))/512.;
 vec2 fineXZ=fineGrid.xz;
 vec3 groundDx=dFdx(world),groundDy=dFdy(world);
 vec3 slopeAxis=normalize(up);
 float d=distance(CAMERA_POSITION_WORLD,world);
 vec2 district=vec2(UV.x,1.);
 vec3 dirt=vec3(0.);
 vec3 bump=vec3(0.);
 ROUGHNESS=.96;
 SPECULAR=0.;
 if(beachMask<1.){
   vec3 faceAxis=normalize(cross(groundDx,groundDy));
   const float development=0., crop=0., greenBelt=0., openRock=0.;
   const float sandWeight=0., wetShore=0.;
   float landRain=shoreCloud;
   // Match the mean tone of the road dust with the existing path scan.
   vec3 dust=texture(groundTex,fineXZ*116.).rgb*vec3(.98,1.,1.15);
   // TERRAIN
   // Dry coastal soil is paler and less red than the path scan, bleached
   // most where it is driven and walked on, and never one tone for long.
   float soil=(1.-.8*exposedRock)*(1.-.7*chaparral);
   float soilTone=dot(land,vec3(.3,.59,.11));
   vec3 bleached=mix(vec3(soilTone),land,.6)*vec3(1.12,1.07,.98);
   land=mix(land,bleached,soil*(.5+.4*shoulderZone));
   // Drifts of fines and darker damp-season crust a few metres across.
   float drift=textureLod(groundTex,fineXZ*31.,5.).g-textureLod(groundTex,fineXZ.yx*7.3+.37,4.).g;
   land*=1.+soil*clamp(2.6*drift,-.2,.24);
   // Leaf litter and stained soil collect under anything that shades it.
   float litter=soil*(1.-smoothstep(.42,.92,env.x));
   land*=mix(vec3(1.),vec3(.66,.64,.6),litter);
   // Dry ground scatters a low sun back toward the viewer a little more.
   float gain=mix(.8,.65,smoothstep(.1,.45,shoreSun.y));
   dirt=max(vec3(.002),land)*gain;
   bump=-gradient*(1.-beachMask);
 }
 ALBEDO=dirt;
 if(beachMask>0.){
   vec3 rock=texture(stone,(world.xz+world.y*vec2(.28,.11))*.074).rgb;
   float grade=smoothstep(.58,.96,abs(slopeAxis.y));
   // STRAND
   // Break long rows of identical ridges with sheltered patches.
   float exposed=.28+.72*smoothstep(.11,.37,variation.g+.18*grit.r);
   strand/=1.+(1.-exposed)*fine*(.063*sin(wave)+.025*sin(2.*wave+.67));
   fine*=exposed;
   vec3 land=strand;
   // BACKWASH
   float sandWeight=beachMask*grade;
   vec2 duneGradient=sandNormal-.5+mat2(vec2(.82,-.573),vec2(.573,.82))*relief*bed;
   duneGradient+=vec2(.091,.038)*cos(wave)*fine;
   bump+=vec3(duneGradient.x,0.,duneGradient.y)*1.82*(1.-.68*waterFilm)*sandWeight;
   land*=mix(vec3(1.),vec3(.69,.711,.76),shoreCloud*(1.-wetShore)*.81);
   // Sand ripples face a low sun. The sky and sun supply the colour.
   float sunset=1.-smoothstep(.1,.45,shoreSun.y);
   land*=mix(vec3(.44,.44,.425),vec3(.8,.79,.75),sunset);
   land*=mix(vec3(1.),vec3(1.,1.06,1.17),wetShore);
   ALBEDO=mix(dirt,mix(rock,land,grade),beachMask);
   float pixel=max(.001,max(length(groundDx),length(groundDy)));
   stamp=impressions(world.xz,pixel,1.-smoothstep(.15,.86,surface))*sandWeight*(1.-smoothstep(.008,.024,pixel));
   ALBEDO*=1.-stamp;
   bump*=1.-smoothstep(.05,.47,stamp)*.83;

   // Grazing reflection tightens as the water fills spaces between sand grains.
   float film=sandWeight*clamp(waterFilm+.26*shoreCloud,0.,1.);
   SPECULAR=beachMask*mix(.44,.14,grade)+.2*film;
   ROUGHNESS=mix(.93,.26,film)-.12*max(stamp,0.);
   if(wetShore>.001){
     // Split the browser post-light mix between native diffuse and emission.
     vec3 toEye=normalize(CAMERA_POSITION_WORLD-world);
     // REFLECTION
     float fade=gloss*reflection;
     ALBEDO*=1.-fade;
     // Wet sand mirrors the sky overhead and the sun's own colour. Both
     // are already in display units, so coastGain leaves them alone.
     vec3 mirror=min(anka_sky(reflected,true),vec3(4.))*.72*fade;
     // Under a pier or a bluff the film has less sky to mirror.
     mirror*=.3+.7*env.x;
     mirror+=gloss*sunAccess*coastSun*(.1*pow(shiny,36.)+.13*pow(shiny,196.));
     if(washDepth>-.24){
       vec4 wash=swashEdge(damp,terrainP.xz,washDepth,washPhase,shoreClock,
                           shoreSun,shoreCloud,toEye,groundDx.xz,groundDy.xz);
       // Keep the sea's night tint across the last centimetres of foam.
       // MOONLIGHT
       float opacity=wash.a*wetShore;
       ALBEDO*=1.-opacity;
       EMISSION=mix(night,wash.rgb,shoreDay)*opacity*coastGain;
       mirror*=1.-opacity;
     }
     EMISSION+=mirror;
   }
 }
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*bump*(1.-smoothstep(158.,429.,d)));
 if(step_count>0) NORMAL=grain_normal(VERTEX,NORMAL,-.016*stamp);
 vec2 cover=anka_field_occlusion(env.x,env.y);
 AO=cover.x;
 AO_LIGHT_AFFECT=cover.y;
}
