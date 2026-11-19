extends Node
# The player's money (little green glossy stars) and a few "has this happened yet"
# flags, saved on the computer so they're still there next time you play.

signal changed(stars: int)

const SAVE_PATH := "user://water_dreams_save.cfg"

var stars := 0
var _flags := {}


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


func save_game() -> void:
	var config := ConfigFile.new()
	config.set_value("wallet", "stars", stars)
	config.set_value("wallet", "flags", _flags)
	config.save(SAVE_PATH)


func load_game() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		stars = int(config.get_value("wallet", "stars", 0))
		_flags = config.get_value("wallet", "flags", {})
	changed.emit(stars)


# Start over (used by tests).
func reset() -> void:
	stars = 0
	_flags = {}
	save_game()
	changed.emit(stars)
