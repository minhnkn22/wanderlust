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
#include "res://addons/anka_world/shore/sand.gdshaderinc"
// The beach pass (coast.gd). Zero draws the beach as it was before it.
uniform float shoreArt = 0.;
// Metres above still water: where the last tide stopped and left its
// wrack, half the height over which that line wanders, and the berm where
// loose dry sand begins.
uniform vec3 shoreLevels = vec3(1.45,.16,2.2);
// Unit vector the prevailing wind blows toward, on the ground plane.
uniform vec2 shoreBreeze = vec2(1.,0.);
// Ways onto the sand: a point (xy) and the unit direction to the sea (zw).
uniform vec4 shoreAccess[4];
uniform int shoreAccessCount = 0;
uniform vec3 coastSun;
// Surveyed ridge lines, for what wet sand mirrors.
uniform sampler2D skyline : filter_linear, repeat_enable;
uniform float ridgeRow;
uniform vec3 ridgeLight;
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
 float relief_open=1.,relief_shade=1.;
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
   // The beach pass draws ripples that fork and end in place of these rows.
   exposed*=1.-shoreArt;
   strand/=1.+(1.-exposed)*fine*(.063*sin(wave)+.025*sin(2.*wave+.67));
   fine*=exposed;
   vec3 land=strand;
   // BACKWASH
   float sandWeight=beachMask*grade;
   vec2 duneGradient=sandNormal-.5+mat2(vec2(.82,-.573),vec2(.573,.82))*relief*bed;
   duneGradient+=vec2(.091,.038)*cos(wave)*fine;
   // Loose dry sand above the berm, the firm face below it and what the
   // last tide left between. See docs/godot-beach.md.
   float shore=shoreArt*sandWeight;
   float loose=0.,moist=0.;
   if(shore>0.){
     vec2 at=world.xz;
     float pixelSize=max(.001,max(length(groundDx),length(groundDy)));
     float berm=smoothstep(shoreLevels.z-.3,shoreLevels.z-.03,surface);
     // The last tide's line wanders as each wave's reach did.
     float line=shoreLevels.x;
     if(berm<1.){
       line+=shoreLevels.y*(2.*anka_sand_patch(at,8.5)-1.)+.05*(anka_sand_patch(at,1.3)-.5);
       moist=(1.-smoothstep(-.06,.07,surface-line))*(1.-wetShore);
     }
     loose=berm;
     // People cross the sand where they can get onto it, and stroll
     // everywhere a little. Old prints are soft, fresh ones are not.
     float corridor=0.;
     float wanderer=anka_sand_drift(at,7.);
     float stray=6.*(wanderer-.5);
     for(int i=0;i<shoreAccessCount;i++){
       vec2 from=at-shoreAccess[i].xy;
       float off=abs(from.x*shoreAccess[i].w-from.y*shoreAccess[i].z);
       corridor=max(corridor,1.-smoothstep(2.5,9.,off+stray));
     }
     float haunt=smoothstep(.3,.72,wanderer);
     float back=smoothstep(15.,22.,-UV.x);
     float trodden=berm*clamp(.3+.42*haunt+.5*corridor,0.,1.)*mix(.55,1.,back)
                  +(1.-berm)*(1.-wetShore)*(.1+.2*corridor)*(1.-.5*moist);
     // Wind ripples form where sand is dry, open to the wind and left alone.
     float calm=1.-trodden;
     float rippled=berm*calm*calm*smoothstep(.7,.95,env.x)*(1.-shoreCloud)*(1.-smoothstep(7.,14.,d));
     vec3 toEye=normalize(CAMERA_POSITION_WORLD-world);
     float near=1.-smoothstep(6.,15.,d);
     AnkaSand sand=anka_sand(at,trodden,rippled,shoreBreeze,shoreSun,toEye,near);
     vec2 lie=sand.slope;
     // A patrol truck's ruts along the back of the beach, one fresh and one
     // the wind has softened. They follow the road at a wandering distance.
     float inv=groundDx.x*groundDy.z-groundDx.z*groundDy.x;
     float surfaceDx=dFdx(surface),surfaceDy=dFdy(surface);
     if(abs(inv)>1e-9 && berm>0.){
       for(int i=0;i<2;i++){
         // A driver keeps to no line: two slow swings along the shore.
         float run_along=dot(at,vec2(.8,.6));
         float lane=-UV.x-(i==0?20.6:23.4)-(i==0?1.1:1.5)*sin(run_along*(i==0?.083:.061)+float(i)*2.1)
                    -.5*sin(run_along*.027+float(i));
         vec2 screen=vec2(dFdx(lane),dFdy(lane));
         if(abs(lane)>1.3) continue;
         vec2 across=vec2(groundDy.z*screen.x-groundDx.z*screen.y,groundDx.x*screen.y-groundDy.x*screen.x)/inv;
         float run=length(across);
         if(run<.2||run>5.) continue;
         across/=run;
         vec2 along=vec2(-across.y,across.x);
         vec3 rut=anka_sand_ruts(lane,dot(at,along),1.66,i==0?1.:0.,pixelSize)*berm*back;
         lie+=across*rut.y+along*rut.z;
         sand.open*=1.+7.*rut.x;
       }
     }
     relief_shade=mix(1.,sand.shade,shore);
     relief_open=mix(1.,clamp(sand.open,0.,1.),shore);
     // Loose sand has no crust: less of the scan's own grain, more relief.
     duneGradient*=1.-.85*loose*shoreArt;
     duneGradient-=lie*shore/1.82;
     // Dry sand is paler, less red and far more even than the damp face.
     float tone=dot(land,vec3(.3,.59,.11));
     vec3 mean=textureLod(beach,sandUV,6.).rgb*vec3(2.13,2.22,2.42);
     vec3 pale=mix(mix(vec3(tone),land,.62),mean,.72)*vec3(1.34,1.38,1.47);
     // Coarse grains gather on ripple crests and darken them a little.
     pale*=1.-.07*sand.crest;
     // Above the last tide's line the face has dried to nearly that tone,
     // though it is still packed.
     vec3 firm=mix(land,pale*.9,.8*smoothstep(-.02,.24,surface-line));
     // Sand still damp from the last tide is darker and richer.
     firm=mix(firm,land*vec3(.8,.775,.74),moist);
     // Along that line lie the fines the water dropped: broken kelp, shell.
     float litterBand=(1.-smoothstep(.0,.08,abs(surface-line-.02)))*(1.-wetShore)*(1.-berm);
     if(litterBand>0.){
       // The pieces themselves are the strand's (coast.gd): the ground
       // only carries the stain they leave, heavier where they drifted.
       firm*=1.-litterBand*(.08+.08*smoothstep(.3,.6,anka_sand_patch(at,.61)));
     }
     // Fainter lines lower down, one for each wave that reached that far:
     // thin arcs of fines that meet in cusps, a finger wide on the ground
     // whatever the slope, each fading in and out along the beach.
     if(d<30.&&surface<line&&surface>line-.85&&wetShore<1.&&abs(inv)>1e-9){
       vec2 fallAt=vec2(groundDy.z*surfaceDx-groundDx.z*surfaceDy,groundDx.x*surfaceDy-groundDy.x*surfaceDx)/inv;
       float fall=clamp(length(fallAt),.05,.6);
       float marks=0.;
       for(int i=0;i<3;i++){
         float k=float(i);
         float lobe=dot(at,vec2(.8,.6))*(.52-.11*k)+5.*anka_sand_drift(at+k*17.3,13.);
         float reach=line-.19-.2*k+.075*abs(sin(lobe));
         float off=abs(surface-reach)/fall;
         marks+=(1.-smoothstep(.007,.022+pixelSize,off))*smoothstep(.3,.6,anka_sand_drift(at-k*9.1,4.+k));
       }
       firm*=1.-.13*min(marks,1.5)*(1.-wetShore)*(1.-smoothstep(10.,30.,d));
     }
     land=mix(land,mix(firm,pale,loose),shore);
   }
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
   SPECULAR=beachMask*mix(.44,.14,grade)+.2*film+.06*moist*shore;
   ROUGHNESS=mix(.93,.26,film)-.12*max(stamp,0.)-.1*moist*shore;
   if(wetShore>.001){
     // Split the browser post-light mix between native diffuse and emission.
     vec3 toEye=normalize(CAMERA_POSITION_WORLD-world);
     // REFLECTION
     float fade=gloss*reflection;
     ALBEDO*=1.-fade;
     // Wet sand mirrors the sky overhead and the sun's own colour. Both
     // are already in display units, so coastGain leaves them alone.
     vec3 mirror=anka_sky(reflected,true);
     mirror*=min(1.,3./max(.001,max(mirror.r,max(mirror.g,mirror.b))));
     // The hills hide the glow behind them.
     vec4 peaks=textureLod(skyline,vec2(.5+atan(reflected.x,reflected.z)/TAU,ridgeRow),0.)*.408;
     float peak=max(max(peaks.x,peaks.y),max(peaks.z,peaks.w));
     float behind=smoothstep(0.,.01,peak)*(1.-smoothstep(peak-.03,peak+.03,asin(clamp(reflected.y,0.,1.))));
     mirror=mix(mirror,ridgeLight,behind)*.72*fade;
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
 // Where the sand's own relief hides the sun the normal leans away from
 // it, which takes the sunlight and leaves the skylight in the shadow.
 if(relief_shade<1.){
   vec3 sunward=mat3(VIEW_MATRIX)*shoreSun;
   NORMAL=normalize(NORMAL-sunward*(1.-relief_shade)*max(dot(NORMAL,sunward),0.));
 }
 vec2 cover=anka_field_occlusion(env.x,env.y);
 // The sand's own relief closes off some of the sky.
 // A print a hand deep hides little of the sky: most of what it loses is sun.
 AO=cover.x*mix(1.,relief_open,.65);
 AO_LIGHT_AFFECT=cover.y;
}
