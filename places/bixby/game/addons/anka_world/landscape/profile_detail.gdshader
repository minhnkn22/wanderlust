shader_type spatial;
render_mode cull_back;
// UV runs out from the centre of the wall and down from the eave.
// UV2 gives the signed bay pitch (+ on the street), and the clear height at the centre.
// A zero pitch is solid trim or roof. All colours in corners and recipes are linear.
#include "../lighting/air.gdshaderinc"
#include "../weather/wet.gdshaderinc"
#include "profile_windows.gdshaderinc"
uniform sampler2D recipes : filter_nearest, repeat_disable;
uniform sampler2D cladding : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec2 repeats = vec2(0.5);
uniform vec2 plaster_scale = vec2(0.5);
uniform vec3 wood_mean = vec3(1.0);
uniform vec3 plaster_mean = vec3(1.0);
varying vec3 place;
varying vec3 facing;
varying vec4 trim;
varying vec4 framing;
varying vec3 paint;
varying vec4 opening;
varying float arched;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	int row = abs(UV2.x) < 0.001 ? 0 : int(round(COLOR.a * 255.0));
	trim = texelFetch(recipes, ivec2(0, row), 0);
	framing = texelFetch(recipes, ivec2(1, row), 0);
	paint = texelFetch(recipes, ivec2(2, row), 0).rgb;
	arched = texelFetch(recipes, ivec2(4, row), 0).a;
	opening = texelFetch(recipes, ivec2(3, row), 0) * vec4(5.0, 4.0, 2.0, 1.0);
}

float closed_rect(vec2 gap, float feather) {
	return 1.0 - smoothstep(-feather, feather, max(gap.x, gap.y));
}

// How far outside an opening a point lies, across and up. With an arch its head is half a circle.
vec2 beyond(vec2 at, vec2 size, bool arch) {
	vec2 gap = abs(at) - size * .5;
	float spring = (size.y - size.x) * .5;
	if (arch && at.y > spring) gap.x = length(vec2(at.x, at.y - spring)) - size.x * .5;
	return gap;
}

void fragment() {
	float pixel = max(length(fwidth(UV)) * 0.4, 0.002);
	vec3 grain = texture(plaster, UV * plaster_scale).rgb / max(plaster_mean,vec3(.01));
	vec3 boards = texture(cladding, UV * repeats).rgb / max(wood_mean,vec3(.01));
	vec3 base = COLOR.rgb * mix(vec3(1.0), clamp(grain,vec3(0.34),vec3(1.87)), 0.55);
	float glass = 0.0;
	vec3 glow = vec3(0.0);
	if (abs(UV2.x) > 0.001) {
		bool front = UV2.x > 0.0;
		int kind = int(round(framing.a * 255.0));
		float bay = abs(UV2.x);
		float storeys = max(1.0, floor(UV2.y / 3.15 + 0.35));
		float pitch = UV2.y / storeys;
		float altitude = UV2.y - UV.y;
		float floor_no = floor(altitude / pitch);
		float column = floor(UV.x / bay + 0.5);
		float offset_x = UV.x - column * bay;
		float x = abs(offset_x);
		float y = altitude - floor_no * pitch;
		float above = 1.0 - smoothstep(-0.025, 0.045, altitude);
		float shade = anka_wet_dice(vec2(column, floor_no) + COLOR.rg * 91.3);
		bool bottom = floor_no == 0.0;
		bool door = front && bottom && abs(column) < 0.5;
		bool studio = kind == 3;
		bool display = front && bottom && (kind == 2 || studio);
		bool shutter = bottom && front && ((kind == 0 && column == -1.0 && bay > 2.58) || (kind == 4 && !door));
		bool solid = (door && !display && !studio) || shutter;

		vec3 planks = COLOR.rgb * mix(vec3(1.0), clamp(boards,vec3(0.16),vec3(2.7)), .66);
		base = mix(base, planks, trim.a);
		// A water table and a cast base stay visible below an uphill doorway.
		float plinth = 1.0 - smoothstep(.14 - pixel, .19 + pixel, altitude);
		base = mix(base, mix(COLOR.rgb, vec3(.18,.17,.15), .58) * clamp(grain,vec3(.45),vec3(1.6)), plinth);
		float lower_shadow = 0.72 + 0.28 * smoothstep(0.0, .58, max(altitude,0.0));
		float upper_shadow = 0.52 + 0.48 * smoothstep(0.0,.49,UV.y);
		base *= lower_shadow * upper_shadow;
		float fascia = 1.0 - smoothstep(.075 - pixel, .075 + pixel, UV.y);
		base = mix(base, trim.rgb * .73, fascia);
		// Cast reveals, a continuous lintel on a shop and the floor bands
		// on larger buildings. Leave the domestic plaster uninterrupted.
		if (kind == 1 || studio || display) {
			float ledge = smoothstep(pitch-.21-pixel, pitch-.21+pixel, y);
			float line = smoothstep(pitch-.38-pixel, pitch-.38+pixel, y);
			base = mix(base,studio ? framing.rgb : trim.rgb,ledge*.8);
			base *= 1.0 - line * (1.0-ledge) * .49;
		}
		// The same sill, head and bay measurements fit complete floors on this elevation.
		float w = min(.81 * bay, opening.x);
		float h = min(.67 * pitch, opening.y);
		float sill = min(opening.z, pitch - h - .28);
		if (studio) {
			w = .88 * bay;
			h = .66 * pitch;
			sill = .18 * pitch;
		} else if (kind == 4) {
			w = .72 * bay;
			h = min(.35 * pitch,1.18);
			sill = .8 * pitch - h;
		}
		if (display) {
			w = .92 * bay;
			h = min(2.56, .79 * pitch);
			sill = .21;
		}
		if (door || shutter) {
			w = min(.89 * bay, shutter ? 3.40 : (display || studio ? 2.07 : 1.10));
			h = min(.88 * pitch, (display || studio) ? 2.77 : (shutter ? 2.34 : 2.15));
			sill = 0.0;
		}
		vec2 pane = vec2(offset_x, y-sill-h*.5);
		bool arch = arched > .5 && !shutter && !display && h > w * .7;
		vec2 gap = beyond(pane, vec2(w, h), arch);
		float close = 1.0 - smoothstep(.5,1.6,pixel);
		float visible_wall = (1.0 - above) * close;
		float rim = closed_rect(gap - .107,pixel) * visible_wall;
		vec3 normal = normalize(facing);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
		// The fixed reveal frames an inset opening. The back rail and its
		// glass are seen through the same opening at a glancing angle.
		vec2 tangent = vec2(dot(eye,cross(normal,vec3(0.,1.,0.))),eye.y);
		float depth = door ? .18 : (display ? .11 : .074);
		vec2 back = pane - depth * tangent / max(.23,dot(normal, eye));
		vec2 space = beyond(back, vec2(w, h), arch);
		float frame = closed_rect(gap - .033,pixel) * visible_wall;
		float inside = frame * closed_rect(space + .042,pixel);
		float shadow = closed_rect(vec2(gap.x-.14,abs(pane.y+.12)-h*.5-.13),pixel) * visible_wall;
		base *= 1.0 - .42 * shadow;
		base = mix(base,trim.rgb * mix(.89,1.18,step(pane.y,-h*.5)),rim);
		base = mix(base,framing.rgb,frame);
		base *= 1.0 - .61 * frame * (1.0-closed_rect(space,pixel));
		float back_y = back.y + h*.5 + sill;
		if (solid) {
			float line = shutter ? .355 : .59;
			float gap_y = abs(fract(back_y / line + .5)-.5)*line;
			float groove = 1.0 - smoothstep(.009 - pixel,.009 + pixel,gap_y);
			vec3 panel = shutter ? mix(trim.rgb, COLOR.rgb,.44) : paint;
			panel *= mix(vec3(1.0),clamp(boards,vec3(.5),vec3(1.75)),.23);
			panel *= .89 - groove * .46;
			if (!shutter) {
				float inset = closed_rect(abs(back) - vec2(w*.32,h*.36), pixel);
				panel *= mix(.78,1.07,inset);
				float handle = closed_rect(vec2(abs(back.x-.32)-.09,abs(back_y-1.03)-.025),pixel);
				panel = mix(panel,vec3(.52,.48,.36),handle);
			} else {
				float hatch = closed_rect(abs(vec2(abs(back.x)-.21*w, back_y-.77*h))-vec2(.145*w,.105),pixel);
				panel = mix(panel,vec3(.039,.057,.064),hatch);
			}
			base = mix(base,panel,inside);
		} else {
			// Reflected sky brightens upward. Individual shades vary in height
			// and colour. Fade the narrow mullions before they shimmer.
			float middle = smoothstep(.036-pixel, .036+pixel, abs(back.x));
			float top = smoothstep(.032-pixel, .032+pixel, abs(back.y-h*.27));
			float bars = middle * ((display || studio || kind == 4) ? top : 1.0);
			if (opening.a > .5 && !door) {
				bars = smoothstep(.038-pixel, .038+pixel, abs(back.y));
				bars *= smoothstep(.018-pixel,.018+pixel,abs(abs(back.x)-w*.174));
			}
			glass = inside * mix(1.0, bars, 1.0-smoothstep(.06,.22,pixel));
			float rim_light = pow(1.0 - clamp(dot(eye, normal),0.0,1.0),3.0);
			vec3 reflection = reflect(-eye,normal);
			float sky = smoothstep(-.022,.13,reflection.y);
			vec3 pane_tone = mix(vec3(.017,.027,.030),vec3(.082,.15,.206),sky);
			pane_tone *= .35 + shade * .88;
			pane_tone += vec3(.052,.07,.092) * rim_light;
			float blind = smoothstep(.10 + 1.33*shade-pixel,.14 + 1.33*shade+pixel,(back_y-sill)/h);
			if (!display && !door) pane_tone = mix(pane_tone,trim.rgb*.42,blind*.81);
			pane_tone *= .43 + .57 * smoothstep(0.0,.16,min(-space.x,sill+h-back_y));
			if (door) {
				float pull = closed_rect(abs(vec2(abs(back.x)-.12,back_y-1.07))-vec2(.028,.246),pixel);
				pane_tone = mix(pane_tone,trim.rgb,pull);
			}
			base = mix(base,pane_tone,glass);
			float clear = (display || door) ? 1.0 : (1.0 - .65 * blind);
			float curtain = .63 + .37 * smoothstep(.02, .45, 1.0 - abs(back.x)/max(.5*w,.01));
			float recess = .46 + .54 * smoothstep(0.0, .23, min(-space.x, sill+h-back_y));
			glow = anka_window_glow(vec2(column, floor_no), COLOR.rg, normal.xz, display, glass * clear * curtain * recess);
		}
	} else if (UV2.y < -.5) {
		// Roofing uses the caller's measured roof tone, separate from trim.
		base = COLOR.rgb * mix(vec3(1.0),clamp(grain,vec3(.55),vec3(1.5)),.48);
		if (UV2.y < -1.5) {
			// Half round tiles in rows down the fall, no two of quite the same clay.
			vec2 tile = vec2(UV.x / .29, UV.y / .41);
			float round_ = abs(fract(tile.x) - .5) * 2.0;
			float seen = (1. - smoothstep(.04, .16, max(fwidth(UV.x), fwidth(UV.y))));
			float clay = anka_wet_dice(floor(tile) + COLOR.rg * 57.1);
			base *= mix(.86, (1.12 - .55 * round_ * round_) * (1.0 - .22 * smoothstep(.82, .97, fract(tile.y))), seen) * (1.0 + .30 * (clay - .5) * seen);
			base *= .93 + .14 * anka_wet_noise(UV * .9);
		}
	}
	float rough = mix(.83,.21,glass);
	float shine = mix(.26,.63,glass);
	anka_wet_look(anka_wet_water(place, normalize(facing), 0.0), base, rough, shine);
	ALBEDO = base;
	ROUGHNESS = rough;
	SPECULAR = shine;
	EMISSION = glow;
	FOG = anka_air(place, CAMERA_POSITION_WORLD);
}
