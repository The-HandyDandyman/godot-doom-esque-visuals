extends Node2D

@onready var screen_overlay:CanvasLayer = $ScreenOverlay
@export var full_palette_rect:ColorRect
@export_category("Palette Globals")
@export var use_global_adapt:bool = false
@export var use_global_in:bool = false
@export var use_global_out:bool = false
@export_category("Main Palette")
@export var adapt_palette:Texture
@export var palette_in:Texture
@export var palette_out:Texture
@export var use_palette_out:bool = false
@export var palette_offset:Vector2i = Vector2i.ZERO
@export_category("Palette Scroll")
@export var use_palette_scroll:bool = false
@export var palette_scroll_speed:Vector2 = Vector2.ZERO
@export var use_pausable_time:bool = true

## Variable just used to test palette offset and palette swap
var new_offset:Vector2i = Vector2i.ZERO
var previous_pal_offset:Vector2i = new_offset
var swap:bool = false
var palette_related_text:String

func toggle_postprocess_overlay(active:bool = true):
	screen_overlay.visible = active
	for child in screen_overlay.get_children():
		child.visible = active

# Called when the node enters the scene tree for the first time.
	
func _ready():
	swap = (palette_out != palette_in) && use_palette_out
	if GeneralUtil.is_instance_valid_deep(full_palette_rect):
		PaletteUtil.setup_palette(full_palette_rect.material,adapt_palette,palette_in,palette_out if swap else palette_in,palette_offset,use_palette_scroll,
		palette_scroll_speed,[use_global_adapt,use_global_in,use_global_out],use_pausable_time,true)
# Remove the process function if you're using this for a project
func _process(delta):
	if Input.is_action_just_pressed("ui_right"):
		new_offset.x -= 1
	elif Input.is_action_just_pressed("ui_left"):
		new_offset.x += 1
	if Input.is_action_just_pressed("ui_up"):
		new_offset.y += 1
	elif Input.is_action_just_pressed("ui_down"):
		new_offset.y -= 1
	if previous_pal_offset != new_offset:
		previous_pal_offset = new_offset
		if GeneralUtil.is_instance_valid_deep(full_palette_rect):
			PaletteUtil.set_palette_offset(full_palette_rect.material,new_offset)
	if Input.is_action_just_pressed("ui_accept"):
		swap = not swap
	if GeneralUtil.is_instance_valid_deep(full_palette_rect):
		if swap:
			PaletteUtil.set_palette(full_palette_rect.material,palette_out,"palette_out")
		else:
			PaletteUtil.set_palette(full_palette_rect.material,palette_in,"palette_out")
	palette_related_text = "Enter to toggle palette swap (Currently set to " + str(swap) + ")\nArrow keys to set palette offset" + str(new_offset) + "\n"
