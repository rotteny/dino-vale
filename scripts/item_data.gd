class_name ItemData
extends Resource
## Descrição de um tipo de item (madeira, pedra, fruta...).
##
## É só a "ficha" do item. Quantos o jogador tem fica no Inventory.

## Tipos de item mostrados no detalhe do inventário.
enum Kind { RESOURCE, FOOD, RATION, BUILDING, TOOL, SADDLE, ARMOR, EGG }
## Os dois tipos de sela: a de combate (mais armadura, poucos espaços) e a de carga (muitos
## espaços e mais peso, pouca armadura). Vai no save pelo nome (ver Dino.saddle_kind_name).
enum SaddleKind { COMBAT, CARGO }

## Onde o item é vestido ou segurado. Ferramenta e arma são da mão direita sem precisar disto.
enum EquipSlot { NONE, CHEST, LEGS, FEET, OFF_HAND }

## Identificador único e estável. Será usado em saves e na rede.
@export var id: StringName
## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Peso de uma unidade, em quilos.
@export var weight: float = 1.0
## Unidades que cabem num lugar (docs/specs/pilhas.md). 1 = não empilha.
@export_range(1, 1000) var max_stack: int = 100
## Forma mostrada quando o item está no chão.
@export var world_mesh: Mesh
## Ícone desenhado. Vazio: usa assets/ui/icons/items/<id>.png e, sem ele, a malha renderizada
## (veja ItemIcons).
@export var icon: Texture2D
## Quanto este item mata a fome de um dino. Com 0, não é comida.
@export var food_value: float = 0.0
## Quanta fome de jogador comer uma unidade repõe (veja PlayerNeeds). Com 0, o jogador não come.
@export var player_food: float = 0.0
## Quanta sede de jogador uma unidade repõe ao ser comida (as frutas).
@export var player_thirst: float = 0.0
## Cura do jogador ao comer (a carne assada): vida por segundo durante `player_heal_seconds`. Comer
## de novo recomeça o tempo, sem somar. Com 0, não cura.
@export var player_heal_per_second: float = 0.0
@export var player_heal_seconds: float = 0.0
## Perecível: segundos até uma pilha perder 1 unidade (veja SpoilRules); o relógio reinicia a cada
## perda. A unidade vira `spoils_into` (vazio: some). Com 0, o item não estraga.
@export var spoil_epoch_seconds: float = 0.0
## No que o item se transforma ao estragar (carne crua e assada viram carne podre; fruta não vira nada).
@export var spoils_into: ItemData
## Torpor somado, direto, a um dino selvagem dormindo ao aplicar uma unidade (narcótico). Com 0, não se aplica.
@export var narcotic_torpor: float = 0.0
## Se verdadeiro, beber o item devolve todos os pontos gastos do jogador (Chá da memória). Quem
## confere e consome é o host (PlayerProgress.reset_with_item).
@export var resets_points: bool = false
## Se maior que 0, o item é um cantil. Cada cantil leva até estes goles de água (o estado dos goles
## fica no PlayerNeeds, não no item).
@export var canteen_sips: int = 0
## É uma fruta: o Parasauro só colhe até metade da bolsa em frutas (Forager).
@export var is_fruit: bool = false
## Semente de horta: a carga de qualquer dino aceita (a fruta colhida no golpe pode dar uma).
@export var is_seed: bool = false
## Se não vazio, o item é uma ração da dieta indicada ("herbivore",
## "carnivore") e serve na doma no lugar da comida comum.
@export var ration_diet: StringName
## Quantas vezes mais rápido a ração avança a doma, por unidade.
@export var taming_speed: float = 2.0
## Eficiência da doma perdida por ração (a comida comum perde mais).
@export var effectiveness_loss: float = 0.0
## Fração do tempo de mastigação da espécie; menor = o dino come de novo mais cedo.
@export var digestion_factor: float = 0.5
## Vínculo com que o dino fica quando a doma é feita só com esta ração, sem perder eficiência.
@export_range(0, 100) var ration_bond: int = 0
## Se preenchida, o item é um kit de construção: instalá-lo no mundo gasta 1
## kit e coloca esta cena. Vazia = item comum.
@export var placed_scene: PackedScene
## Vida do móvel instalado por este kit (0 = não é móvel: peça da grade tem a vida na cena).
@export var durability: float = 0.0
## Material do móvel para o dano de dino (0 = palha, 1 = madeira, 2 = pedra), como nas peças.
@export var durability_tier: int = 0
## Caixa (largura, altura, profundidade) onde a mira e o golpe alcançam o móvel, em metros.
@export var durability_size: Vector3 = Vector3.ONE
## Alcance, em metros, mostrado como anel no chão ao posicionar o kit (cocho). 0 = sem anel.
@export var placement_range_hint: float = 0.0
## Grupo das construções iguais já instaladas, que mostram o anel delas enquanto se posiciona.
@export var placement_range_group: StringName = &""
## Se preenchido, o kit é uma peça da grade de construção ("floor", "wall", "door" ou
## "roof"): ele se encaixa em células de 2 m e gira de 90 em 90 graus (veja StructureRules).
## Vazio = construção de mira livre.
@export var grid_piece: StringName = &""
## Material da peça da grade (o `tier` da Structure): 0 = palha, 1 = madeira. Serve para saber, sem
## instanciar a cena, se o kit melhora uma peça já instalada. Deve combinar com o `tier` da cena.
@export var grid_tier: int = 0
## O kit instala algo com fogo: não pode ficar sobre piso de palha.
@export var has_fire: bool = false
## O kit só pode ser instalado sobre uma fundação (o piso de palha, hoje). Vale para
## bancadas e, no futuro, camas.
@export var requires_foundation: bool = false
## Material mínimo da fundação (Structure.tier: 2 = pedra, a forja). 0 = qualquer uma.
@export var min_foundation_tier: int = 0

## Se preenchido, o item é o ovo fértil desta espécie (id da DinoSpecies). O estado de cada
## ovo (genes, dono, choco, integridade) fica no Inventory (ver EggRules).
@export var egg_species: StringName = &""

@export_group("Sela")
## Se preenchido, o item é a sela desta espécie (id da DinoSpecies). Cada nível de
## sela é um item próprio, então o inventário não precisa guardar "nível no item".
@export var saddle_species: StringName = &""
## Nível da sela (1 em diante). Só vale com saddle_species.
@export var saddle_level: int = 0
## Combate (padrão) ou carga. Cada tipo tem os seus níveis.
@export var saddle_kind: SaddleKind = SaddleKind.COMBAT

@export_group("Equipamento")
## Onde a peça é vestida (camisa, calça, botas) ou segurada (escudo, na mão esquerda).
@export var equip_slot: EquipSlot = EquipSlot.NONE
## Parte do dano de um golpe que a peça de roupa tira (0,08 = 8%). Os tetos ficam em EquipmentRules.
@export_range(0.0, 1.0) var damage_reduction: float = 0.0
## Parte do golpe de frente que o escudo bloqueia enquanto o botão direito está pressionado.
@export_range(0.0, 1.0) var block_reduction: float = 0.0
## Usa as duas mãos: enquanto está na mão direita, o escudo fica suspenso (arco).
@export var two_handed: bool = false
## Cor que a roupa tem no modelo do boneco (troca a cor da roupa Peasant).
@export var worn_tint: Color = Color.WHITE

@export_group("Ferramenta")
## Se não vazio, o item é uma ferramenta equipável: "axe" (árvores) ou
## "pickaxe" (rochas) ou "bow" (arco, veja BowShooter). Veja MeleeAttack.
@export var tool_kind: StringName = &""
## Dano de cada golpe (em dino e em tudo que o golpe acerta).
@export var tool_damage: float = 10.0
## Segundos entre um golpe e outro.
@export var tool_cooldown: float = 0.5
## Vigor gasto por golpe.
@export var tool_stamina: float = 8.0
## O que a ferramenta rende em cada tipo de alvo (machado na árvore = madeira,
## machado na rocha = sílex, picareta na rocha = pedra). Alvo sem entrada não rende nada.
@export var tool_yields: Array[ToolYield] = []
## Torpor que cada golpe soma a um dino selvagem (porrete). Vale inteiro até tool_torpor_full_mass
## e, acima disso, cai na proporção da massa: nos grandes quase nada.
@export var tool_torpor: float = 0.0
## Massa do dino (DinoSpecies.body_mass, kg) até a qual o torpor do golpe entra inteiro.
@export var tool_torpor_full_mass: float = 20.0
## Tipo de munição que a arma dispara (o ammo_kind do item). Vazio = não dispara.
@export var accepts_ammo: StringName = &""

@export_group("Munição")
## Tipo de munição ("arrow" = flecha). A arma só aceita o tipo que ela declara em accepts_ammo.
## Sem tipo, ou com dano e torpor em 0, o item não é munição.
@export var ammo_kind: StringName = &""
## Dano que o projétil causa ao acertar um ser.
@export var ammo_damage: float = 0.0
## Torpor que o projétil soma ao dino que acertar (doma por nocaute).
@export var ammo_torpor: float = 0.0
## Se o projétil que erra vira um item no chão, no ponto do impacto.
@export var ammo_recoverable: bool = false


func is_canteen() -> bool:
	return canteen_sips > 0


## O jogador pode comer esta unidade (repõe fome ou sede).
func is_edible_by_player() -> bool:
	return player_food > 0.0 or player_thirst > 0.0


func is_perishable() -> bool:
	return spoil_epoch_seconds > 0.0


func is_kit() -> bool:
	return placed_scene != null


func is_egg() -> bool:
	return egg_species != &""


## Item que se coloca no mundo com a prévia do Builder (kit de construção ou ovo).
func is_placeable() -> bool:
	return is_kit() or is_egg()


func is_tool() -> bool:
	return tool_kind != &""


## Roupa ou escudo (vai nos slots de equipamento, fora a mão direita).
func is_wearable() -> bool:
	return equip_slot != EquipSlot.NONE


## Dá para equipar: ferramenta/arma (mão direita) ou peça de equipamento.
func is_equippable() -> bool:
	return is_tool() or is_wearable()


func is_shield() -> bool:
	return equip_slot == EquipSlot.OFF_HAND and block_reduction > 0.0


func is_saddle() -> bool:
	return saddle_species != &"" and saddle_level > 0


## Torpor de um golpe desta ferramenta num dino com esta massa.
func get_tool_torpor(body_mass: float) -> float:
	if tool_torpor <= 0.0:
		return 0.0
	return tool_torpor * minf(tool_torpor_full_mass / maxf(body_mass, 0.001), 1.0)


## O que esta ferramenta rende num alvo do grupo pedido, ou null (não rende nada).
func get_tool_yield(target_group: StringName) -> ToolYield:
	for entry in tool_yields:
		if entry != null and entry.item != null and entry.target_group == target_group:
			return entry
	return null


## Serve de munição (de alguma arma)?
func is_ammo() -> bool:
	return ammo_kind != &"" and (ammo_damage > 0.0 or ammo_torpor > 0.0)


## Esta munição serve na arma indicada?
func is_ammo_for(weapon: ItemData) -> bool:
	return weapon != null and weapon.accepts_ammo != &"" and is_ammo() and ammo_kind == weapon.accepts_ammo


## O tipo do item, deduzido dos campos acima.
func get_kind() -> Kind:
	if is_egg():
		return Kind.EGG
	if placed_scene != null:
		return Kind.BUILDING
	if tool_kind != &"":
		return Kind.TOOL
	if equip_slot != EquipSlot.NONE:
		return Kind.ARMOR
	if is_saddle():
		return Kind.SADDLE
	if ration_diet != &"":
		return Kind.RATION
	if food_value > 0.0 or player_food > 0.0:
		return Kind.FOOD
	return Kind.RESOURCE
