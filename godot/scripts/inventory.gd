extends Node
# What the player owns. `hotbar` is the six equipped slots (an empty string means
# empty); `stored` is the inventory (the glass orb). The orb and hotbar both read
# this and are told when it changes.

signal changed

const HOTBAR_SLOTS := 6
const CAPACITY := 24

# Item definitions: id -> {"name", "top", "bottom"} (the glass colours of its gem).
# Empty for now: a fresh start for items and abilities.
const ITEMS := {}

var hotbar: Array = []
var stored: Array = []


func _init() -> void:
	hotbar.resize(HOTBAR_SLOTS)
	hotbar.fill("")
	stored = []


func info(id: String) -> Dictionary:
	return ITEMS.get(id, {})


# Moves an inventory item into the first empty hotbar slot. False if it's full.
func move_to_hotbar(index: int) -> bool:
	if index < 0 or index >= stored.size():
		return false
	var slot := hotbar.find("")
	if slot == -1:
		return false
	hotbar[slot] = stored[index]
	stored.remove_at(index)
	changed.emit()
	return true


# Puts a hotbar item back in the inventory. False if the inventory is full.
func put_away(slot: int) -> bool:
	if slot < 0 or slot >= HOTBAR_SLOTS or hotbar[slot] == "":
		return false
	if stored.size() >= CAPACITY:
		return false
	stored.append(hotbar[slot])
	hotbar[slot] = ""
	changed.emit()
	return true
