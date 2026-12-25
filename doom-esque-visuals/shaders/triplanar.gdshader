shader_type spatial;
render_mode unshaded, cull_disabled; // Since this is set to cull_disabled, it will render both sides in most situations

uniform float blend_sharpness = 4.0;
uniform bool render_front = true;
uniform bool render_back = true;

group_uniforms Dither;
uniform bool use_global_dither = true;
uniform sampler2D dither_tex : repeat_enable,filter_nearest;
uniform float dither_scale = 1.0;
global uniform sampler2D global_dither_tex : repeat_enable,filter_nearest;
global uniform float global_dither_scale;


group_uniforms Texture;

uniform sampler2D texture_albedo:source_color,filter_nearest; 
uniform vec4 modulate : source_color = vec4(1.0,1.0,1.0,1.0);
uniform float tile_scale = 1.0;
uniform vec2 texture_offset;
uniform int rotation_degrees:hint_range(-360,360);

// if the texture is displaying flipped, use this to fix it up!
uniform bool fix_back = false; // Fix_back is mainly recommended for walls, it isn't really needed for floors and ceilings
uniform bool flip_texture = false;
uniform bool tex_world_pos = true;

group_uniforms Mask;
uniform sampler2D mask_texture:source_color,filter_nearest; 
uniform float mask_scale = 1.0;
uniform vec2 mask_offset;
uniform int mask_rotation:hint_range(-360,360);

uniform bool mask_back_flip = false;
uniform float mask_intensity:hint_range(0.0,1.0) = 0.0;
uniform bool mask_world_pos = true;

group_uniforms Overlay;
uniform sampler2D overlay_texture:source_color,filter_nearest,hint_default_transparent; 
uniform vec4 overlay_modulate : source_color = vec4(1.0,1.0,1.0,1.0);
uniform float overlay_scale = 1.0;
uniform vec2 overlay_offset;
uniform int overlay_rotation:hint_range(-360,360);
uniform bool flip_overlay = false;
uniform bool backflip_overlay = false;
uniform bool overlay_world_pos = true;
uniform int front_mask_overlay:hint_enum("Ignore Mask","Follow Mask","Invert Mask");
uniform bool use_back_mask_overlay = false;
uniform int back_mask_overlay:hint_enum("Ignore Mask","Follow Mask","Invert Mask");

group_uniforms Lightmap_General;
uniform sampler2D lightmap:hint_default_white,filter_nearest,repeat_disable;
uniform int use_lightmap:hint_enum("Disabled","Enabled","Global") = 2;
uniform int use_lightmap_type:hint_enum("World-Space","ID Lookup");
instance uniform int sector_id;
group_uniforms Worldspace_Lightmap;
uniform vec2 lightmap_size = vec2(1.0);
uniform vec2 lightmap_origin = vec2(0.0);
global uniform sampler2D global_lightmap:hint_default_white,filter_nearest,repeat_disable;
global uniform vec2 global_lightmap_size;
global uniform vec2 global_lightmap_origin;


group_uniforms LightMask;
uniform sampler2D light_mask:hint_default_black,filter_nearest;
uniform float light_mask_strength:hint_range(0.0,1.0) = 1.0;
uniform bool follow_overlay_uv = false;

group_uniforms Light_Diminishing;
global uniform bool light_diminishing = false;
global uniform float light_min_diminish = 0.0;
global uniform float light_max_diminish = 4.0;
global uniform float light_diminish_curve = 1.0;
global uniform bool radial_diminish = false;
global uniform bool color_banding = false;
uniform sampler2D diminish_map:hint_default_white,filter_nearest,repeat_disable;
global uniform sampler2D global_diminish_map:hint_default_white,filter_nearest,repeat_disable;
global uniform int color_bands = 32;
global uniform bool dither_fog = false;
global uniform bool fog_diminishing = false;
global uniform vec4 fog_modulate : source_color = vec4(0.0,0.0,0.0,1.0);
global uniform float fog_min_diminish = 0.0;
global uniform float fog_max_diminish = 4.0;
global uniform float fog_diminish_curve = 1.0;

group_uniforms Pausable_Shader_Time;
uniform bool use_pausable_time = true;
global uniform float pausable_time = 0.0;

group_uniforms Flat_Warping;
uniform float warp_speed: hint_range(0.0, 5.0)  = 1.0;
uniform float warp_intensity: hint_range(0.0, 1.5)  = 0.12;
uniform float warp_closeness: hint_range(0.01, 10.0) = 2.0;
uniform vec2  flow_dir = vec2(1.0, 0.0);
uniform float flow_speed : hint_range(0.0, 5.0) = 0.0;
uniform bool flat_warping = false;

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

varying vec3 world_position;
varying vec2 base_uv;
varying vec3 world_normal;
varying vec2 adjusted_light_origin;
varying vec2 selected_lightmap_size;
varying vec2 selected_lightmap_origin;

varying vec3 norm_normal;
varying vec3 abs_normal;
const float lightmap_bias = 0.0001; // Bias is extremely small to ensure the bias is as accurate as possible

vec3 screen(vec3 base, vec3 blend){
	return 1.0 - (1.0 - base) * (1.0 - blend);
}

float diminish_factor_calc(float min_val,float max_val, float dim_curve, float vertex_dim){
	float dim = pow(1.0 - smoothstep(min_val,max_val,vertex_dim),max(0.001,dim_curve)); // Initial calculations
	return  mix(dim,(floor(dim * float(color_bands)) / float(color_bands)),float(color_banding)); // Apply color banding if needed
}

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
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	base_uv = UV;
	// Determine if lightmap is global or not and use that to help with UV mapping
	selected_lightmap_origin = mix(lightmap_origin,global_lightmap_origin,float(use_lightmap > 1));
	selected_lightmap_size = mix(lightmap_size,global_lightmap_size,float(use_lightmap > 1));
	// Set light origin
	vec2 local_world_pos = world_position.xz - selected_lightmap_origin;
	adjusted_light_origin = (local_world_pos / selected_lightmap_size) + vec2(0.5);
}

vec2 uv_calc(float scale, sampler2D albedo_in, vec2 offset, bool world_pos,int rot, bool frontface) {
	vec2 texsize = vec2(textureSize(albedo_in,0));
	vec2 ratio = vec2(1.0,texsize.x/texsize.y);
	float top_weight = pow(abs_normal.y, blend_sharpness);
	float side_x_weight = pow(abs_normal.x, blend_sharpness);
	float side_z_weight = pow(abs_normal.z, blend_sharpness);
	
	vec2 uv_top = world_position.xz / -scale * ratio;
	vec2 uv_side_x = world_position.zy / -scale * ratio;
	vec2 uv_side_z = world_position.xy / -scale * ratio;
	// If any of these values are off, assume normals got distorted from rotation and correct accordingly!
	// If the normal's x or y is less than 0, assume it's flipped incorrectly
	uv_top.y = world_normal.y < 0.0 ? -uv_top.y : uv_top.y;
	uv_side_x.x = world_normal.x < 0.0 ? -uv_side_x.x : uv_side_x.x;
	// If the normal.z is more than 0, assume it's flipped incorrectly
	uv_side_z.x = world_normal.z > 0.0 ? -uv_side_z.x : uv_side_z.x;
	vec2 result = (top_weight > side_x_weight && top_weight > side_z_weight) ? uv_top :
		(side_x_weight > side_z_weight) ? uv_side_x : uv_side_z;
	result = world_pos ? result : base_uv; // Use world_pos as toggle between base_uv and world_pos uv
	result += offset / texsize;
	// Convert degree integer to a float in radians
	float rad = radians(float(rot));
	// Calculate sine and cosine of the angle
	float sin_angle = sin(rad);
	float cos_angle = cos(rad);
	// apply sine and cosine
	result = vec2(result.x * cos_angle - result.y * sin_angle,result.x * sin_angle + result.y * cos_angle);
	// Fix back if back-facing and fix_back is enabled
	result.x = !frontface && fix_back ? -result.x : result.x;
	result.x = flip_texture ? -result.x : result.x;
	return result;
}

vec4 create_full_albedo(sampler2D albedo_tex, vec2 given_uv,int mask,vec4 mask_albedo, vec4 modcolor, vec4 fragcoord){
	// Choose between using TIME and using the global pausable time
	float actual_time = use_pausable_time ? pausable_time : TIME;
	// Handle flat warping
	float warp_time = actual_time * warp_speed;
	vec2 warped_uv = given_uv + normalize(flow_dir) * actual_time * flow_speed;
	float nx = warped_uv.x / warp_closeness;
	float ny = warped_uv.y / warp_closeness;
	float warped_x = nx + warp_intensity * sin(warp_time + ny * 2.0);
	float warped_y = ny + warp_intensity * sin(warp_time + nx * 2.0);
	warped_uv = vec2(warped_x,warped_y) * warp_closeness;
	// Choose whether or not to use warped uv over the normal uv
	given_uv = flat_warping ? warped_uv : given_uv;
	vec4 result_albedo = texture(albedo_tex, given_uv);
	result_albedo.a = mask == 1 ? result_albedo.a * (mask_albedo.r + mask_intensity) : result_albedo.a;
	result_albedo.a = mask == 2 ? result_albedo.a * (1.0 - mask_albedo.r - mask_intensity) : result_albedo.a;
	result_albedo.rgb = (use_adapt_palette == 1 || use_adapt_palette >= 4) ? palette_adapt(result_albedo.rgb) : result_albedo.rgb;
	result_albedo.rgb = (use_palette_swap == 1) ? palette_swap(result_albedo.rgb) : result_albedo.rgb;
	result_albedo *= modcolor;
	result_albedo.rgb = (use_adapt_palette >= 2) ? palette_adapt(result_albedo.rgb) : result_albedo.rgb;
	result_albedo.rgb = (use_palette_swap >= 2) ? palette_swap(result_albedo.rgb) : result_albedo.rgb;
	return result_albedo;
}

void fragment() {
	if ((!render_front && FRONT_FACING) || (!render_back && !FRONT_FACING)){ //Discard if render front or render back are disabled
		discard;
	}
	norm_normal = normalize(world_normal);
	abs_normal = abs(norm_normal);
	float top_weight = pow(abs_normal.y, blend_sharpness);
	float side_x_weight = pow(abs_normal.x, blend_sharpness);
	float side_z_weight = pow(abs_normal.z, blend_sharpness);
	float total_weight = top_weight + side_x_weight + side_z_weight;
	top_weight /= total_weight;
	side_x_weight /= total_weight;
	side_z_weight /= total_weight;
	vec2 uv = uv_calc(tile_scale,texture_albedo,texture_offset,tex_world_pos,rotation_degrees,FRONT_FACING);
	// repeat process for mask
	vec2 mask_uv = uv_calc(mask_scale,mask_texture,mask_offset,mask_world_pos,mask_rotation,FRONT_FACING);
	mask_uv.x = (mask_back_flip && !FRONT_FACING) ? -mask_uv.x : mask_uv.x; // Flip mask if not front facing and marked to be flipped backwards
	// repeat process for overlay
	vec2 overlay_uv = uv_calc(overlay_scale,overlay_texture,overlay_offset,overlay_world_pos,overlay_rotation,FRONT_FACING);
	// Apply flip and backside flip
	overlay_uv.x = mix(overlay_uv.x,-overlay_uv.x,float(flip_overlay));
	overlay_uv.x = mix(overlay_uv.x,-overlay_uv.x,float(backflip_overlay && !FRONT_FACING));
	// Set up final albedos, get ready to set colors
	vec4 final_mask = texture(mask_texture,mask_uv);
	// Set final overlay mask based on if it's front facing and based on the front and back mask settings
	int final_overlay_mask = int(mix(float(front_mask_overlay),float(back_mask_overlay),float(!FRONT_FACING && use_back_mask_overlay)));
	vec4 base = create_full_albedo(texture_albedo, uv,1,final_mask,modulate,FRAGCOORD);
	vec4 over = create_full_albedo(overlay_texture, overlay_uv,final_overlay_mask,final_mask,overlay_modulate,FRAGCOORD);
	vec4 final_albedo;
	final_albedo = base;
	if (base.a < 0.0001 && final_overlay_mask == 1) {
		final_albedo = vec4(0.0);     
	} else if (over.a < 0.0001)  {
		final_albedo = base;     
	} else { 
		final_albedo = over;     
	}
	// Handle dithered transparency
	ivec2 dither_size = use_global_dither ? textureSize(global_dither_tex, 0) : textureSize(dither_tex, 0);
	float target_dither_scale = use_global_dither ? global_dither_scale : dither_scale;
	vec2 f_dither_size = vec2(1.0 / float(dither_size.x), 1.0 / float(dither_size.y)) * vec2(1.0 / target_dither_scale);
	vec2 dither_uv = FRAGCOORD.xy * f_dither_size;
	float dither_threshold = use_global_dither ? texture(global_dither_tex, dither_uv).r : texture(dither_tex, dither_uv).r;
	if (final_albedo.a < 0.001 || final_albedo.a < dither_threshold) {
		discard;
	}
	// Create lightmap uv
	vec2 lightmap_uv = adjusted_light_origin;
	// Offset lightmap uv by view matrix normal
	vec3 viewmatrix_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	lightmap_uv += viewmatrix_normal.xz * lightmap_bias;
	// Set lightmap to use global if the parameters check out, otherwise just keep the lightmap as is
	vec4 light = (use_lightmap > 1) ? texture(global_lightmap,lightmap_uv) : texture(lightmap,lightmap_uv);
	// Repeat process for diminishing lightmap
	vec4 dim_tex = (use_lightmap > 1) ? texture(global_diminish_map,lightmap_uv) : texture(diminish_map,lightmap_uv);
	// Handle light mask
	vec2 light_mask_uv = follow_overlay_uv ? overlay_uv : uv;
	vec3 light_mask_tex = texture(light_mask,light_mask_uv).rgb;
	vec3 light_color_masked = light_mask_tex * vec3(light_mask_strength);
	// Calculate light diminishing and fog
	float vertex_diminish = radial_diminish ? length(VERTEX) : -VERTEX.z;
	float light_diminish_factor = diminish_factor_calc(light_min_diminish,light_max_diminish,light_diminish_curve,vertex_diminish);
	float fog_diminish_factor = diminish_factor_calc(fog_min_diminish,fog_max_diminish,fog_diminish_curve,vertex_diminish);
	// Create final light diminishing
	vec3 final_light_diminish = mix(light.rgb,dim_tex.rgb,float(light_diminishing) * light_diminish_factor);
	light_color_masked = screen(light_color_masked,final_light_diminish);
	// Override lightmap with just nothing if lightmap usage is disabled
	light_color_masked = use_lightmap > 0 ? light_color_masked : vec3(1.0); 
	vec3 complete_albedo = final_albedo.rgb * light_color_masked;
	// Handle fog
	if (fog_diminishing){
		complete_albedo = dither_fog ? mix(complete_albedo,fog_modulate.rgb,float((fog_diminish_factor < 0.001 || fog_diminish_factor < dither_threshold))) : mix(complete_albedo,fog_modulate.rgb,1.0 - fog_diminish_factor);
	}
	ALBEDO = complete_albedo;
}
