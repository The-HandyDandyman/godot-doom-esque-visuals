@tool
extends Node
class_name LightmapHelper
@export_enum("World-Space","ID Lookup") var lightmap_type:int
@export_group("Lightmap Textures")
@export var lightmap:Texture:
	get:
		return lightmap
	set(value):
		lightmap = value
		RenderingServer.global_shader_parameter_set("global_lightmap",value)
@export var diminish_map:Texture:
	get:
		return diminish_map
	set(value):
		diminish_map = value
		RenderingServer.global_shader_parameter_set("global_diminish_map",diminish_map)
@export_group("World-Space Lightmap Info")
@export var lightmap_size:Vector2:
	get:
		return lightmap_size
	set(value):
		lightmap_size = value
		RenderingServer.global_shader_parameter_set("global_lightmap_size",lightmap_size)
		
@export var lightmap_origin:Vector3:
	get:
		return lightmap_origin
	set(value):
		lightmap_origin = value
		RenderingServer.global_shader_parameter_set("global_lightmap_origin",lightmap_origin)

func set_light_dim(active:bool,light_diminish_curve:float = 5.5,min_light:float = 0.0, max_light:float = 6.0):
	RenderingServer.global_shader_parameter_set("light_diminishing",active)
	if active:
		RenderingServer.global_shader_parameter_set("light_diminish_curve",light_diminish_curve)
		RenderingServer.global_shader_parameter_set("light_min_diminish",min_light)
		RenderingServer.global_shader_parameter_set("light_max_diminish",max_light)

func load_global_lightmap_params(clear:bool = false) -> void:
	RenderingServer.global_shader_parameter_set("global_lightmap",null if clear else lightmap)
	RenderingServer.global_shader_parameter_set("global_diminish_map",null if clear else  diminish_map)
	RenderingServer.global_shader_parameter_set("global_lightmap_size",Vector2.ZERO if clear else lightmap_size)
	RenderingServer.global_shader_parameter_set("global_lightmap_origin",Vector3.ZERO if clear else lightmap_origin)
	if clear:
		set_light_dim(false)
	else:
		set_light_dim(GeneralUtil.is_instance_valid_deep(diminish_map))
func _ready() -> void:
	load_global_lightmap_params()
	set_process(false)
	set_physics_process(false)

func _enter_tree() -> void:
	load_global_lightmap_params.call_deferred()

func _exit_tree() -> void:
	load_global_lightmap_params(true)
