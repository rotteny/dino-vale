class_name Catalog
extends RefCounted
## Encontra itens, receitas e espécies pelo id.
##
## Pela rede só viaja o id (ou o número da receita), que é curto; cada computador
## já tem a ficha completa.
##
## Itens e receitas são carregados na primeira vez que alguém pergunta (load), e
## não com preload: o kit de uma construção aponta para a cena dela, e a cena tem
## scripts que usam o Catalog. Com preload isso viraria uma referência circular
## na hora de compilar.

const ITEM_PATHS: PackedStringArray = [
	"res://data/itens/wood.tres",
	"res://data/itens/stone.tres",
	"res://data/itens/red_berry.tres",
	"res://data/itens/lilac_berry.tres",
	"res://data/itens/yellow_berry.tres",
	"res://data/itens/fiber.tres",
	"res://data/itens/thatch.tres",
	"res://data/itens/flint.tres",
	"res://data/itens/plank.tres",
	"res://data/itens/egg_dodo.tres",
	"res://data/itens/egg_triceratops.tres",
	"res://data/itens/egg_deinonychus.tres",
	"res://data/itens/egg_compsognathus.tres",
	"res://data/itens/egg_stegosaurus.tres",
	"res://data/itens/egg_parasaurolophus.tres",
	"res://data/itens/egg_carnotaurus.tres",
	"res://data/itens/egg_tyrannosaurus.tres",
	"res://data/itens/egg_brontosaurus.tres",
	"res://data/itens/herb.tres",
	"res://data/itens/arrow.tres",
	"res://data/itens/arrow_sleep.tres",
	"res://data/itens/bow.tres",
	"res://data/itens/meat.tres",
	"res://data/itens/hide.tres",
	"res://data/itens/ration_herbivore.tres",
	"res://data/itens/ration_carnivore.tres",
	"res://data/itens/kit_campfire.tres",
	"res://data/itens/kit_feeder.tres",
	"res://data/itens/kit_sawmill.tres",
	"res://data/itens/kit_henhouse.tres",
	"res://data/itens/kit_cooking_pot.tres",
	"res://data/itens/axe.tres",
	"res://data/itens/pickaxe.tres",
	"res://data/itens/kit_rustic_workbench.tres",
	"res://data/itens/kit_sleeping_bag.tres",
	"res://data/itens/saddle_triceratops.tres",
	"res://data/itens/saddle_stegosaurus.tres",
	"res://data/itens/saddle_parasaurolophus.tres",
	"res://data/itens/saddle_carnotaurus.tres",
	"res://data/itens/saddle_deinonychus.tres",
	"res://data/itens/kit_thatch_floor.tres",
	"res://data/itens/kit_thatch_wall.tres",
	"res://data/itens/kit_thatch_door.tres",
	"res://data/itens/kit_thatch_roof.tres",
	"res://data/itens/shirt_fiber.tres",
	"res://data/itens/pants_fiber.tres",
	"res://data/itens/boots_thatch.tres",
	"res://data/itens/shield_wood.tres",
	"res://data/itens/kit_wood_floor.tres",
	"res://data/itens/kit_wood_wall.tres",
	"res://data/itens/kit_wood_door.tres",
	"res://data/itens/kit_wood_roof.tres",
	"res://data/itens/canteen.tres",
	"res://data/itens/kit_well.tres",
	"res://data/itens/meat_cooked.tres",
	"res://data/itens/meat_rotten.tres",
	"res://data/itens/food_rotten.tres",
	"res://data/itens/charcoal.tres",
	"res://data/itens/narcotic.tres",
	"res://data/itens/memory_tea.tres",
	"res://data/itens/match.tres",
	"res://data/itens/kit_pestle.tres",
	"res://data/itens/kit_wood_bed.tres",
	"res://data/itens/kit_wood_fence.tres",
	"res://data/itens/kit_wood_gate.tres",
	"res://data/itens/kit_wood_column.tres",
	"res://data/itens/kit_wood_gate_giant.tres",
	"res://data/itens/kit_wood_stairs.tres",
	"res://data/itens/kit_wood_stairs_wide.tres",
	"res://data/itens/seed_potato.tres",
	"res://data/itens/seed_turnip.tres",
	"res://data/itens/seed_corn.tres",
	"res://data/itens/seed_orange.tres",
	"res://data/itens/turnip.tres",
	"res://data/itens/potato.tres",
	"res://data/itens/corn_ear.tres",
	"res://data/itens/kit_garden_bed.tres",
	"res://data/itens/potato_baked.tres",
	"res://data/itens/corn_roasted.tres",
	"res://data/itens/orange.tres",
	"res://data/itens/dung.tres",
	"res://data/itens/fertilizer.tres",
	"res://data/itens/stew.tres",
	"res://data/itens/kit_composter.tres",
	"res://data/itens/kit_carpenter_bench.tres",
	"res://data/itens/tanned_hide.tres",
	"res://data/itens/axe_hardened.tres",
	"res://data/itens/pickaxe_hardened.tres",
	"res://data/itens/saddle_triceratops_2.tres",
	"res://data/itens/saddle_stegosaurus_2.tres",
	"res://data/itens/saddle_parasaurolophus_2.tres",
	"res://data/itens/saddle_carnotaurus_2.tres",
	"res://data/itens/saddle_deinonychus_2.tres",
	"res://data/itens/ore.tres",
	"res://data/itens/iron_ingot.tres",
	"res://data/itens/kit_stone_floor.tres",
	"res://data/itens/kit_forge.tres",
	"res://data/itens/kit_fridge.tres",
	"res://data/itens/kit_smith_table.tres",
	"res://data/itens/axe_iron.tres",
	"res://data/itens/pickaxe_iron.tres",
	"res://data/itens/arrow_iron.tres",
	"res://data/itens/chest_iron.tres",
	"res://data/itens/legs_iron.tres",
	"res://data/itens/boots_iron.tres",
	"res://data/itens/saddle_triceratops_3.tres",
	"res://data/itens/saddle_stegosaurus_3.tres",
	"res://data/itens/saddle_parasaurolophus_3.tres",
	"res://data/itens/saddle_carnotaurus_3.tres",
	"res://data/itens/saddle_deinonychus_3.tres",
	"res://data/itens/egg_ankylosaurus.tres",
	"res://data/itens/saddle_ankylosaurus.tres",
	"res://data/itens/saddle_ankylosaurus_2.tres",
	"res://data/itens/saddle_ankylosaurus_3.tres",
	"res://data/itens/egg_citipati.tres",
	"res://data/itens/egg_dodo_fertile.tres",
	"res://data/itens/kit_storage_chest.tres",
	"res://data/itens/kit_wardrobe.tres",
	"res://data/itens/egg_doedicurus.tres",
	"res://data/itens/kit_stone_wall.tres",
	"res://data/itens/kit_stone_door.tres",
	"res://data/itens/kit_stone_roof.tres",
	"res://data/itens/kit_stone_fence.tres",
	"res://data/itens/kit_stone_gate.tres",
	"res://data/itens/kit_stone_gate_giant.tres",
	"res://data/itens/kit_stone_column.tres",
	"res://data/itens/kit_stone_stairs.tres",
	"res://data/itens/kit_stone_stairs_wide.tres",
	"res://data/itens/saddle_cargo_triceratops.tres",
	"res://data/itens/saddle_cargo_triceratops_2.tres",
	"res://data/itens/saddle_cargo_triceratops_3.tres",
	"res://data/itens/saddle_cargo_stegosaurus.tres",
	"res://data/itens/saddle_cargo_stegosaurus_2.tres",
	"res://data/itens/saddle_cargo_stegosaurus_3.tres",
	"res://data/itens/saddle_cargo_ankylosaurus.tres",
	"res://data/itens/saddle_cargo_ankylosaurus_2.tres",
	"res://data/itens/saddle_cargo_ankylosaurus_3.tres",
	"res://data/itens/saddle_cargo_parasaurolophus.tres",
	"res://data/itens/saddle_cargo_parasaurolophus_2.tres",
	"res://data/itens/saddle_cargo_parasaurolophus_3.tres",
	"res://data/itens/saddle_cargo_carnotaurus.tres",
	"res://data/itens/saddle_cargo_carnotaurus_2.tres",
	"res://data/itens/saddle_cargo_carnotaurus_3.tres",
	"res://data/itens/saddle_cargo_deinonychus.tres",
	"res://data/itens/saddle_cargo_deinonychus_2.tres",
	"res://data/itens/saddle_cargo_deinonychus_3.tres",
	"res://data/itens/club.tres",
]
## Receitas feitas à mão. A posição na lista é o número que viaja pela rede no pedido.
const RECIPE_PATHS: PackedStringArray = [
	"res://data/receitas/bow.tres",
	"res://data/receitas/arrow.tres",
	"res://data/receitas/arrow_sleep.tres",
	"res://data/receitas/sleeping_bag.tres",
	"res://data/receitas/campfire.tres",
	"res://data/receitas/feeder.tres",
	"res://data/receitas/sawmill.tres",
	"res://data/receitas/henhouse.tres",
	"res://data/receitas/cooking_pot.tres",
	"res://data/receitas/axe.tres",
	"res://data/receitas/pickaxe.tres",
	"res://data/receitas/club.tres",
	"res://data/receitas/rustic_workbench.tres",
	"res://data/receitas/saddle_triceratops.tres",
	"res://data/receitas/saddle_stegosaurus.tres",
	"res://data/receitas/saddle_parasaurolophus.tres",
	"res://data/receitas/saddle_carnotaurus.tres",
	"res://data/receitas/saddle_deinonychus.tres",
	"res://data/receitas/thatch_floor.tres",
	"res://data/receitas/thatch_wall.tres",
	"res://data/receitas/thatch_door.tres",
	"res://data/receitas/thatch_roof.tres",
	"res://data/receitas/shirt_fiber.tres",
	"res://data/receitas/pants_fiber.tres",
	"res://data/receitas/boots_thatch.tres",
	"res://data/receitas/shield_wood.tres",
	"res://data/receitas/wood_floor.tres",
	"res://data/receitas/wood_wall.tres",
	"res://data/receitas/wood_door.tres",
	"res://data/receitas/wood_roof.tres",
	"res://data/receitas/canteen.tres",
	"res://data/receitas/well.tres",
	"res://data/receitas/pestle.tres",
	"res://data/receitas/wood_bed.tres",
	"res://data/receitas/wood_fence.tres",
	"res://data/receitas/wood_gate.tres",
	"res://data/receitas/wood_column.tres",
	"res://data/receitas/wood_gate_giant.tres",
	"res://data/receitas/wood_stairs.tres",
	"res://data/receitas/wood_stairs_wide.tres",
	"res://data/receitas/garden_bed.tres",
	"res://data/receitas/composter.tres",
	"res://data/receitas/carpenter_bench.tres",
	"res://data/receitas/tanned_hide.tres",
	"res://data/receitas/axe_hardened.tres",
	"res://data/receitas/pickaxe_hardened.tres",
	"res://data/receitas/saddle_triceratops_2.tres",
	"res://data/receitas/saddle_stegosaurus_2.tres",
	"res://data/receitas/saddle_parasaurolophus_2.tres",
	"res://data/receitas/saddle_carnotaurus_2.tres",
	"res://data/receitas/saddle_deinonychus_2.tres",
	"res://data/receitas/stone_floor.tres",
	"res://data/receitas/forge.tres",
	"res://data/receitas/fridge.tres",
	"res://data/receitas/smith_table.tres",
	"res://data/receitas/axe_iron.tres",
	"res://data/receitas/pickaxe_iron.tres",
	"res://data/receitas/arrow_iron.tres",
	"res://data/receitas/chest_iron.tres",
	"res://data/receitas/legs_iron.tres",
	"res://data/receitas/boots_iron.tres",
	"res://data/receitas/saddle_triceratops_3.tres",
	"res://data/receitas/saddle_stegosaurus_3.tres",
	"res://data/receitas/saddle_parasaurolophus_3.tres",
	"res://data/receitas/saddle_carnotaurus_3.tres",
	"res://data/receitas/saddle_deinonychus_3.tres",
	"res://data/receitas/saddle_ankylosaurus.tres",
	"res://data/receitas/saddle_ankylosaurus_2.tres",
	"res://data/receitas/saddle_ankylosaurus_3.tres",
	"res://data/receitas/storage_chest.tres",
	"res://data/receitas/wardrobe.tres",
	"res://data/receitas/stone_wall.tres",
	"res://data/receitas/stone_door.tres",
	"res://data/receitas/stone_roof.tres",
	"res://data/receitas/stone_fence.tres",
	"res://data/receitas/stone_gate.tres",
	"res://data/receitas/stone_gate_giant.tres",
	"res://data/receitas/stone_column.tres",
	"res://data/receitas/stone_stairs.tres",
	"res://data/receitas/stone_stairs_wide.tres",
	"res://data/receitas/saddle_cargo_triceratops.tres",
	"res://data/receitas/saddle_cargo_triceratops_2.tres",
	"res://data/receitas/saddle_cargo_triceratops_3.tres",
	"res://data/receitas/saddle_cargo_stegosaurus.tres",
	"res://data/receitas/saddle_cargo_stegosaurus_2.tres",
	"res://data/receitas/saddle_cargo_stegosaurus_3.tres",
	"res://data/receitas/saddle_cargo_ankylosaurus.tres",
	"res://data/receitas/saddle_cargo_ankylosaurus_2.tres",
	"res://data/receitas/saddle_cargo_ankylosaurus_3.tres",
	"res://data/receitas/saddle_cargo_parasaurolophus.tres",
	"res://data/receitas/saddle_cargo_parasaurolophus_2.tres",
	"res://data/receitas/saddle_cargo_parasaurolophus_3.tres",
	"res://data/receitas/saddle_cargo_carnotaurus.tres",
	"res://data/receitas/saddle_cargo_carnotaurus_2.tres",
	"res://data/receitas/saddle_cargo_carnotaurus_3.tres",
	"res://data/receitas/saddle_cargo_deinonychus.tres",
	"res://data/receitas/saddle_cargo_deinonychus_2.tres",
	"res://data/receitas/saddle_cargo_deinonychus_3.tres",
]
## Receitas de mistura do pilão (e da futura bancada química). Não são feitas na mochila; a ordem é a do pilão.
## `gunpowder` e `mortar` ficam desligadas (enabled = false) até o autor liberar.
const MIX_PATHS: PackedStringArray = [
	"res://data/receitas/mistura/narcotic.tres",
	"res://data/receitas/mistura/memory_tea.tres",
	"res://data/receitas/mistura/match.tres",
	"res://data/receitas/mistura/gunpowder.tres",
	"res://data/receitas/mistura/mortar.tres",
]
## Itens que saíram do jogo e o que os substitui. Saves antigos ainda citam o id velho;
## quem lê id de save passa por find_item, que já devolve o substituto (1 para 1).
const LEGACY_ITEM_IDS: Dictionary[StringName, StringName] = {
	&"dart": &"arrow_sleep",
	&"branch": &"wood",
	&"compy_egg": &"egg_dodo",
}
const SPECIES: Array[DinoSpecies] = [
	preload("res://data/especies/triceratops.tres"),
	preload("res://data/especies/deinonychus.tres"),
	preload("res://data/especies/compsognathus.tres"),
	preload("res://data/especies/stegosaurus.tres"),
	preload("res://data/especies/parasaurolophus.tres"),
	preload("res://data/especies/carnotaurus.tres"),
	preload("res://data/especies/tyrannosaurus.tres"),
	preload("res://data/especies/brontosaurus.tres"),
	preload("res://data/especies/ankylosaurus.tres"),
	preload("res://data/especies/citipati.tres"),
	preload("res://data/especies/dodo.tres"),
	preload("res://data/especies/therizinosaurus.tres"),
	preload("res://data/especies/doedicurus.tres"),
]

static var _items: Array[ItemData] = []
static var _recipes: Array[RecipeData] = []
static var _mixes: Array[RecipeData] = []


## Todos os itens, na ordem fixa da lista acima.
static func get_items() -> Array[ItemData]:
	if _items.is_empty():
		for path in ITEM_PATHS:
			_items.append(load(path) as ItemData)
	return _items


## Todas as receitas feitas à mão, na ordem fixa (o índice viaja pela rede).
static func get_recipes() -> Array[RecipeData]:
	if _recipes.is_empty():
		for path in RECIPE_PATHS:
			_recipes.append(load(path) as RecipeData)
	return _recipes


static func get_item(id: StringName) -> ItemData:
	var item := find_item(id)
	if item == null:
		push_error("Item fora do Catalog: %s" % id)
	return item


## Como get_item, mas sem erro quando o id não existe. Para dado que veio da rede.
static func find_item(id: StringName) -> ItemData:
	id = LEGACY_ITEM_IDS.get(id, id)
	for item in get_items():
		if item.id == id:
			return item
	return null


## O kit que instala esta cena, ou null.
static func find_kit_for_scene(path: String) -> ItemData:
	for item in get_items():
		if item.placed_scene != null and item.placed_scene.resource_path == path:
			return item
	return null


## O item do ovo fértil desta espécie, ou null.
static func find_egg_item(species_id: StringName) -> ItemData:
	for item in get_items():
		if item.egg_species == species_id:
			return item
	return null


## A receita que fabrica este item, ou null (item sem receita).
static func find_recipe_for(item: ItemData) -> RecipeData:
	for recipe in get_recipes():
		if recipe.result_item == item:
			return recipe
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


## Receitas de mistura (todas, inclusive as desligadas), na ordem fixa.
static func get_mixes() -> Array[RecipeData]:
	if _mixes.is_empty():
		for path in MIX_PATHS:
			_mixes.append(load(path) as RecipeData)
	return _mixes
