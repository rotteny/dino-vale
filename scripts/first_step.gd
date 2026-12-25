class_name FirstStep
extends Resource
## Um passo dos "primeiros passos" (objetivo inicial). Só dado: quem avalia é FirstSteps.
## Spec: `docs/specs/primeiros-passos.md`.

## Domas que concluem o passo.
enum Tame { NONE, ANY, MOUNT }

## Id salvo no save do jogador: não renomear.
@export var id: StringName
## Chave do texto em data/traducoes/texts.csv. Aceita {e}, {bolsa} e {montar}.
@export var text_key: String

@export_group("Condição")
## Ids de item: fabricar qualquer um deles conclui.
@export var crafts: Array[StringName] = []
## Nomes de cena (sem .tscn): instalar qualquer um deles conclui.
@export var builds: Array[String] = []
## Conclui ao pôr comida num comedouro (`builds` então só serve para provar saves antigos).
@export var fills_feeder: bool = false
@export var tame: Tame = Tame.NONE
@export var mount: bool = false
## Conclui ao comer qualquer alimento (beber do cantil não conta).
@export var eats: bool = false
## Versão da lista em que o passo entrou. Passo mais novo que o save conta como feito para quem
## já passou dele (algum passo depois dele está feito).
@export var since: int = 1

@export_group("Contador")
## Elos em ordem: o contador mostra os ingredientes do primeiro que falta (e ele sobe na
## lista de criação). Vazio = sem receita.
@export var chain: Array[RecipeData] = []
## Texto de cada elo (sub-etapa), na ordem da cadeia. Vazio = usa `text_key` em todos.
@export var chain_text_keys: Array[String] = []
## Texto quando há um alvo da doma desmaiado por perto (vazio = não muda).
@export var asleep_text_key: String = ""
## Itens contados direto (frutas para a doma).
@export var items: Dictionary[ItemData, int] = {}
