class_name Catalog
extends RefCounted
## Encontra itens e espécies pelo id.
##
## Pela rede só viaja o id, que é curto; cada computador já tem a ficha completa.

const ITEMS: Array[ItemData] = [
	preload("res://data/itens/branch.tres"),
	preload("res://data/itens/stone.tres"),
	preload("res://data/itens/red_berry.tres"),
	preload("res://data/itens/lilac_berry.tres"),
	preload("res://data/itens/yellow_berry.tres"),
	preload("res://data/itens/fiber.tres"),
	preload("res://data/itens/wood.tres"),
	preload("res://data/itens/compy_egg.tres"),
	preload("res://data/itens/herb.tres"),
	preload("res://data/itens/dart.tres"),
	preload("res://data/itens/meat.tres"),
	preload("res://data/itens/ration_herbivore.tres"),
	preload("res://data/itens/ration_carnivore.tres"),
]
const SPECIES: Array[DinoSpecies] = [
	preload("res://data/especies/triceratops.tres"),
	preload("res://data/especies/deinonychus.tres"),
	preload("res://data/especies/compsognathus.tres"),
]


static func get_item(id: StringName) -> ItemData:
	for item in ITEMS:
		if item.id == id:
			return item
	push_error("Item fora do Catalog: %s" % id)
	return null


static func get_species(id: StringName) -> DinoSpecies:
	for species in SPECIES:
		if species.id == id:
			return species
	push_error("Espécie fora do Catalog: %s" % id)
	return null


static func has_species(id: StringName) -> bool:
	for species in SPECIES:
		if species.id == id:
			return true
	return false
