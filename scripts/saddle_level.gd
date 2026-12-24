class_name SaddleLevel
extends Resource
## Um nível de sela: o item que o representa e quanto dano ele corta.
##
## Cada nível é um ItemData próprio (o inventário guarda só id e quantidade).
## O jogo hoje só tem o nível 1; níveis 2 e 3 entram quando os materiais existirem.

## Chave do nome do nível em data/traducoes/texts.csv ("Sela rústica").
@export var name_key: String
## O item que o jogador carrega e coloca no dino.
@export var item: ItemData
## Fração do dano cortada (0,10 = 10%). Nunca passa de SaddleData.MAX_REDUCTION.
@export_range(0.0, 1.0) var damage_reduction: float = 0.1
## Só na sela de carga: quanto aumenta a capacidade de peso (0,15 = +15%). PROVISÓRIO (SHIRO).
## A armadura da sela de carga não vem daqui: é uma fração da de combate (SaddleData).
@export_range(0.0, 1.0) var capacity_bonus: float = 0.0
