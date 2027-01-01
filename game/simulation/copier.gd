class_name Copier

##Copies a world with everybody and everything in it, so a season can be tried out without touching the original. It finds the variables of a class by
##itself, so new ones are copied too.

var _copies : Dictionary = {} #object -> its copy, so what was shared is shared again
var _variables : Dictionary = {} #script -> the names of its variables


static func copy_world(world : World) -> World:
	world.forget_residents() #(quicker to group again than to copy)
	return Copier.new()._copy(world)


func _copy(value : Variant) -> Variant:
	if value is Array:
		return _copy_array(value)
	if value is Dictionary:
		return value.duplicate(true)
	if value is PackedFloat64Array:
		return value.duplicate()
	if value is RandomNumberGenerator:
		var random : RandomNumberGenerator = RandomNumberGenerator.new()
		random.seed = value.seed
		random.state = value.state
		return random
	if value is Resource or not value is Object: #(the settings never change during a game)
		return value
	if not _copies.has(value):
		_copies[value] = _copy_object(value)
	return _copies[value]


func _copy_array(array : Array) -> Array:
	if array.is_empty() or not array[0] is Object:
		return array.duplicate(true)
	var copy : Array = array.duplicate()
	for i in copy.size():
		copy[i] = _copy(copy[i])
	return copy


func _copy_object(object : Object) -> Object:
	var script : Script = object.get_script()
	if not _variables.has(script):
		_variables[script] = script.get_script_property_list().filter(func(property : Dictionary) -> bool: return property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) \
				.map(func(property : Dictionary) -> String: return property.name)
	var copy : Object = script.new()
	for variable : String in _variables[script]:
		copy.set(variable, _copy(object.get(variable)))
	return copy
