extends Node
class_name PaletteUtil

enum PaletteAdapt{DISABLED,TEXTURE,POSTMODULATE,TEXTURE_AND_POSTMODULATE}
enum PaletteSwap{DISABLED,TEXTURE,POSTMODULATE}
static func scramble(original:Texture) -> ImageTexture:
	var og_pal:Image = original.get_image()
	var width:int = og_pal.get_width()
	var height:int = og_pal.get_height()
	var palette_array:Array[Color]
	for y in range(height):
		for x in range(width):
			var pal_color = og_pal.get_pixel(x,y)
			if pal_color.a > 0.0:
				palette_array.append(pal_color)
	palette_array.shuffle()
	var new_pal:Image = Image.create(width,height,false,Image.FORMAT_RGBA8)
	for y in range(height):
		for x in range(width):
			var pal_color = palette_array[x * y]
			new_pal.set_pixel(x,y,pal_color)
	return ImageTexture.create_from_image(new_pal)

static func set_palette(material:ShaderMaterial,pal:Texture,shader_param:String,global:bool = false) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter(shader_param,pal)
	if global: RenderingServer.global_shader_parameter_set("global_" + shader_param,pal)

static func set_palette_offset(material:ShaderMaterial,off:Vector2i = Vector2i.ZERO) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter("palette_offset",off)
	

static func set_palette_scroll(material:ShaderMaterial,pal_scroll:bool = true, speed:Vector2 = Vector2.UP) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter("use_palette_scroll",pal_scroll)
	material.set_shader_parameter("palette_scroll_speed",speed)

static func set_palette_param_enabled(material:ShaderMaterial, toggle_param:String,enabled:bool = true) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter(toggle_param,enabled)

static func set_palette_adapt(material:ShaderMaterial, use:PaletteAdapt = PaletteAdapt.TEXTURE) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter("use_adapt_palette",use)

static func set_palette_swap(material:ShaderMaterial, use:PaletteSwap = PaletteSwap.TEXTURE) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	material.set_shader_parameter("use_palette_swap",use)

static func setup_palette(material:ShaderMaterial,adapt_pal:Texture = null,pal_in:Texture = null,pal_out:Texture = null,
pal_offset:Vector2i = Vector2i.ZERO,pal_scroll:bool = false,pal_scroll_speed:Vector2 = Vector2.ZERO,use_globals:Array[bool] = [],
pausable_shader_time:bool = true, screen_palette:bool = false, use_adapt_pal:PaletteAdapt = PaletteAdapt.DISABLED, use_pal_swap:PaletteSwap = PaletteSwap.DISABLED) -> void:
	if !GeneralUtil.is_instance_valid_deep(material): return
	if !screen_palette: set_palette_adapt(material,use_adapt_pal if (adapt_pal != null) else PaletteAdapt.DISABLED)
	if !screen_palette: set_palette_swap(material,use_pal_swap if (pal_in != null && pal_out != null) else PaletteSwap.DISABLED)
	else: set_palette_param_enabled(material,"use_palette_swap",(pal_in != null && pal_out != null))
	var globals_to_use:Array[bool] = [false,false,false]
	for i in use_globals.size():
		if i < globals_to_use.size():
			globals_to_use[i] = use_globals[i]
	if adapt_pal != null:
		set_palette(material,adapt_pal,"adapt_palette",globals_to_use[0])
	if pal_in != null && pal_out != null:
		set_palette(material,pal_in,"palette_in",globals_to_use[1])
		set_palette(material,pal_in,"palette_out",globals_to_use[2])
	set_palette_offset(material,pal_offset)
	set_palette_scroll(material,pal_scroll,pal_scroll_speed)
	set_palette_param_enabled(material,"use_pausable_time",pausable_shader_time)
	set_palette_param_enabled(material,"use_global_adapt",globals_to_use[0])
	set_palette_param_enabled(material,"use_global_in",globals_to_use[1])
	set_palette_param_enabled(material,"use_global_out",globals_to_use[2])
