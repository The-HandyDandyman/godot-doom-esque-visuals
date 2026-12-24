extends Node
class_name GeneralUtil

static func is_instance_valid_deep(instance:Variant) -> bool:
	if !is_instance_valid(instance): return false
	return instance != null
