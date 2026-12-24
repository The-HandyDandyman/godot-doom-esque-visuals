shader_type canvas_item;

uniform sampler2D screen_texture: hint_screen_texture, filter_nearest;

group_uniforms Palette_Globals;
uniform bool use_global_adapt = false;
uniform bool use_global_in = false;
uniform bool use_global_out = false;

group_uniforms Palette_Adapt;
uniform sampler2D adapt_palette: filter_nearest, source_color;
uniform bool use_adapt_palette = true;

group_uniforms Palette_Swap;
uniform bool use_palette_swap = true;
uniform sampler2D palette_in: filter_nearest, source_color;
uniform sampler2D palette_out: filter_nearest, hint_default_transparent, source_color, repeat_enable;
uniform ivec2 palette_offset;

group_uniforms Palette_Scroll;
uniform bool use_palette_scroll = false;
uniform vec2 palette_scroll_speed;

group_uniforms Pausable_Shader_Time;
uniform bool use_pausable_time = true;
global uniform float pausable_time = 0.0;

global uniform sampler2D global_adapt_palette: filter_nearest, source_color;
global uniform sampler2D global_palette_in: filter_nearest, source_color;
global uniform sampler2D global_palette_out: filter_nearest, hint_default_transparent, source_color, repeat_enable;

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

void fragment() {
	vec3 scr_pix = texture(screen_texture, SCREEN_UV).rgb;
	scr_pix = use_adapt_palette ? palette_adapt(scr_pix) : scr_pix;
	scr_pix = use_palette_swap ? palette_swap(scr_pix) : scr_pix;
	COLOR.rgb = scr_pix;
}
