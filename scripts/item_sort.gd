class_name ItemSort
extends RefCounted
## Organizar o inventário (bloco 225b): junta as pilhas incompletas do mesmo item e ordena pelo
## critério escolhido. Regra pura sobre as pilhas de ItemStacks; quem roda é o host.

enum Mode { NAME, WEIGHT, KIND }

## Nome de cada modo, na ordem do enum (é o que vai para as configurações).
const MODE_NAMES: Array[String] = ["name", "weight", "kind"]
const MODE_KEYS: Array[String] = ["ORGANIZE_NAME", "ORGANIZE_WEIGHT", "ORGANIZE_KIND"]
const MAX_LOCALE_LENGTH: int = 16
## Ordem das categorias no modo por tipo.
const KIND_ORDER: Array[ItemData.Kind] = [
	ItemData.Kind.RESOURCE, ItemData.Kind.FOOD, ItemData.Kind.RATION, ItemData.Kind.TOOL,
	ItemData.Kind.ARMOR, ItemData.Kind.SADDLE, ItemData.Kind.BUILDING, ItemData.Kind.EGG,
]
## Letras acentuadas e a letra com que se ordenam.
const ACCENTS: Dictionary[String, String] = {
	"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "ê": "e", "è": "e", "í": "i",
	"ó": "o", "ô": "o", "õ": "o", "ö": "o", "ú": "u", "ü": "u", "ç": "c",
}


## O pedido vem de fora: o modo e o idioma estão na faixa?
static func is_valid_request(mode: int, locale: String) -> bool:
	return mode >= 0 and mode < MODE_NAMES.size() and locale.length() <= MAX_LOCALE_LENGTH


## Nome como se ordena: traduzido no idioma de quem pediu, em minúsculas e sem acento.
static func sort_name(item: ItemData, locale: String) -> String:
	var translation := TranslationServer.get_translation_object(locale)
	var text := String(translation.get_message(item.name_key)) if translation != null else ""
	if text.is_empty():
		text = String(TranslationServer.translate(item.name_key))
	text = text.to_lower()
	for accented: String in ACCENTS:
		text = text.replace(accented, ACCENTS[accented])
	return text


## As pilhas juntadas e em ordem, sem lugares vazios. Só as incompletas se juntam (cada item até
## `max_stack`), e o que se juntou fica com o menor relógio de estrago. Ovos não se juntam.
static func arranged(stacks: Array[Dictionary], mode: Mode, locale: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var partial: Dictionary[ItemData, Array] = {}
	for stack in stacks:
		if stack.is_empty():
			continue
		var item: ItemData = stack["item"]
		if stack.has("egg") or int(stack["amount"]) >= item.max_stack:
			result.append(stack)
			continue
		if not partial.has(item):
			partial[item] = []
		partial[item].append(stack)
	for item: ItemData in partial:
		var group: Array = partial[item]
		if group.size() == 1:
			result.append(group[0])
			continue
		var total := 0
		var left := INF
		for stack: Dictionary in group:
			total += int(stack["amount"])
			left = minf(left, float(stack["left"]))
		while total > 0:
			var here := mini(total, item.max_stack)
			result.append({"item": item, "amount": here, "left": left})
			total -= here
	var names: Dictionary[ItemData, String] = {}
	for stack in result:
		var item: ItemData = stack["item"]
		if not names.has(item):
			names[item] = sort_name(item, locale)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _before(a, b, mode, names))
	return result


static func _before(a: Dictionary, b: Dictionary, mode: Mode, names: Dictionary[ItemData, String]) -> bool:
	var first: ItemData = a["item"]
	var second: ItemData = b["item"]
	if mode == Mode.WEIGHT:
		var heavy := first.weight * int(a["amount"])
		var light := second.weight * int(b["amount"])
		if not is_equal_approx(heavy, light):
			return heavy > light
	elif mode == Mode.KIND:
		var rank := KIND_ORDER.find(first.get_kind())
		var other := KIND_ORDER.find(second.get_kind())
		if rank != other:
			return rank < other
	if names[first] != names[second]:
		return names[first].naturalnocasecmp_to(names[second]) < 0
	if first != second:
		return String(first.id) < String(second.id)
	if int(a["amount"]) != int(b["amount"]):
		return int(a["amount"]) > int(b["amount"])
	return float(a["left"]) < float(b["left"])
