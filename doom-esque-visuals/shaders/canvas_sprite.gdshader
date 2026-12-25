shader_type canvas_item;

uniform vec4 secondary_modulate: source_color = vec4(1.0,1.0,1.0,1.0);
// This is legit just here so palette swapping prior to using modulate is possible
group_uniforms Dither;
uniform bool use_global_dither = true;
uniform sampler2D dither_tex : repeat_enable,filter_nearest;
uniform float dither_scale = 1.0;
global uniform sampler2D global_dither_tex : repeat_enable,filter_nearest;
global uniform float global_dither_scale;

group_uniforms Pausable_Shader_Time;
uniform bool use_pausable_time = true;
global uniform float pausable_time = 0.0;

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
	float actual_time = mix(TIME,pausable_time,float(use_pausable_time));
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

void fragment() {
	COLOR.rgb = (use_adapt_palette == 1 || use_adapt_palette >= 4) ? palette_adapt(COLOR.rgb) : COLOR.rgb;
	COLOR.rgb = (use_palette_swap == 1) ? palette_swap(COLOR.rgb) : COLOR.rgb;
	COLOR *= secondary_modulate;
	COLOR.rgb = (use_adapt_palette >= 2) ? palette_adapt(COLOR.rgb) : COLOR.rgb;
	COLOR.rgb = (use_palette_swap >= 1) ? palette_swap(COLOR.rgb) : COLOR.rgb;
	vec2 uv = UV / TEXTURE_PIXEL_SIZE;
	// Handle dithered transparency
	ivec2 dither_size = ivec2(mix(vec2(textureSize(dither_tex, 0)),vec2(textureSize(global_dither_tex, 0)),float(use_global_dither)));
	float target_dither_scale = mix(dither_scale,global_dither_scale,float(use_global_dither));
	vec2 f_dither_size = vec2(1.0 / float(dither_size.x), 1.0 / float(dither_size.y)) * vec2(1.0 / target_dither_scale);
	vec2 dither_uv = FRAGCOORD.xy * f_dither_size;
	float dither_threshold = mix(texture(dither_tex, dither_uv).r, texture(global_dither_tex, dither_uv).r, float(use_global_dither));
	if (COLOR.a < 0.001 || COLOR.a < dither_threshold) {
		discard;
	}
}
