class_name ItemData
extends Resource
## Descrição de um tipo de item (galho, pedra, fruta...).
##
## É só a "ficha" do item. Quantos o jogador tem fica no Inventory.

## Identificador único e estável. Será usado em saves e na rede.
@export var id: StringName
## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Peso de uma unidade, em quilos.
@export var weight: float = 1.0
## Forma mostrada quando o item está no chão.
@export var world_mesh: Mesh
## Quanto este item mata a fome de um dino. Com 0, não é comida.
@export var food_value: float = 0.0
## Se não vazio, o item é uma ração da dieta indicada ("herbivore",
## "carnivore") e serve na doma no lugar da comida comum.
@export var ration_diet: StringName
## Quantas vezes mais rápido a ração avança a doma, por unidade.
@export var taming_speed: float = 2.0
## Eficiência da doma perdida por ração (a comida comum perde mais).
@export var effectiveness_loss: float = 0.0
## Fração do tempo de mastigação da espécie; menor = o dino come de novo mais cedo.
@export var digestion_factor: float = 0.5
