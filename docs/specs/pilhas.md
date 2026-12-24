# Spec: pilhas por item (SHIRO, 2026-12-24, bloco 201)

Base lida no código do bloco 195: `scenes/player/inventory.gd`, `scenes/dinos/dino_bag.gd`, `scripts/storage_box.gd`, `storage_chest.gd`, `fridge.gd`, `feeder.gd`, `spoil_rules.gd`, `spoil_store.gd`, `spoil_clock.gd`. **Implementado no bloco 211**, menos os lugares da bolsa do dino (esperam a sela de carga). Onde o texto diverge das respostas do autor (seção 4), vale `docs/decisoes.md`.

## 0. Regras do autor e estado atual

Regras (2026-12-24):

1. Cada material tem uma pilha máxima (100 carnes, 200 madeiras). O inventário enche por peso ou por slots. Alguns materiais não empilham.
2. Numa pilha que estraga, só estraga **1 item por vez**, nunca a pilha inteira.
3. Ovo fertilizado não empilha: um slot por ovo, cada um com o seu estado.

Hoje:

| Onde | Como guarda | Limite |
|---|---|---|
| Jogador | `{item: quantidade}`; a grade tem 30 slots, um por tipo | só peso (80% sem correr, 100% parado; base 60 kg, +3 por ponto) |
| Bolsa do dino | `{item: quantidade}` | só peso (`bag_capacity`) |
| Baú / armário / camas | `{id: quantidade}`, desenhado em pilhas de 50 | 16 / 32 / 2 slots |
| Geladeira / cocho | `{id: quantidade}` | 60 unidades no total |
| Estrago | por tipo e contêiner: na virada, **todas** as velhas apodrecem de uma vez | contraria a regra 2 |

Correções de premissa: ferramentas e armas **não têm durabilidade** (spec `ferramentas-durabilidade.md`: não entrou); o `durability` dos kits é a vida da peça instalada. O cantil não guarda água em cada unidade: os goles são um total do jogador (`canteen_sips`), limitado por 4 x número de cantis.

## 1. Pilha de cada item

Faixas: **200** material leve de obra; **100** padrão (minerais, comida, munição, sementes); **50** peça de construção; **20/10/5** consumível raro ou peça grande; **não empilha** o que se veste, se segura, tem estado próprio ou é um móvel. A pilha máxima é um dado do item (`ItemData.max_stack`, padrão 100), sem tabela no código. 120 itens, 61 não empilham.

| id | nome | pilha | kg/un | kg/pilha cheia | motivo |
|---|---|---|---|---|---|
| `arrow` | Flecha | 100 | 0,1 | 10 | munição |
| `arrow_iron` | Flecha de ferro | 100 | 0,1 | 10 | munição |
| `arrow_sleep` | Flecha de sono | 100 | 0,1 | 10 | munição |
| `axe` | Machado | não empilha | 2 | - | ferramenta/arma de mão |
| `axe_hardened` | Machado reforçado | não empilha | 2,5 | - | ferramenta/arma de mão |
| `axe_iron` | Machado de ferro | não empilha | 3 | - | ferramenta/arma de mão |
| `boots_iron` | Botas de ferro | não empilha | 3 | - | roupa, armadura ou escudo |
| `boots_thatch` | Botas de palha | não empilha | 0,4 | - | roupa, armadura ou escudo |
| `bow` | Arco | não empilha | 1,5 | - | ferramenta/arma de mão |
| `canteen` | Cantil | não empilha | 0,3 | - | cada cantil soma goles; o custo é o slot |
| `cement_paste` | Pasta de cimento | 100 | 0,5 | 50 | material comum (padrão) |
| `charcoal` | Carvão vegetal | 100 | 0,3 | 30 | material comum (padrão) |
| `chest_iron` | Peitoral de ferro | não empilha | 6 | - | roupa, armadura ou escudo |
| `corn_ear` | Espiga de milho | 100 | 0,25 | 25 | comida colhida |
| `corn_roasted` | Milho assado | 100 | 0,25 | 25 | comida colhida |
| `dung` | Esterco | 100 | 0,2 | 20 | material comum (padrão) |
| `egg_ankylosaurus` | Ovo fértil de Anky | não empilha | 5 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_brontosaurus` | Ovo fértil de Bronto | não empilha | 10 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_carnotaurus` | Ovo fértil de Carno | não empilha | 5 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_citipati` | Ovo fértil de Citi | não empilha | 3 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_compsognathus` | Ovo fértil de Comp | não empilha | 0,5 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_deinonychus` | Ovo fértil de Nychus | não empilha | 2 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_dodo` | Ovo de dodô | 20 | 0,3 | 6 | ovo não fertilizado: ingrediente, sem estado |
| `egg_dodo_fertile` | Ovo fértil de dodô | não empilha | 0,5 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_parasaurolophus` | Ovo fértil de Parasauro | não empilha | 4 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_stegosaurus` | Ovo fértil de Stego | não empilha | 5 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_triceratops` | Ovo fértil de Trike | não empilha | 6 | - | ovo fertilizado: estado próprio (regra do autor) |
| `egg_tyrannosaurus` | Ovo fértil de Rex | não empilha | 8 | - | ovo fertilizado: estado próprio (regra do autor) |
| `fertilizer` | Adubo | 100 | 0,2 | 20 | material comum (padrão) |
| `fiber` | Fibra | 200 | 0,1 | 20 | material de obra a granel |
| `flint` | Sílex | 100 | 0,4 | 40 | mineral denso |
| `food_rotten` | Comida estragada | 100 | 0,1 | 10 | mesma pilha da carne / do que apodrece |
| `gunpowder` | Pólvora | 100 | 0,1 | 10 | material comum (padrão) |
| `herb` | Planta venenosa | 100 | 0,1 | 10 | material comum (padrão) |
| `hide` | Couro | 100 | 0,8 | 80 | material comum (padrão) |
| `iron_ingot` | Lingote de ferro | 100 | 1,2 | 120 | mineral denso |
| `kit_campfire` | Fogueira | não empilha | 3 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_carpenter_bench` | Bancada de carpinteiro | não empilha | 14,6 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_composter` | Composteira | não empilha | 7 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_cooking_pot` | Panela | não empilha | 5 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_feeder` | Comedouro | não empilha | 4 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_forge` | Forja | não empilha | 40 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_fridge` | Geladeira | não empilha | 12,2 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_garden_bed` | Canteiro | 10 | 2,4 | 24 | canteiro: instalado em fileiras |
| `kit_henhouse` | Galinheiro | não empilha | 6 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_pestle` | Pilão | não empilha | 4 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_rustic_workbench` | Bancada rústica | não empilha | 6 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_sawmill` | Serraria | não empilha | 8 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_sleeping_bag` | Saco de dormir | não empilha | 2 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_smith_table` | Mesa de ferreiro | não empilha | 15,6 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_stone_floor` | Fundação de pedra | 50 | 7,2 | 360 | peça de obra: usada em quantidade |
| `kit_storage_chest` | Baú | não empilha | 5 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_thatch_door` | Porta de palha | 50 | 1,8 | 90 | peça de obra: usada em quantidade |
| `kit_thatch_floor` | Piso de palha | 50 | 0,4 | 20 | peça de obra: usada em quantidade |
| `kit_thatch_roof` | Teto de palha | 50 | 1 | 50 | peça de obra: usada em quantidade |
| `kit_thatch_wall` | Parede de palha | 50 | 1,1 | 55 | peça de obra: usada em quantidade |
| `kit_wardrobe` | Armário | não empilha | 10 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_well` | Poço rústico | não empilha | 8 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_wood_bed` | Cama de madeira | não empilha | 6 | - | móvel/máquina: volume grande, instalado um a um |
| `kit_wood_column` | Coluna de madeira | 50 | 2,8 | 140 | peça de obra: usada em quantidade |
| `kit_wood_door` | Porta de madeira | 50 | 2,7 | 135 | peça de obra: usada em quantidade |
| `kit_wood_fence` | Cerca de madeira | 50 | 1,3 | 65 | peça de obra: usada em quantidade |
| `kit_wood_floor` | Fundação de madeira | 50 | 3,6 | 180 | peça de obra: usada em quantidade |
| `kit_wood_gate` | Portão médio | 5 | 5,2 | 26 | portão: peça grande e rara |
| `kit_wood_gate_giant` | Portão gigante | 5 | 16,8 | 84 | portão: peça grande e rara |
| `kit_wood_roof` | Teto de madeira | 50 | 1,8 | 90 | peça de obra: usada em quantidade |
| `kit_wood_stairs` | Escada de madeira | 50 | 3,2 | 160 | peça de obra: usada em quantidade |
| `kit_wood_stairs_wide` | Escadaria de madeira | 50 | 7,6 | 380 | peça de obra: usada em quantidade |
| `kit_wood_wall` | Parede de madeira | 50 | 2,4 | 120 | peça de obra: usada em quantidade |
| `legs_iron` | Grevas de ferro | não empilha | 5 | - | roupa, armadura ou escudo |
| `lilac_berry` | Lilosa | 100 | 0,1 | 10 | comida colhida |
| `match` | Fósforo | 100 | 0,05 | 5 | material comum (padrão) |
| `meat` | Carne crua | 100 | 0,5 | 50 | âncora do autor |
| `meat_cooked` | Carne assada | 100 | 0,5 | 50 | mesma pilha da carne / do que apodrece |
| `meat_rotten` | Carne podre | 100 | 0,5 | 50 | mesma pilha da carne / do que apodrece |
| `memory_tea` | Chá da memória | 10 | 0,2 | 2 | consumível raro (zera pontos) |
| `narcotic` | Narcótico | 100 | 0,1 | 10 | material comum (padrão) |
| `orange` | Laranja | 100 | 0,2 | 20 | comida colhida |
| `ore` | Minério de ferro | 100 | 1 | 100 | mineral denso |
| `pants_fiber` | Calça de fibra | não empilha | 0,6 | - | roupa, armadura ou escudo |
| `pickaxe` | Picareta | não empilha | 2 | - | ferramenta/arma de mão |
| `pickaxe_hardened` | Picareta reforçada | não empilha | 2,5 | - | ferramenta/arma de mão |
| `pickaxe_iron` | Picareta de ferro | não empilha | 3 | - | ferramenta/arma de mão |
| `plank` | Tábua | 200 | 0,6 | 120 | material de obra a granel |
| `potato` | Batata | 100 | 0,3 | 30 | comida colhida |
| `potato_baked` | Batata assada | 100 | 0,3 | 30 | comida colhida |
| `ration_carnivore` | Ração carnívora | 100 | 0,3 | 30 | ração |
| `ration_herbivore` | Ração herbívora | 100 | 0,3 | 30 | ração |
| `red_berry` | Vermelhona | 100 | 0,1 | 10 | comida colhida |
| `saddle_ankylosaurus` | Sela de Anky | não empilha | 8 | - | sela: peça única, por espécie e nível |
| `saddle_ankylosaurus_2` | Sela de couro de Anky | não empilha | 8 | - | sela: peça única, por espécie e nível |
| `saddle_ankylosaurus_3` | Sela reforçada de Anky | não empilha | 8 | - | sela: peça única, por espécie e nível |
| `saddle_carnotaurus` | Sela de Carno | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_carnotaurus_2` | Sela de couro de Carno | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_carnotaurus_3` | Sela reforçada de Carno | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_deinonychus` | Sela de Nychus | não empilha | 3 | - | sela: peça única, por espécie e nível |
| `saddle_deinonychus_2` | Sela de couro de Nychus | não empilha | 3 | - | sela: peça única, por espécie e nível |
| `saddle_deinonychus_3` | Sela reforçada de Nychus | não empilha | 3 | - | sela: peça única, por espécie e nível |
| `saddle_parasaurolophus` | Sela de Parasauro | não empilha | 4 | - | sela: peça única, por espécie e nível |
| `saddle_parasaurolophus_2` | Sela de couro de Parasauro | não empilha | 4 | - | sela: peça única, por espécie e nível |
| `saddle_parasaurolophus_3` | Sela reforçada de Parasauro | não empilha | 4 | - | sela: peça única, por espécie e nível |
| `saddle_stegosaurus` | Sela de Stego | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_stegosaurus_2` | Sela de couro de Stego | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_stegosaurus_3` | Sela reforçada de Stego | não empilha | 7 | - | sela: peça única, por espécie e nível |
| `saddle_triceratops` | Sela de Trike | não empilha | 6 | - | sela: peça única, por espécie e nível |
| `saddle_triceratops_2` | Sela de couro de Trike | não empilha | 6 | - | sela: peça única, por espécie e nível |
| `saddle_triceratops_3` | Sela reforçada de Trike | não empilha | 6 | - | sela: peça única, por espécie e nível |
| `seed_corn` | Semente de milho | 100 | 0,02 | 2 | semente |
| `seed_orange` | Semente de laranja | 100 | 0,02 | 2 | semente |
| `seed_potato` | Semente de batata | 100 | 0,02 | 2 | semente |
| `seed_turnip` | Semente de nabo | 100 | 0,02 | 2 | semente |
| `shield_wood` | Escudo de madeira | não empilha | 3 | - | roupa, armadura ou escudo |
| `shirt_fiber` | Camisa de fibra | não empilha | 0,8 | - | roupa, armadura ou escudo |
| `stew` | Ensopado | 20 | 0,6 | 12 | refeição pronta: não vira estoque infinito |
| `stone` | Pedra | 100 | 1 | 100 | mineral denso |
| `tanned_hide` | Couro curtido | 100 | 0,7 | 70 | material comum (padrão) |
| `thatch` | Palha | 200 | 0,1 | 20 | material de obra a granel |
| `turnip` | Nabo | 100 | 0,3 | 30 | comida colhida |
| `wood` | Madeira | 200 | 0,5 | 100 | âncora do autor |
| `yellow_berry` | Amarola | 100 | 0,1 | 10 | comida colhida |

## 2. Slots por inventário

Um slot guarda uma pilha: um tipo, até `max_stack`, e o relógio de estrago se for perecível. O mesmo tipo pode ocupar vários slots. A posição do slot é do jogador (arrastar e dividir).

| Inventário | Slots | Limite de peso | Observação |
|---|---|---|---|
| Jogador | **30** | 60 a 135 kg (mole, como hoje) | roupa e escudo **vestidos** não ocupam slot (o peso continua) |
| Barra rápida | não muda | - | aponta para o tipo, não para o slot |
| Dino sem sela de carga | **4** | o da espécie | vale sem sela ou com a de combate (`selas-combate-e-carga.md`) |
| Compsognathus | 4 | 6 kg | não tem sela |
| Citipati | 4 | 30 kg | não tem sela |
| Deinonychus com sela de carga | 8 | 43.75 kg | |
| Parasaurolophus com sela de carga | 20 | 375 kg | |
| Carnotaurus com sela de carga | 20 | 400 kg | |
| Tyrannosaurus com sela de carga | 24 | 562.5 kg | quando domável |
| Stegosaurus com sela de carga | 30 | 625 kg | |
| Triceratops com sela de carga | 30 | 687.5 kg | |
| Ankylosaurus com sela de carga | 30 | 750 kg | |
| Brontosaurus com sela de carga | 48 | 1500 kg | quando domável |
| Dodo | 0 | sem bolsa | |
| Baú | 16 | sem | igual a hoje |
| Armário | 32 | sem | igual a hoje |
| Cama de madeira | 2 | sem | igual a hoje |
| Geladeira | **12** | sem | hoje 60 unidades (pergunta 5) |
| Cocho | **8** | sem | hoje 60 unidades; o aviso de "quase vazio" vira: menos de 25% dos slots cheios de uma pilha |

Decisão do autor (2026-12-24): 4 espaços sem sela de carga; com ela, a tabela acima. `bag_slots` (espécie) é o número com a sela de carga e `base_bag_slots` = 4. Os pontos de Carga aumentam o peso, não os slots; a sela de carga multiplica o peso por 1,25 (proposta). Receitas, troca e migração em `selas-combate-e-carga.md`.

**Máquinas** (fogueira, forja, serraria, compostor, panela, pilão, postos, galinheiro): não mudam. Cada compartimento já é de um tipo só, com limite próprio (forja 40/40/20/20, serraria 40/20, compostor 20/10, fogueira fila 6 e saída 12, posto 100, galinheiro 30), quase sempre menor que a pilha. Entrada e saída não são slots arrastáveis. Exceção: a fila e a saída da fogueira guardam perecíveis e passam a usar o relógio da seção 4.

### Qual limite pega primeiro

A tabela abaixo supõe os dinos **com** sela de carga e sem o x1,25; a comparação com 4 slots está em `selas-combate-e-carga.md`.

Unidades que cabem = o menor entre `kg / peso unitário` (peso) e `slots x pilha` (tudo num item só).

| Carga de um item só | Jogador 60 kg | Jogador 135 kg | Trike/Anky | Bronto |
|---|---|---|---|---|
| Madeira (0,5 kg; pilha 200) | **peso**: 120 (menos de 1 pilha) | **peso**: 270 | **peso**: 1100 a 1200 (6 slots) | **peso**: 2400 (12 de 48) |
| Pedra (1 kg; 100) | **peso**: 60 | **peso**: 135 | **peso**: 550 a 600 | **peso**: 1200 |
| Carne (0,5 kg; 100) | **peso**: 120 | **peso**: 270 | **peso**: 1100 a 1200 | **peso**: 2400 |
| Fibra (0,1 kg; 200) | **peso**: 600 | **peso**: 1350 | Anky: **slot** (6000 = 6000) | **slot**: 9600 |
| Fruta (0,1 kg; 100) | **peso**: 600 | **peso**: 1350 | **slot**: 3000 | **slot**: 4800 |

Para o jogador, madeira, pedra e carne sempre enchem por peso. O slot pega por **variedade**: cada ferramenta, sela, ovo ou móvel custa um dos 30. Quem leva 2 machados, 2 picaretas, arco, cantil, 3 selas e 4 ovos gasta 12.

## 3. Coletar com o inventário cheio

Peso continua mole (entra e deixa o jogador pesado; 100% parado). **Slot é duro:** sem pilha parcial nem slot vazio, o item não entra. Regra única: **o que não cabe fica na origem; a coleta nunca joga item no chão sozinha.** Aceita o que couber e deixa o resto. Aviso "Inventário sem espaço" no máximo 1 a cada 5 s.

| Situação | Sem slot |
|---|---|
| Coleta à mão ou com ferramenta (árvore, pedra, arbusto, grama, flor, carcaça) | não coleta e **não consome o recurso**; avisa |
| Item no chão, sacolinha de morte | continua lá com o que sobrou |
| Retirar de máquina, horta, baú, bolsa | continua lá |
| Criar na bancada | recusa **antes** de gastar (conta os slots que os ingredientes liberam) |
| Desmontar peça (devolução) | recusa a desmontagem, como o `NOTICE_STRUCT_FULL` de hoje |
| Semente de brinde ao colher | perde-se (já é sorte; sem aviso extra) |
| Tirar sela ou carga do dino | recusa |
| Trocar sela de carga com mais de 4 pilhas na bolsa | recusa a troca |
| Golpe de dino no recurso | cada item que não cabe fica no recurso; os outros entram. `notify_full`, como hoje |
| Colhedor de frutas | volta ao posto quando nenhuma fruta cabe |
| Therizino coletor (futuro) | **para onde está** (decisão do autor) quando o peso chega a 100% **ou** nada do que ele coleta cabe em slot |

O peso da bolsa mantém o arredondamento de hoje (`ceili`: a última unidade pode passar um pouco).

## 4. Estrago: 1 item por vez

> **Resposta do autor (2026-12-24):** 1 item por vez e o relógio da pilha **reinicia inteiro** a cada perda; a carne podre também estraga e some. Isso substitui o passo curto (`spoil_step_seconds` = época/6), as contas de tempo abaixo, o critério 6 e a pergunta 1. Refazer esta seção antes do bloco (b).

### Hoje

Duas gerações por tipo e contêiner: na virada da época, todas as unidades velhas apodrecem juntas e as frescas viram velhas. Cada unidade dura de 1 a 2 épocas. Uma caçada grande apodrece em bloco.

### Proposta: um relógio por pilha

Recomendo **não** dar validade a cada unidade: 100 carnes seriam 100 números no save e na rede, e para o jogador o resultado seria o mesmo. Cada pilha perecível guarda `left` (segundos até perder **1** unidade). Ao zerar, 1 unidade vira o podre e o relógio recomeça com o **passo**.

- Primeira perda: `spoil_epoch_seconds` (valor de hoje).
- Perdas seguintes: `spoil_step_seconds` = época / 6.

Sem a primeira folga, 1 carne sozinha duraria só 60 s; sem o passo curto, 100 carnes levariam 10 h e o estrago deixaria de existir.

| Comida | 1ª perda | Depois, 1 a cada | 1 un. acaba em | 10 un. | 100 un. | 100 un. na geladeira (5x) |
|---|---|---|---|---|---|---|
| Carne crua | 6 min | 60 s | 6 min | 15 min | 105 min | 8,75 h |
| Carne assada | 12 min | 2 min | 12 min | 30 min | 3,5 h | 17,5 h |
| Fruta | 10 min | 100 s | 10 min | 25 min | 2,9 h | 14,6 h |
| Legume, ensopado | 20 min | 200 s | 20 min | 50 min | 5,8 h | 29 h |
| Ração | 40 min | 400 s | 40 min | 100 min | 11,7 h | 58 h |

Numa sessão de 30 min, uma pilha de 100 carnes perde 25 (assada: 10; fruta: 13).

Fator do contêiner (o relógio da pilha anda `delta / fator`): jogador, chão e sacolinha 1x; bolsa e cocho 2x; geladeira 5x; baú e armário 1x. Com o jogo fechado nada estraga, como hoje.

### Juntar, dividir, gastar

| Ação | Regra | Por quê |
|---|---|---|
| Juntar pilhas | a pilha resultante fica com o **menor** `left` | nunca rejuvenesce; o custo é no máximo 1 unidade adiantada |
| Dividir | as duas partes **copiam** o `left` | senão dividir e juntar zeraria o relógio para sempre |
| Mover para slot vazio ou outro contêiner | leva o `left`; só o fator muda | dispensa a conta de fase do `SpoilStore` |
| Entrada nova em slot vazio (coleta) | `left` = época cheia | |
| Entrada nova em pilha existente | mantém o `left` da pilha (é o menor) | |
| Gastar, comer, alimentar | tira primeiro da pilha com menor `left`; não reinicia o relógio | "o mais velho sai primeiro" |
| Gastar não perecível | tira primeiro da menor pilha | libera slot |
| Carne de carcaça com idade | idade >= 2 épocas: podre (como hoje); senão `left = max(época - idade, passo)` | |

Juntar sempre compensa (N pilhas perdem N unidades por passo). Isso é intencional: empilhar é o natural. Quem **quiser** carne podre (narcótico) divide: 20 carnes em 1 pilha levam 25 min para apodrecer todas; em 5 pilhas de 4, 9 min, ao custo de 5 slots (hoje: até 12 min).

**Podre sem espaço:** a unidade podre entra em pilha parcial ou no slot liberado. Se não houver, é descartada com aviso. O recipiente nunca passa do número de slots.

### Ovo fertilizado

`max_stack = 1`. Cada ovo ocupa um slot e leva consigo espécie, genes, dono, choco e integridade; arrastar move o ovo com o estado, sem dividir. Estrago de ovo segue a regra própria (`EggRules`) e libera o slot. A grade mostra o choco e a integridade de cada um; colocar no ninho ou largar usa o ovo **daquele slot** (hoje `take_egg` pega o primeiro da espécie). Baú, armário e bolsa continuam recusando ovo, como hoje.

O `egg_dodo` (sem `egg_species`) é o ovo não fertilizado: ingrediente, empilha 20.

## 5. Migração dos saves

Nada é apagado nem jogado no chão.

- `SaveGame.VERSION` continua 1 (versão diferente é recusada). Os slots entram como **campo novo** lido com `.get`; sem ele, converte-se o `{id: quantidade}`.
- Conversão: na ordem do `Catalog`, cada quantidade vira pilhas cheias mais uma sobra. Ovos: um slot por estado salvo.
- Perecíveis: se o save tinha unidades velhas daquele item, todas as pilhas dele recebem o tempo restante do relógio global salvo (mínimo: 1 passo); senão, a época cheia.
- **Slots a mais:** o inventário carrega inteiro como excedente (linhas extras na grade). Pode tirar, juntar e usar; não recebe slot novo enquanto ocupar o limite ou mais. Some sozinho.
- Vale para jogador, bolsa, baú, armário, geladeira, cocho e sacolinha. Atenção: hoje `StorageBox.load_save_data` corta o que passa da capacidade e `DinoBag.load_save_data` corta por peso; o corte por slot **não** pode existir.
- Geladeira e cocho cabem com folga (60 unidades viram 8 ou 12 slots). Um baú cheio de hoje (800 unidades) cabe nas pilhas novas.
- Save é dado não confiável: quantidade cortada em `max_stack` (a sobra vira outra pilha, com teto de slots excedentes de 200), `left` entre 0 e a época, id desconhecido ignorado.

## 6. Perguntas ao autor

1. **Ritmo do estrago:** respondido: 1 por vez, com o relógio reiniciando inteiro (seção 4).
2. **Carne podre sem espaço:** descartar ou cair no chão? Recomendo descartar (sem lixo de itens pelo mapa).
3. **Roupa vestida ocupa slot?** Respondido: não; roupa e equipamento vestidos liberam espaço.
4. **Peças de construção em 50, portão 5, canteiro 10, móveis 1?** Recomendo sim.
5. **Geladeira 12 slots e cocho 8, no lugar de 60 unidades?** É um aumento grande (até 1200 e 800 unidades). Recomendo sim, pelas bases com centenas de dinos; se quiser a geladeira apertada, 6 e 4.
6. **Slots por dino:** respondido: 4 sem sela de carga; a tabela da seção 2 com ela. O que falta está em `selas-combate-e-carga.md`, seção 7.
7. **Jogador com 30 slots fixos?** Recomendo sim; Carga já cresce em peso.
8. **Semente sem espaço se perde?** Recomendo sim.

## 7. Critérios de aceite (`SORA`)

1. `ItemData.max_stack` e `spoil_step_seconds` nos `.tres`, com os valores das tabelas; `DinoSpecies.bag_slots` nas espécies (com sela de carga; 4 sem ela).
2. Um mesmo modelo de pilhas (slot: id, quantidade, `left`, estado do ovo) para jogador, bolsa e caixas; só o host altera; pedidos por **índice de slot**, validados (dono, distância, faixa, quantidade).
3. Nenhuma operação deixa pilha acima de `max_stack` nem cria ou apaga unidade (teste: somas antes e depois de mover, dividir, juntar, morrer e recolher).
4. 101 carnes em inventário vazio viram 100 + 1; 2 machados ocupam 2 slots; 2 ovos da mesma espécie ocupam 2 slots com estados diferentes.
5. Sem slot: cada linha da seção 3 tem teste; recurso do mundo não é consumido; criar não gasta ingrediente.
6. Estrago: uma pilha de 100 carnes perde exatamente 1 aos 360 s e 1 a cada 60 s depois; geladeira 5x, cocho e bolsa 2x.
7. Juntar usa o menor `left`; dividir copia; dividir e juntar em sequência não atrasa a próxima perda.
8. Um quadro longo (delta grande) tira várias unidades na conta certa e nunca fica negativo.
9. Save antigo carrega sem perder unidade, ovo ou idade; excedente aparece e esvazia; salvar e carregar mantém posição e `left`.
10. Co-op: o convidado vê as mesmas pilhas e ovos; pedido forjado (slot inexistente, quantidade negativa) é descartado.
11. Feito em duas etapas testáveis: (a) pilhas e slots; (b) relógio por pilha, removendo o `old`, o `SpoilStore` e o relógio global.

## 8. Calculado e a validar jogando

**Calculado:** capacidades, limite que pega primeiro, tempos de estrago.

**Só jogando:** se 30 slots apertam com ovos e selas; se 1 perda por minuto é sentida como justa; se o narcótico fica escasso com a carne apodrecendo devagar em pilha grande; se o descarte da carne podre irrita; se 48 slots do Brontosaurus ficam navegáveis na tela e no controle.
