shader_type spatial;
render_mode cull_back, diffuse_lambert;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
// All ground of a section of a town in one surface: tools/streets with "sheet". UV.x says what a triangle is, a photograph from above how worn, patched or dry it is there, and this what an eye close by sees of it.
uniform sampler2D colours : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;     // alpha: how far it is to the middle of a lane, of `rut` metres
uniform float rut = 2.;
uniform bool photographed = false;
uniform vec3 place = vec3(0., 0., 64.);     // corner of the section and its size
uniform vec2 along = vec2(1., 0.);          // how its streets run
uniform int kinds[32];                      // 0 asphalt, 1 concrete, 2 kerb, 3 open ground, 4 paint, 5 steel, 6 lanes of concrete
uniform vec3 tints[32];                     // in linear light: of paint its own colour, of the rest what it has where there is no photograph
uniform vec3 light[32];                     // how much of the photograph's colour each kind has
uniform sampler2D grain : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;     // a scan of asphalt, `metres.x` across
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;      // a scan of concrete, `metres.y` across
uniform sampler2D cracks : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;                  // tools/streets/cracks.py: cracks, seams that were sealed, patches; `metres.z` across
uniform vec3 metres = vec3(.9, 1.6, 24.);
uniform vec3 means = vec3(.17, .4, .5);     // of grain and slab, in linear light
uniform float joints = 1.52;                // metres between those of a pavement: five feet
uniform vec2 lanes = vec2(4.57, 3.66);      // and of lanes of concrete, along them and across: fifteen feet and twelve
// tools/streets/gardens.py: how far it is to the edge of a lawn, a bed and paved ground, `yard_reach` metres to either side of a half.
uniform sampler2D yards : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool gardened = false;
uniform float yard_reach = 1.;
uniform vec3 turf = vec3(.075, .125, .028);
uniform vec3 mulch = vec3(.115, .09, .066);
uniform float rim = 0.;                     // how much of the scan at each edge is a joint of its own, a share of its width: that is never shown
uniform float age = 1.;
varying flat int what;
varying vec2 p;
varying float high;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen_as_light(vec4 c) { return to_linear(c.rgb); }
vec3 as_asked(vec3 c) { return to_srgb(c); }
#else
vec3 seen_as_light(vec4 c) { return c.rgb; }
vec3 as_asked(vec3 c) { return c; }
#endif

// The scan there and back again, without its edges: no seam and no joint that it brought along.
vec2 inside(vec2 q) { return rim > 0. ? .5+(abs(fract(q/(metres.y*2.))*2.-1.)-.5)*(1.-2.*rim) : q/metres.y; }

// A leaf here and there that fell: its colour, and how much of the ground it covers. `much` is the share of the squares of a hand's breadth that have one. From afar they are a tone.
vec4 fallen(vec2 at, float much) {
	vec2 cell = floor(at/.17);
	vec4 dice = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)), dot(cell, vec2(67.3, 214.6))))*43758.5453);
	vec2 to = at-(cell+.25+.5*dice.xy)*.17;
	float turn = dice.z*6.2832, wide = fwidth(at.x)+fwidth(at.y);
	to = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)))*to;
	float size = .016+.016*dice.x, form = length(to*vec2(1., 2.1+dice.y))/size;
	float here = step(dice.w, much)*(1.-smoothstep(1.-min(wide/size, 1.), 1.+min(wide/size, 1.), form));
	here = mix(here, much*.05, smoothstep(.02, .07, wide));
	return vec4(mix(vec3(.16, .085, .03), vec3(.3, .2, .07), dice.y)*(.6+.7*dice.z), here);
}

// Grass from above, a step away: tufts, patches of a drier green, and a place here and there that is trodden bare.
vec3 grass_of(vec3 green, float fine, float tufts, float patchy, float broad) {
	vec3 c = green*mix(.62, 1.42, smoothstep(.5, 1.5, tufts))*mix(vec3(1.3, 1.08, .8), vec3(.84, .94, .92), smoothstep(.75, 1.25, patchy));
	return mix(c, mulch*1.45*mix(.7, 1.3, fine*.5), age*.7*smoothstep(1.22, 1.5, patchy*.45+broad*.45+fine*.15));
}

vec3 soil_of(float fine, float broad) { return mulch*mix(.5, 1.6, smoothstep(.5, 1.5, fine))*mix(.75, 1.25, broad*.5); }

void vertex() {
	what = int(UV.x+.5);
	p = VERTEX.xz;
	high = NORMAL.y;
}

void fragment() {
	int kind = kinds[what];
	vec3 tint = tints[what];
	vec2 q = vec2(dot(p, along), dot(p, vec2(-along.y, along.x)));
	vec4 above = texture(colours, (p-place.xy)/place.z);
	vec3 below = photographed ? seen_as_light(above)*light[what] : kind == 4 ? tints[0] : tint;
	float fine = seen_as_light(texture(grain, p/metres.x)).g/means.x;
	float broad = seen_as_light(texture(grain, (p.yx*mat2(vec2(.8, .6), vec2(-.6, .8)))/(metres.x*3.7))).g/means.x;
	vec3 worn = texture(cracks, q/metres.z).rgb;
	vec2 bumps = (texture(relief, p/metres.x).rg*2.-1.);
	vec3 c;
	float rough = .86, shine = .4, bumpy = .7, planted = 0.;
	if (kind == 0 || kind == 4) {
		c = below*mix(1., fine, .8)*mix(1., broad, .3);
		c *= 1.-age*(.55*worn.r+.42*worn.g);
		c *= 1.+age*(worn.b-.5)*.34;
		// Tyres polish two tracks of a lane and leave rubber there, engines drip between them. Neither is even along the way. Between the lanes the stones stay pale.
		float off = above.a*rut, near = 1.-smoothstep(.90, 1., above.a), blot = seen_as_light(texture(grain, vec2(q.x/19., q.y/5.3))).g/means.x;
		float beside = (off-.80)/.30, track = exp(-beside*beside), drip = exp(-pow(off/.24, 2.))*smoothstep(.55, 1.35, blot);
		c *= 1.+age*(.10-.30*track*mix(.55, 1.15, clamp(blot*.6, 0., 1.))-.34*drip)*near;
		track *= near;
		rough -= .10*track;
		if (kind == 4) {
			// Tyres and sun take it from the tops of the stones first, and a crack goes through it.
			float gone = smoothstep(.95, 1.75, fine*.55+broad*.75+worn.r*.6+.22*track);
			c = mix(tint*mix(1., fine, .25), c, clamp(gone*age+.10, 0., .92));
			rough = .7;
		}
	} else if (kind == 1 || kind == 2 || kind == 6) {
		vec3 stone = seen_as_light(texture(slab, inside(q)))/means.y;
		c = below*mix(vec3(1.), stone, .75)*mix(1., broad, .16);
		if (kind != 2) {
			vec2 slabs = kind == 6 ? lanes : vec2(joints);
			vec2 j = abs(fract(q/slabs)-.5)*slabs, w = fwidth(q)*.7+.006;
			vec2 cut = smoothstep(slabs*.5-.006-w, slabs*.5-.002, j)*min(vec2(1.), .012/w);
			c *= 1.-.55*max(cut.x, cut.y);
			c *= 1.-.35*worn.r;
			// Rubber and oil lie on what is driven on.
			if (kind == 6) c *= mix(1., .72+.28*broad, .75)*(1.-.22*worn.g);
			// No slab is as old as the next one.
			c *= .90+.17*fract(sin(dot(floor(q/slabs), vec2(12.99, 78.23)))*43758.5);
			if (kind == 1) {
				// Years of rain and shoes: dark blots a stride wide, paler where it is walked on, dirt that stays in the joints, black spots of gum.
				float blot = seen_as_light(texture(grain, q/5.7)).g/means.x, stain = seen_as_light(texture(grain, q.yx/2.3+.37)).g/means.x;
				c *= mix(vec3(1.), vec3(.70, .67, .62), age*.75*(1.-smoothstep(.55, 1.05, blot*.6+stain*.4)));
				vec2 dirt = smoothstep(slabs*.5-.10, slabs*.5, j);
				c *= 1.-.16*age*max(dirt.x, dirt.y)*clamp(stain, 0., 1.4);
				vec2 gum = floor(p/.33);
				float spot = fract(sin(dot(gum, vec2(41.3, 289.1)))*43758.5);
				c *= 1.-.38*step(.93, spot)*(1.-smoothstep(.012, .02+fwidth(p.x)*.7, length(p-(gum+.3+.4*fract(spot*vec2(91., 57.)))*.33)))*(1.-smoothstep(.01, .03, fwidth(p.x)));
				vec3 edge = vec3(-1.);
				if (gardened) edge = (texture(yards, (p-place.xy)/place.z).rgb-.5)*2.*yard_reach;
				vec4 leaf = fallen(p, .05*smoothstep(.8, 1.5, broad+blot*.4)+.16*smoothstep(-.7, -.1, max(edge.r, edge.g)));
				if (max(edge.r, edge.g) > -.6) {
					// The strip between the kerb and those who walk. Soil and clippings lie on the stone beside it.
					float tufts = mix(fine, broad, .6), ragged = (tufts-1.)*.05, soft = fwidth(p.x)+fwidth(p.y)+.012;
					float lawn = smoothstep(-soft, soft, edge.r+ragged), bed = smoothstep(-soft, soft, edge.g+ragged);
					c *= 1.-.3*smoothstep(-.22, 0., max(edge.r, edge.g));
					c = mix(c, soil_of(fine, broad), bed);
					c = mix(c, grass_of(turf, fine, tufts, seen_as_light(texture(grain, p/11.)).g/means.x, broad), lawn);
					planted = max(lawn, bed);
				}
				c = mix(c, leaf.rgb, leaf.a*(1.-.4*planted));
			}
		} else if (high < .5) c *= mix(.55, 1., smoothstep(0., .07, fract(UV.y+.5)))*.92;
		bumpy = mix(.5, 1.5, planted); rough = .9; shine = mix(.3, .12, planted);
	} else if (kind == 3) {
		// Of open ground the photograph says whether something grows there, whether it is paved, or bare.
		float sum = (below.r+below.g+below.b)/(photographed ? max(light[what].g, .1) : 1.);
		float grows = smoothstep(.02, .10, (2.*below.g-below.r-below.b)/max(below.r+below.g+below.b, .01));
		float paved = (1.-grows)*smoothstep(.8, 1.15, sum)*(1.-smoothstep(.10, .22, (below.r-below.b)/max(below.r+below.g+below.b, .01)));
		float tufts = mix(fine, broad, .6);
		vec3 wild = below*mix(vec3(.62, .68, .5), vec3(1.42, 1.36, 1.05), smoothstep(.55, 1.5, tufts))*mix(1., fine, .5);
		vec3 bare = below*mix(vec3(1.16, 1.06, .88), vec3(.74, .75, .72), smoothstep(.6, 1.5, broad))*mix(1., fine, .8);
		c = mix(mix(bare, wild, grows), below*mix(1., seen_as_light(texture(slab, inside(q))).g/means.y, .8)*(1.-.3*worn.r), paved);
		if (gardened) {
			// A pool or a blue cover on the photograph would lie there as blue ground.
			c.b = min(c.b, max(c.r, c.g)*1.04);
			below.b = min(below.b, max(below.r, below.g)*1.04);
			vec3 edge = (texture(yards, (p-place.xy)/place.z).rgb-.5)*2.*yard_reach;
			// Blades and crumbs hang over an edge, stone is cut straight.
			float ragged = (tufts-1.)*.07, soft = fwidth(p.x)+fwidth(p.y)+.012;
			float lawn = smoothstep(-soft, soft, edge.r+ragged), bed = smoothstep(-soft, soft, edge.g+ragged), stone = smoothstep(-soft, soft, edge.b);
			float patchy = seen_as_light(texture(grain, p/11.)).g/means.x;
			vec3 grass = grass_of(mix(turf, below*vec3(1.02, 1.1, .82), .3), fine, tufts, patchy, broad);
			vec3 soil = soil_of(fine, broad);
			vec3 flags = mix(vec3(.33, .315, .285), below, .25)*mix(vec3(1.), seen_as_light(texture(slab, inside(q)))/means.y, .75)*mix(1., broad, .14)*(1.-.35*worn.r);
			vec2 slabs = vec2(joints*2.), j = abs(fract(q/slabs)-.5)*slabs, w = fwidth(q)*.7+.006;
			vec2 cut = smoothstep(slabs*.5-.006-w, slabs*.5-.002, j)*min(vec2(1.), .012/w);
			flags *= 1.-.5*max(cut.x, cut.y);
			c = mix(c, soil, bed);
			c = mix(c, grass, lawn);
			// Where a slab lies in a garden, soil has washed against it.
			c = mix(c*(1.-.35*smoothstep(-.16, 0., edge.b)*(1.-stone)), flags, stone);
			paved = max(paved*(1.-max(lawn, bed)), stone);
			vec4 leaf = fallen(p, .30*bed+.07*lawn+.05*stone);
			c = mix(c, leaf.rgb, leaf.a*(1.-.5*lawn));
		}
		bumpy = mix(1.5, .3, paved); rough = .97; shine = .12;
	} else {
		c = tint*mix(1., broad, .3);
		rough = .35; shine = .8; bumpy = .1;
		METALLIC = .6;
	}
	if (high > .5) {
		vec3 n = vec3(bumps.x, 0., bumps.y)*bumpy*.8;
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*n);
	}
	ALBEDO = as_asked(clamp(c, 0., 1.));
	ROUGHNESS = rough;
	SPECULAR = shine;
}
