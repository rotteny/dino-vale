class_name EquipmentRules
extends RefCounted
## Regras puras do equipamento: slots, tetos de proteção e a conta do escudo.
##
## Fica separado do nó Equipment para testar sem cena. Os números vêm de
## docs/specs/equipamento.md. Os tetos são constantes e não @export de cada item:
## uma peça nova (couro, quitina) não consegue estourá-los por engano.

## Os slots do personagem. A mão direita não guarda cópia: o dono é a barra rápida (Hotbar).
enum Slot { CHEST, LEGS, FEET, RIGHT_HAND, OFF_HAND }

## Quanto a roupa toda pode tirar do golpe (soma das peças, limitada).
const ARMOR_MAX_REDUCTION: float = 0.40
## Quanto roupa e escudo juntos podem tirar: o golpe nunca fica abaixo de 40%.
const TOTAL_MAX_REDUCTION: float = 0.60
## Cosseno do arco que o escudo cobre: 0,5 = 60 graus para cada lado.
const BLOCK_ARC_DOT: float = 0.5
## Vigor gasto por ponto de dano que o escudo absorveu.
const BLOCK_VIGOR_PER_DAMAGE: float = 1.5
## Vigor gasto por segundo com o escudo erguido (a regeneração fica parada).
const GUARD_VIGOR_PER_SECOND: float = 2.0
## Tamanho máximo aceito de um id vindo da rede.
const MAX_ID_LENGTH: int = 64

## Nome de cada slot salvo e enviado pela rede. O save guarda o nome, nunca o número.
const SLOT_KEYS: Dictionary[Slot, String] = {
	Slot.CHEST: "chest",
	Slot.LEGS: "legs",
	Slot.FEET: "feet",
	Slot.RIGHT_HAND: "right_hand",
	Slot.OFF_HAND: "off_hand",
}
## Os slots que o nó Equipment guarda (a mão direita é da barra).
const OWN_SLOTS: Array[Slot] = [Slot.CHEST, Slot.LEGS, Slot.FEET, Slot.OFF_HAND]


## O slot pelo nome. Devolve -1 para nome desconhecido (dado de rede ou de arquivo).
static func slot_from_key(key: Variant) -> int:
	if not (key is String or key is StringName):
		return -1
	for slot: Slot in SLOT_KEYS:
		if SLOT_KEYS[slot] == String(key):
			return slot
	return -1


## Em que slot o item vai: ferramenta na mão direita, peça no slot dela. -1 se não se equipa.
static func slot_of(item: ItemData) -> int:
	if item == null:
		return -1
	if item.is_tool():
		return Slot.RIGHT_HAND
	match item.equip_slot:
		ItemData.EquipSlot.CHEST:
			return Slot.CHEST
		ItemData.EquipSlot.LEGS:
			return Slot.LEGS
		ItemData.EquipSlot.FEET:
			return Slot.FEET
		ItemData.EquipSlot.OFF_HAND:
			return Slot.OFF_HAND
	return -1


## O fator do golpe depois da roupa: 1 menos a soma das peças, com o teto da armadura.
static func armor_multiplier(total_reduction: float) -> float:
	return 1.0 - clampf(total_reduction, 0.0, ARMOR_MAX_REDUCTION)


## O fator final do golpe: roupa e escudo se multiplicam, mas o golpe nunca passa abaixo do teto total.
static func final_multiplier(armor: float, shield: float) -> float:
	return maxf(armor * shield, 1.0 - TOTAL_MAX_REDUCTION)


## O golpe vem de dentro do arco que o escudo cobre? As duas direções são achatadas no chão.
static func is_in_block_arc(facing: Vector3, to_source: Vector3) -> bool:
	facing.y = 0.0
	to_source.y = 0.0
	if facing.length() < 0.001 or to_source.length() < 0.001:
		return false
	return facing.normalized().dot(to_source.normalized()) >= BLOCK_ARC_DOT


## Vigor que o escudo gasta para absorver este tanto de dano.
static func block_cost(absorbed: float) -> float:
	return maxf(absorbed, 0.0) * BLOCK_VIGOR_PER_DAMAGE


## Id vindo da rede ou do save é aceito? Texto de tamanho razoável.
static func is_sane_id(value: Variant) -> bool:
	return (value is String or value is StringName) and String(value).length() <= MAX_ID_LENGTH
