# Spec: Oficinas (bancada de carpinteiro, Ankylosaurus, forja, mesa de ferreiro) (SHIRO, 2026-12-22)

Estado: proposta, nada implementado. Todo número é provisório e mora em Resource (`data/`), para o host de servidor dedicado ajustar. O GDD não foi consultado nesta rodada; a base são as regras anotadas em `docs/recursos.md`, `docs/decisoes.md` e as memórias do autor.

## 0. Base e ordem

**Experiência:** "montei o dino que arranca ferro da montanha, e agora a base é outra". Cada passo exige um dino diferente: Stego (madeira), carnívoro (couro), Ankylosaurus (minério e sílex).

Ordem (do mais simples ao mais pesado):

| Bloco | Conteúdo | Depende de | Nível do jogador | Tempo de jogo até o nível (2.000 XP/h) |
|---|---|---|---|---|
| 1 | Bancada de carpinteiro | serraria, bancada rústica | 8 | ~1,7 h |
| 2 | Ankylosaurus, veios e minério | bloco 1 (sela) | sela no 10; domar é livre | ~3 h |
| 3 | Fundação de pedra e forja | blocos 1 e 2 | 12 | ~4,7 h |
| 4 | Mesa de ferreiro e itens de ferro | bloco 3 | 15; armadura no 18 | ~8 h; ~13 h |

**Trava por nível (campo novo `RecipeData.required_level`, 0 = sem trava):** vale o nível de quem fabrica; usar e instalar o item não pede nível. Receita travada aparece na lista com "Nível {n}". O host valida no pedido de criação.

**Comum aos blocos:**
- Estação nova segue o padrão da bancada rústica: kit, `CraftingStation` com `station_id`, instala só sobre fundação, quebra com ela. Peso do kit = soma dos ingredientes.
- Cadeia de estações: mão, bancada rústica, bancada de carpinteiro, forja, mesa de ferreiro. O **forno de barro** de `recursos.md` (tijolo, vidro) fica para quando existir argila (ver D1).
- Save: só campos aditivos lidos com `.get`; `SaveGame.VERSION` continua 1.
- Rede: o host valida receita, nível, estação perto, ingredientes e espaço. Cliente só pede.

---

## 1. Bancada de carpinteiro

### 1.1 Receitas

| Item | Estação | Ingredientes | Nível | Efeito |
|---|---|---|---|---|
| Kit bancada de carpinteiro (`carpenter_bench`) | bancada rústica | 12 tábuas, 6 madeira, 4 pedra, 4 fibra | 8 | libera esta tabela |
| Couro curtido (`tanned_hide`, 0,7 kg) | carpinteiro | 2 couro + 1 carvão vegetal | 8 | insumo de sela 2, fole e ferro |
| Machado reforçado (2,5 kg) | carpinteiro | 2 tábuas + 3 sílex + 4 fibra | 8 | 1 madeira a cada **7** golpes (hoje 10); 6 de Vigor (hoje 8) |
| Picareta reforçada (2,5 kg) | carpinteiro | 2 tábuas + 3 sílex + 4 fibra | 8 | 1 pedra a cada 7 golpes; 6 de Vigor |
| Selas nível 2 (Trike, Stego, Parasauro, Carno) | carpinteiro | sela nível 1 + 2 couro curtido + 8 fibra + 4 tábuas | 10 | redução de 10% para **20%** |
| Sela de Ankylosaurus nível 1 (8 kg) | carpinteiro | 8 tábuas + 10 fibra + 4 couro + 10 palha | 10 | monta o Anky; 10% (entra no código junto do bloco 2) |

- Criação instantânea, como hoje (espera sem decisão é defeito).
- Melhorar sela: a sela velha é ingrediente, então precisa estar **na mochila** (tirar do dino, melhorar, selar de novo). Não pede código novo de melhoria.
- Ficam de fora (D3): besta, arco composto, corda (`rope`), bolsa de carga, móveis.

### 1.2 Contas
- Kit: 12 tábuas = 24 madeira + 6 = **30 madeira** = 2,5 árvores, 48 s de serra. Com o Stego (45 madeira/min) é menos de 1 min de coleta; o freio real é o nível 8.
- Machado reforçado: 4,5 x 10/7 = **6,4 madeira/min**. O Stego segue 7x à frente.
- Couro: carcaça de Trike (6 couro) = 3 curtidos; uma sela 2 pede 2 (uma carcaça de Stego ou Trike paga).

### 1.3 Critérios de teste
1. Sem bancada rústica perto, o kit não é criado; no nível 7 a receita mostra "Nível 8" e o host recusa o pedido forjado.
2. O kit instala sobre fundação e é recusado no chão; desmontar a fundação quebra a bancada com aviso.
3. Cada receita da tabela (menos a sela do Anky, testada no bloco 2) pede exatamente os ingredientes listados e exige a bancada de carpinteiro perto.
4. Machado reforçado: 21 golpes na árvore dão 3 madeira.
5. Sela 2 com a sela 1 selada no dino (fora da mochila): falta ingrediente. Na mochila: cria, consome a sela 1, e o dino selado passa a sofrer 20% menos.
6. Salvar e carregar mantém bancada, itens novos e nível da sela. Save antigo abre.
7. Duas instâncias: o cliente cria na bancada e o host e o cliente veem o mesmo inventário.

---

## 2. Ankylosaurus, veios e minério

**Função única: minério.** Regra já registrada (`decisoes.md` 2026-12-21): metal de veio, sílex de rocha e frutas do arbusto. Pedra continua do Doedicurus (futuro).

### 2.1 Modelo: falta
O pacote CC0 usado (Quaternius, "Animated LowPoly Dinosaurs") não tem Ankylosaurus entre os arquivos importados, e não há outro anquilossauro no projeto. Opções (D2):
- **Recomendado:** o `YATORA` deriva do `stegosaurus.fbx` (CC0 permite) no Blender: tira as placas, achata o corpo, põe osteodermos e a clava na cauda, mantém esqueleto e animações. Atualizar `CREDITS.md`.
- Para testar as regras antes: Stego tingido de cinza, menor, com um cone na cauda (como os chifres do Carnotauro). Continua parecendo Stego; só protótipo.
- Trocar de animal não resolve: outro anquilossaurídeo real (Euoplocephalus) tem o mesmo problema de modelo.

### 2.2 Atributos (`data/especies/ankylosaurus.tres`, apelido "Anky")

| Campo | Valor | Por quê |
|---|---|---|
| Vida / por nível / por ponto | 240 / 2,5% / 6% | abaixo de Stego 320 e Trike 260 (ordem do autor) |
| Força / por nível / por ponto | 22 / 1% / 5% | entre Stego 20 e Trike 25 |
| `strike_power_scale`, ciclo | 0,6, ~1,4 s | golpe de 13,2; 9,4 de dano por segundo |
| `strikes_behind`, alcance | sim, 3,2 m | clava na cauda, mesma regra e mira do Stego |
| Vigor / por ponto | 180 / 10% | |
| Carga / por ponto | **100 kg** / 5% | maior que Stego 80 e Trike 70: minério pesa |
| Andar / correr / montado | 1,1 / 4,0 / 3,0 m/s | o mais lento dos herbívoros montáveis |
| Torpor máximo | 120 | 6 flechas de sono no nível 1; ~16 no nível 30 |
| Doma | 8 frutas amarelas; ração herbívora aceita | couraçado, mais trabalhoso que o Stego (6) |
| Carne / couro | 7 / 5 | |
| Ovo (faixa de calor) / renascimento | 3,0 a 6,0 / 1.200 s | |
| Bando / temperamento | 1 (solitário) / pacífico, revida | |
| Corpo | ~5 m, altura 2,2 m, massa 5.000 | não passa na porta, passa no portão |
| Quebra pedra | não | só Rex e mamute |

Contas de luta (nível 1): o Carno mata o Anky em ~14 s e o Anky leva ~26 s para matar o Carno. O Carno segue vencendo.
Selvagens: 4 no mapa, na zona da serra e no pé das montanhas. Longe do início e perto do Carnotauro = o risco da expedição.

### 2.3 Fontes e coleta
- Item `ore` (Minério de ferro, 1,0 kg). Cobre fica para depois (D4).
- Fonte nova `ore_vein`: `ResourceNode` no grupo `ore_veins` usando a cena `ore_vein.tscn` como visual. Reserva **36 pontos, 2 por minério = 18 minérios**; renasce em **600 s** (`@export`); fundação impede renascer, como a rocha. **12 veios** no pé das montanhas.
- Sorteio dos veios com semente própria, depois de árvores e rochas: não pode mudar a posição das fontes que já existem em save.
- `GatherRule.Source` ganha `ROCK` e `VEIN` (no fim do enum). Regras do Anky: veio `k = 0,04` (minério), rocha `k = 0,06` (sílex), arbusto (um golpe esvazia).
- Jogador: picareta no veio, 1 minério a cada **20 golpes**. Machado não tira minério.

| Recurso | Anky nível 1 | Com 25% de golpes perdidos | Jogador | Vezes |
|---|---|---|---|---|
| Minério (0,53 por golpe) | 22,6/min | 17/min | 2,5/min | 7 a 9x |
| Sílex (0,79 por golpe) | 34/min | 25/min | 5/min (machado) | 5 a 7x |

Um veio dura ~48 s de Anky. 12 veios dão 12 x 18 / 600 s = **21,6 minérios/min**, o bastante para um Anky sem parar; num grupo com vários, o mapa é o gargalo (o host reduz o renascimento). Faixa segura de `k` do veio: 0,02 (3,4x a mão) a 0,06 (veio some em 32 s).

### 2.4 Critérios de teste
1. Anky selvagem aparece na serra, não ataca sem ser atacado e revida com a cauda só atrás e dos lados.
2. 6 flechas de sono derrubam um Anky nível 1; 8 frutas amarelas completam a doma.
3. Sem sela não monta; com a sela monta a 3,0 m/s e sofre 10% menos.
4. Golpe no veio põe minério na carga; golpe na rocha põe sílex; no arbusto, frutas; na árvore, nada.
5. Stego, Trike e Carnotauro não tiram minério. Carga cheia: o veio não gasta reserva.
6. Um veio dá exatamente 18 minérios, some e volta em 600 s; com fundação a menos da margem, não volta.
7. Picareta: 20 golpes no veio = 1 minério.
8. Mundo salvo antes do bloco carrega com árvores e rochas nos mesmos lugares; veios e Anky aparecem.
9. Duas instâncias: reserva do veio, carga e sela iguais nos dois lados.

---

## 3. Forja (o forno de fundição) e fundação de pedra

A regra do autor diz que o minério é queimado **na forja** e vira lingote. Aqui a forja é o forno; a fabricação fica na mesa de ferreiro (D1).

### 3.1 Receitas

| Item | Estação | Ingredientes | Nível |
|---|---|---|---|
| Kit fundação de pedra (`stone_floor`) | carpinteiro | 6 pedra + 2 tábuas | 12 |
| Kit forja (`forge`) | carpinteiro | 30 pedra + 8 tábuas + 4 couro curtido (fole) + 6 sílex | 12 |

- **Fundação de pedra:** `TIER_STONE = 2`, vida 400 (`@export`), mesma grade e mesmas regras; substitui fundação de madeira ou palha no lugar. Paredes, porta e teto de pedra **não** entram (D5).
- Forja só sobre fundação de pedra. Não há limite de forjas.

### 3.2 A máquina (mesmo molde da serraria)

| Modo (o jogador escolhe no painel) | Entrada | Sai | Tempo | Capacidade |
|---|---|---|---|---|
| Fundir | 2 minério + 1 carvão | 1 lingote de ferro (`iron_ingot`, 1,2 kg) | 20 s | 40 minério, 20 carvão, 20 lingotes |
| Carvoejar | 2 madeira | 1 carvão | 10 s | 40 madeira, 20 carvão |

- Trabalha sozinha, só com o mundo aberto; o jogador abastece e recolhe. Nenhum dino opera nem leva material.
- **Decisão com custo:** enquanto carvoeja, não funde. A fogueira também faz carvão (3 madeiras por 1), em paralelo, mas gasta 50% mais madeira.
- Trocar de modo zera o progresso, sem perder material.

### 3.3 Contas
- 1 forja = 3 lingotes/min = **6 minérios/min**. Um Anky (17 a 23/min) alimenta 3 forjas: construir a segunda é escolha (mais 30 pedra e 4 couro curtido).
- Kit completo de um jogador (bloco 4): 47 lingotes = 94 minérios + 47 carvões. Anky: ~5,5 min de coleta (mão: 38 min). Forja: 16 min fundindo + 8 min carvoejando = **~24 min passivos**, com o jogador fazendo outra coisa.
- Um lote cheio (20 lingotes) = 6 min 40 s.
- O kit da forja pesa ~40 kg (Carga base 60): dá para levar, sem folga.

### 3.4 Critérios de teste
1. Forja é recusada no chão e sobre fundação de madeira ou palha.
2. Fundir: 40 minério + 20 carvão dão 20 lingotes em 400 s; sem carvão, para e o painel diz o que falta.
3. Carvoejar: 40 madeira dão 20 carvões em 200 s.
4. Saída cheia pausa e guarda o progresso; nada se perde ao trocar de modo ou fechar o painel.
5. Desmontar ou quebrar a fundação derruba a forja e todo o conteúdo como pickups.
6. Salvar no meio de um lote e carregar mantém modo, entrada, saída e progresso; quantidades adulteradas no save são limitadas.
7. Dois jogadores no mesmo painel não duplicam item; quem entra tarde vê o estado atual.

---

## 4. Mesa de ferreiro e itens de ferro

### 4.1 Receitas

| Item | Estação | Ingredientes | Nível | Efeito |
|---|---|---|---|---|
| Kit mesa de ferreiro (`smith_table`), sobre fundação de pedra | carpinteiro | 5 lingotes + 6 tábuas + 6 pedra | 15 | libera esta tabela |
| Machado de ferro (3 kg) | mesa | 4 lingotes + 2 tábuas + 1 couro curtido | 15 | 1 madeira a cada 5 golpes; 22 de dano; 5 de Vigor |
| Picareta de ferro (3 kg) | mesa | 4 lingotes + 2 tábuas + 1 couro curtido | 15 | pedra a cada 5 golpes, minério a cada **10**; 5 de Vigor |
| Flecha de ferro x8 | mesa | 1 lingote + 2 madeira | 15 | 26 de dano (comum: 18); recuperável; serve no mesmo arco |
| Peitoral de ferro (6 kg) | mesa | 8 lingotes + 2 couro curtido | 18 | camisa, 16% (fibra: 8%) |
| Grevas de ferro (5 kg) | mesa | 6 lingotes + 2 couro curtido | 18 | calça, 12% (fibra: 6%) |
| Botas de ferro (3 kg) | mesa | 4 lingotes + 1 couro curtido | 18 | botas, 8% (palha: 4%) |
| Selas nível 3 (as cinco espécies) | mesa | sela nível 2 + 8 lingotes + 2 couro curtido | 18 | redução de **30%** (teto) |

### 4.2 Contas
- Armadura completa 36% (hoje 18%), abaixo do teto de 40% já no código; com escudo, o teto total de 60% segue valendo.
- Armadura completa de ferro pesa 14 kg (hoje 1,8): um quarto da Carga base de 60. Custo real de usar.
- Machado de ferro: 9 madeira/min (Stego 45: 5x). Picareta de ferro: 5 minério/min (Anky 17: 3,4x). Ferramenta nunca passa de um terço do dino; abaixo de 8 golpes por minério, a regra quebra.
- **Couro é o gargalo:** forja (4), 2 selas nível 2 (4), ferramentas (2), armadura (5) e 2 selas nível 3 (4) = 19 curtidos = **38 couros**, cerca de 6 carcaças de Trike ou Carnotauro (renascem em 20 a 25 min). Se travar no teste, fazer 1 couro por curtido (faixa 1 a 2).
- **Sumidouros:** não há durabilidade, então ferro em equipamento é gasto uma vez por jogador ou dino (~47 lingotes por jogador com 2 selas). O único gasto recorrente é a flecha de ferro (a perdida). Depois disso o ferro acumula até existirem armas rústicas, construção de metal ou vapor (D6).

### 4.3 Critérios de teste
1. Cada receita pede os ingredientes da tabela e a mesa perto; nível 14 (ou 17 para armadura e sela 3) é recusado pelo host.
2. Picareta de ferro: 10 golpes no veio = 1 minério; machado de ferro: 5 golpes na árvore = 1 madeira.
3. Flecha de ferro tira 26, a comum 18; as duas saem do mesmo arco e são recuperáveis.
4. Armadura completa: dano de 100 vira 64; com casal ou escudo, respeita o teto de 60%.
5. Sela 3 consome a sela 2 e o dino sofre 30% menos, nunca mais.
6. Equipamento e selas de ferro sobrevivem a save/load; ao morrer, vão para a sacolinha.
7. Cliente vê a armadura no boneco dos outros jogadores.

---

## 5. Economia resumida

| Recurso | Fonte | Ralo |
|---|---|---|
| Madeira / tábua | Stego, machado | estações, selas, carvão |
| Couro / curtido | carnívoro na carcaça, machado | selas 2 e 3, fole, ferro |
| Carvão | fogueira (3:1), forja (2:1) | curtir, fundir |
| Minério / lingote | Anky, picareta | mesa, ferramentas, flechas, armadura, selas 3 |
| Sílex | Anky, machado | ferramentas reforçadas, forja, fósforo |

XP: `material_tiers` ganha `iron` = 4 (criar rende 12 XP); `build_xp` de `stone` (10) já existe. Cotas atuais seguem valendo.

## 6. Quem pode quebrar

Só selvagem fere construção. O dano de dino em construção (etapa B) **ainda não existe no código**; a regra abaixo vai nos dados (`tier` e marca na espécie) e é testada quando ele existir.

| Construção | Material (tier) | Quem fere |
|---|---|---|
| Fundação e peças de palha (0) e madeira (1) | | qualquer selvagem |
| Fundação de pedra (2) | pedra | só Rex e mamute (Bronto e Anky não) |
| Bancada de carpinteiro | segue a fundação | cai só se a fundação cair |
| Forja e mesa de ferreiro | sobre pedra | na prática, só Rex e mamute, pela fundação |
| Metal (3, futuro) | metal | nenhum dino |

As estações não são alvo direto de golpe (não bloqueiam como barreira).

## 7. Rede e save

- IDs novos no `Catalog`: `ore`, `iron_ingot`, `tanned_hide`, ferramentas, armaduras, selas, kits, espécie `ankylosaurus`. ID desconhecido no load é descartado, como hoje.
- Veios: estado, reserva e tempo salvos como árvore e rocha; só o host consome.
- Forja: `mode`, `ore`, `wood`, `coal`, `ingots`, `progress`; host anda o relógio, replica e salva; pedido do cliente valida distância, tipo, quantidade e espaço.
- `required_level` é conferido no host contra o `PlayerProgress` do dono do pedido.
- Varia por servidor (`@export`): reserva e renascimento do veio, `k`, tempos da forja, níveis das receitas.

## 8. Textos (`data/traducoes/texts.csv`)

Receitas reusam o nome do item (`RECIPE_*` = `ITEM_*`); "(2)" e "(3)" nas selas seguem `SADDLE_LEVEL_*`.

| Chave | pt-BR | en |
|---|---|---|
| ITEM_KIT_CARPENTER_BENCH | Bancada de carpinteiro | Carpenter bench |
| STATION_CARPENTER_BENCH | Precisa de bancada de carpinteiro | Requires a carpenter bench |
| ITEM_TANNED_HIDE | Couro curtido | Tanned hide |
| ITEM_AXE_HARDENED | Machado reforçado | Reinforced axe |
| ITEM_PICKAXE_HARDENED | Picareta reforçada | Reinforced pickaxe |
| RECIPE_NEEDS_LEVEL | Nível {level} | Level {level} |
| SPECIES_ANKYLOSAURUS | Anquilossauro | Ankylosaurus |
| ITEM_SADDLE_ANKYLOSAURUS | Sela de Anky | Anky saddle |
| ITEM_EGG_ANKYLOSAURUS | Ovo de Anky | Anky egg |
| ITEM_ORE | Minério de ferro | Iron ore |
| ITEM_IRON_INGOT | Lingote de ferro | Iron ingot |
| ITEM_KIT_STONE_FLOOR | Fundação de pedra | Stone foundation |
| ITEM_KIT_FORGE | Forja | Forge |
| FORGE_MODE_SMELT | Fundir | Smelt |
| FORGE_MODE_CHARCOAL | Carvoejar | Burn charcoal |
| FORGE_NEEDS | Parada: falta {item} | Idle: missing {item} |
| FORGE_FULL | Parada: saída cheia | Idle: output full |
| PROMPT_FORGE | [E] Forja ({count} lingotes) | [E] Forge ({count} ingots) |
| NOTICE_NEEDS_STONE_FLOOR | Precisa de fundação de pedra | Needs a stone foundation |
| ITEM_KIT_SMITH_TABLE | Mesa de ferreiro | Smithing table |
| STATION_SMITH_TABLE | Precisa de mesa de ferreiro | Requires a smithing table |
| ITEM_AXE_IRON | Machado de ferro | Iron axe |
| ITEM_PICKAXE_IRON | Picareta de ferro | Iron pickaxe |
| ITEM_ARROW_IRON | Flecha de ferro | Iron arrow |
| ITEM_CHEST_IRON | Peitoral de ferro | Iron chestplate |
| ITEM_LEGS_IRON | Grevas de ferro | Iron greaves |
| ITEM_BOOTS_IRON | Botas de ferro | Iron boots |
| SADDLE_LEVEL_2 | Sela de couro | Leather saddle |
| SADDLE_LEVEL_3 | Sela reforçada | Reinforced saddle |

## 9. O que é conta e o que só jogando

**Calculado:** rendimento por minuto, lotes da forja, custo de um jogador, resultado 1x1 parado, supremacia do dino sobre a ferramenta.
**Precisa jogar:** se o nível 8 chega cedo ou tarde; se a viagem até a serra cansa ou dá tensão (Anky a 3,0 m/s); se 24 min de forja passiva incomodam; se 12 veios bastam em grupo; se o peso da armadura é sentido; o tamanho real do ciclo de ataque depois da animação.

## 10. Decisões que só o autor toma (com recomendação)

| # | Decisão | Recomendação |
|---|---|---|
| D1 | Onde funde: forja (sua regra) ou um forno antes dela? | **Forja funde, mesa fabrica.** Sem argila, um forno separado só faria carvão: estação a mais sem escolha |
| D2 | Modelo do Anky | **Derivar do Stego no Blender** (`YATORA`); protótipo tingido só para testar regras |
| D3 | Besta e arco composto na bancada de carpinteiro? | **Deixar de fora.** Arma, campo e animação novos para algo que o arco já faz; o combate forte é dos dinos e as armas de fogo vêm no fim |
| D4 | Cobre agora? | **Só ferro.** Dois metais sem uso diferente são a mesma coleta duas vezes |
| D5 | Paredes, porta e teto de pedra neste tier? | **Depois**, junto da etapa B do dano: sem dino ferindo construção, pedra não muda nada |
| D6 | Durabilidade, para o ferro ter ralo? | **Não agora.** Esperar armas rústicas, metal de construção e vapor; rever se os lingotes sobrarem |
| D7 | Trava por nível nas receitas | **Sim** (8, 10, 12, 15, 18). Se o teste mostrar muro, baixar antes de mexer no custo |
| D8 | Anky com 240 de vida (abaixo do Trike), apesar da couraça | **Sim**, respeita sua ordem (Stego, Trike, demais). Se parecer frágil, subir até 260, sem passar o Trike |
