shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;

uniform sampler2D sky_texture : filter_nearest,source_color,repeat_enable;
uniform vec4 sky_modulate: source_color = vec4(1.0,1.0,1.0,1.0);
uniform int sky_projection:hint_enum("Screen-Space","Cylindrical","Panoramic") = 0;
uniform ivec2 tiling = ivec2(1, 1);
uniform vec2 offset = vec2(0.0, 0.0);
uniform bool transparent = false; // This is mainly here for layered backgrounds, akin to Hexen
uniform bool flip_sky = false;

group_uniforms Screen_Space_Projection;
uniform bool lock_aspect = false;
uniform float aspect_ratio = 1.3333333;
uniform vec2 fov = vec2(180.0, 90.0);

group_uniforms Cylindrical_Projection;
uniform float stretch:hint_range(0,0.5) = 0.5;
uniform bool repeat_vertically = false;

group_uniforms Fog;
uniform float fog_affect:hint_range(0,1) = 0.0;
global uniform bool fog_diminishing = false;
global uniform vec4 fog_modulate : source_color = vec4(0.0,0.0,0.0,1.0);
global uniform bool dither_fog = false;


group_uniforms Pausable_Shader_Time;
uniform bool use_pausable_time = true;
global uniform float pausable_time = 0.0;

group_uniforms Autoscroll;
uniform bool use_autoscroll = false;
uniform vec2 autoscroll_offset = vec2(0.0,0.0);
uniform float autoscroll_multipler = 1.0;

group_uniforms Palette_Globals;
uniform bool use_global_adapt = true;
uniform bool use_global_in = false;
uniform bool use_global_out = false;
group_uniforms Palette_Adapt;
uniform sampler2D adapt_palette: filter_nearest, source_color;
uniform int use_adapt_palette:hint_enum("Disabled", "Texture", "Post-modulate", "Texture + Post-modulate");
group_uniforms Palette_Swap;
uniform int use_palette_swap:hint_enum("Disabled", "Texture", "Post-modulate");
uniform sampler2D palette_in: filter_nearest, source_color;
uniform sampler2D palette_out: filter_nearest, hint_default_transparent, source_color;
uniform ivec2 palette_offset;

global uniform sampler2D global_adapt_palette: filter_nearest, source_color;
global uniform sampler2D global_palette_in: filter_nearest, source_color;
global uniform sampler2D global_palette_out: filter_nearest, source_color;

group_uniforms Palette_Scroll;
uniform bool use_palette_scroll = false;
uniform vec2 palette_scroll_speed;

group_uniforms Dither;
uniform bool use_global_dither = true;
uniform sampler2D dither_tex : repeat_enable,filter_nearest;
uniform float dither_scale = 1.0;
global uniform sampler2D global_dither_tex : repeat_enable,filter_nearest;
global uniform float global_dither_scale;

varying vec4 bg_coords;


vec3 palette_adapt(vec3 original_color){
	vec3 final_color = original_color;
	ivec2 palette_size = use_global_adapt ? textureSize(global_adapt_palette, 0):textureSize(adapt_palette, 0);
	float best_diff = 4.00;
	// Palette row scan
	for (int y = 0; y < palette_size.y; y += 1){// Palette column scan
		for (int x = 0; x < palette_size.x; x += 1){
			vec3 pal_pix = use_global_adapt ? texelFetch(global_adapt_palette, ivec2(x, y), 0).rgb : texelFetch(adapt_palette, ivec2(x, y), 0).rgb;
			// Slightly faster than distance()
			float this_diff = (
				abs(original_color.r - pal_pix.r) +
				abs(original_color.g - pal_pix.g) +
				abs(original_color.b - pal_pix.b));
			if (this_diff < best_diff){
				best_diff = this_diff;
				final_color = pal_pix.rgb;
			}
		}
	}
	return final_color;
}

vec3 palette_swap(vec3 original_color){
	float actual_time = use_pausable_time ? pausable_time : TIME;
	vec3 final_color = original_color;
	ivec2 palette_size = use_global_in ? textureSize(global_palette_in,0) : textureSize(palette_in,0);
	vec2 uv_offset = 1.0/vec2(palette_size);
	int x = 0;
	for (int x = 0; x < palette_size.x; x++){
		for (int y = 0; y < palette_size.y; y++) {
			vec2 palette_uv = vec2(float(x) + 0.5, float(y) + 0.5) * uv_offset;
			// Set palette offset properly and ensure it's modulated to the palette size
			vec2 pal_offset = vec2(mod(float(x + palette_offset.x), float(palette_size.x)),mod(float(y + palette_offset.y), float(palette_size.y)));
			vec2 pal_scroll_offset = pal_offset + vec2((palette_scroll_speed * actual_time));
			pal_offset = mix(pal_offset,pal_scroll_offset,float(use_palette_scroll));
			// Set new palette UV using the pal_offset and the uv_offset
			vec2 new_palette_uv = vec2(pal_offset.x + 0.5, pal_offset.y + 0.5) * uv_offset;
			
			vec4 old_color = use_global_in ? texture(global_palette_in, palette_uv) : texture(palette_in, palette_uv);
			vec4 new_color = use_global_out ? texture(global_palette_out, new_palette_uv) : texture(palette_out, new_palette_uv);
			// If you're offsetting palette: make sure no two colors on your palette index are the same! Original code used 0.0 but 0.01 has seemed to work better in this case
			float same_color = step(distance(final_color, old_color.rgb), 0.01);
			final_color = mix(final_color, new_color.rgb, same_color * float(new_color.a > 0.001));
		}
	}
	return final_color;
}

void vertex() {
	// Screenspace projection
	float y = atan(VIEW_MATRIX[0][2], VIEW_MATRIX[2][2]);
	float x = asin(VIEW_MATRIX[1][2]);
	bg_coords.xy = vec2(y * -0.5, x) / PI;
	bg_coords.y += 0.5;
	bg_coords.w = fov.y / 180.0;
	bg_coords.z = !lock_aspect ? fov.x / 360.0 : VIEWPORT_SIZE.x / (VIEWPORT_SIZE.y * aspect_ratio) * bg_coords.w;
	//Keep background centered vertically when FOV changes
	bg_coords.y *= bg_coords.w > 1.0 ? 0.0 : 1.0 - bg_coords.w;
}

vec2 panoramic_projection(vec3 view_dir,vec2 uv_offset){
	float longitude = atan(view_dir.x, view_dir.z);
	float latitude = acos(clamp(view_dir.y, -1.0, 1.0));
	return vec2((longitude + PI) / (2.0 * PI) + (0.0/360.0),-(latitude / PI)) + uv_offset;
}
vec2 cylindrical_projection(vec3 view_dir, vec2 uv_offset){
	float y_center = 0.55 * (1.0 - (stretch * 2.0));
	vec2 uv = vec2(0.5 + atan(-view_dir.z,-view_dir.x)/(2.0 * PI),(stretch + view_dir.y * (1.0-stretch)) + y_center);
	uv.x = uv.x + uv_offset.x;
	// Offset on the y-axis is disabled when repeat vertically is off
	uv.y = !repeat_vertically ? clamp(uv.y,0.001,0.999) : uv.y + uv_offset.y;
	return uv;
}
void fragment() {
	vec3 view_dir = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).rgb;
	float actual_time = use_pausable_time ? pausable_time : TIME;
	float x_dir = (sky_projection <= 1) ? -1.0 : 1.0;
	vec2 final_offset = vec2(offset.x * x_dir, offset.y);
	final_offset += use_autoscroll ? vec2(autoscroll_offset.x * x_dir, autoscroll_offset.y) * vec2(autoscroll_multipler) * vec2(actual_time) : vec2(0.0);
	vec2 uv = (SCREEN_UV + final_offset) * bg_coords.zw + bg_coords.xy;
	uv = (sky_projection == 2) ? panoramic_projection(view_dir,final_offset) : uv;
	uv = (sky_projection == 1) ? cylindrical_projection(normalize(view_dir),final_offset) : uv;
	uv.x = (flip_sky) ? -uv.x : uv.x;
	uv *= vec2(tiling);
	vec4 tex = texture(sky_texture, uv);
	tex.rgb = (use_adapt_palette == 1 || use_adapt_palette >= 4) ? palette_adapt(tex.rgb) : tex.rgb;
	tex.rgb = (use_palette_swap == 1) ? palette_swap(tex.rgb) : tex.rgb;
	tex *= sky_modulate;
	tex.rgb = (use_adapt_palette >= 2) ? palette_adapt(tex.rgb) : tex.rgb;
	tex.rgb = (use_palette_swap >= 2) ? palette_swap(tex.rgb) : tex.rgb;
	// Handle dithered transparency
	ivec2 dither_size = use_global_dither ? textureSize(global_dither_tex, 0) : textureSize(dither_tex, 0);
	float target_dither_scale = use_global_dither ? global_dither_scale : dither_scale;
	vec2 f_dither_size = vec2(1.0 / float(dither_size.x), 1.0 / float(dither_size.y)) * vec2(1.0 / target_dither_scale);
	vec2 dither_uv = FRAGCOORD.xy * f_dither_size;
	float dither_threshold = use_global_dither ? texture(global_dither_tex, dither_uv).r : texture(dither_tex, dither_uv).r;
	if ((tex.a < 0.001 || tex.a < dither_threshold) && transparent) {
		discard;
	}
	if (fog_diminishing){
		tex.rgb = dither_fog ? mix(tex.rgb,fog_modulate.rgb,float(!(fog_affect < 0.001 || fog_affect < dither_threshold))): mix(tex.rgb,fog_modulate.rgb,fog_affect);
	}
	ALBEDO = tex.rgb;
}
