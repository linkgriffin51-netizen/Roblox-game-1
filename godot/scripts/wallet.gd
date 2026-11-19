extends Node
# The player's money (little green glossy stars) and a few "has this happened yet"
# flags, saved on the computer so they're still there next time you play.

signal changed(stars: int)

const SAVE_PATH := "user://water_dreams_save.cfg"

var stars := 0
var _flags := {}
var _values := {}   # other saved things (like which body colour is worn)


func _ready() -> void:
	load_game()


func add(amount: int) -> void:
	stars = maxi(stars + amount, 0)
	changed.emit(stars)
	save_game()


func can_afford(amount: int) -> bool:
	return stars >= amount


func spend(amount: int) -> bool:
	if stars < amount:
		return false
	add(-amount)
	return true


func has_flag(flag: String) -> bool:
	return _flags.get(flag, false)


func set_flag(flag: String) -> void:
	_flags[flag] = true
	save_game()


func get_value(key: String, default: Variant) -> Variant:
	return _values.get(key, default)


func set_value(key: String, value: Variant) -> void:
	_values[key] = value
	save_game()


func save_game() -> void:
	var config := ConfigFile.new()
	config.set_value("wallet", "stars", stars)
	config.set_value("wallet", "flags", _flags)
	config.set_value("wallet", "values", _values)
	config.save(SAVE_PATH)


func load_game() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		stars = int(config.get_value("wallet", "stars", 0))
		_flags = config.get_value("wallet", "flags", {})
		_values = config.get_value("wallet", "values", {})
	changed.emit(stars)


# Start over (used by tests).
func reset() -> void:
	stars = 0
	_flags = {}
	_values = {}
	save_game()
	changed.emit(stars)
