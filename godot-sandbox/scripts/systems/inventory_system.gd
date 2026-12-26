class_name InventorySystem
extends Node

signal inventory_changed

const DEFAULT_ITEMS := [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26]
var item_counts: Dictionary = {}

func _ready() -> void:
	for item_id in DEFAULT_ITEMS:
		item_counts[item_id] = 0

func count(item_id: int) -> int:
	return int(item_counts.get(item_id, 0))

func add(item_id: int, amount: int = 1) -> void:
	if amount <= 0:
		return
	item_counts[item_id] = count(item_id) + amount
	inventory_changed.emit()

func can_consume(costs: Dictionary) -> bool:
	for item_id in costs:
		if count(int(item_id)) < int(costs[item_id]):
			return false
	return true

func consume(costs: Dictionary) -> bool:
	if not can_consume(costs):
		return false
	for item_id in costs:
		item_counts[int(item_id)] = count(int(item_id)) - int(costs[item_id])
	inventory_changed.emit()
	return true

func set_count(item_id: int, amount: int) -> void:
	item_counts[item_id] = maxi(0, amount)
	inventory_changed.emit()

func load_data(data: Dictionary) -> void:
	for item_id in DEFAULT_ITEMS:
		item_counts[item_id] = 0
	for key in data:
		var item_id := int(key)
		item_counts[item_id] = maxi(0, int(data[key]))
	inventory_changed.emit()

func to_data() -> Dictionary:
	return item_counts.duplicate(true)
