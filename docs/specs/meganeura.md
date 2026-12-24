# Meganeura: o enxame da carniça

Spec da `SHIRO`, bloco 197 (2026-12-24). Só documentação. Números **provisórios**: a conta mostra coerência, não diversão.

**Pedido do autor:** "Quero criar meganeuras, são mosquitos grandes que servem como fontes de quitina, são predominantes em pântanos e cavernas. Ao ver carcaça elas avançam, atacar uma atrai outras nas proximidades, mas são frágeis e dão pouco dano."

**Biologia (registro):** a *Meganeura* real não era mosquito. Era um inseto parecido com uma libélula gigante (grupo Meganisoptera), do fim do Carbonífero, há cerca de 300 milhões de anos, achado na França, com cerca de 70 cm de envergadura, predador, com exoesqueleto de quitina. O jogo usa o **visual de libélula** e mantém o **comportamento pedido**. Comer carniça é liberdade do jogo. Vale a regra dos animais que existiram: nada de ferrão ou probóscide inventados. Nome na tela: "Meganeura" em português e inglês.

**Originalidade:** o animal é real; regras, números, modelo, sons e textos são do Dino Vale.

## 1. O que sentir

A caçada não acaba quando o bicho cai: o zumbido chega e disputa a carne. Uma é nada; o enxame incomoda e cobra uma decisão (espantar, matar pela quitina, recolher correndo ou acender fogo).

**Função principal única: fonte de quitina.** Não é montaria, não carrega, não trabalha. **Não domável** (recomendado): domada, exigiria uma segunda função e encheria a base de corpos voadores.

## 2. Ficha (`data/especies/meganeura.tres`)

| Campo | Valor |
|---|---|
| `id` / `name_key` | `meganeura` / `SPECIES_MEGANEURA` |
| Envergadura / altura do voo | 0,9 m (um pouco maior que a real, para ler na tela) / 1,3 m |
| Vida: base / por nível / por ponto | 8 / 0,01 / 0,02 |
| Força / `strike_power_scale` | 2 / 0,5 (1 de dano por golpe) |
| Golpe | `attack_range` 0,9; `attack_hit_time` 0,3; `attack_cooldown` 1,4; com o clipe de ataque, ciclo de cerca de 1,8 s |
| Andar / correr | 2,5 / 5,0 m/s (jogador: 4 andando, 7 correndo) |
| Dieta / perigo / massa | `carnivore` / 2 / 1 kg |
| Bando | 3 a 5 |
| `tameable` / `max_torpor` | falso / 10 (uma flecha de sono derruba) |
| `sight_range` / `calm_seconds` / `forget_distance` / `wander_radius` | 0 / 8 / 20 / 10 |
| Corpo | **0 carne, 0 couro, 2 quitina**; `respawn_seconds` 420 |
| Regeneração / carga / sela | nenhuma |

Deinonychus, Carnotauro e Rex recebem `meganeura` em `never_hunts`: sem isso, um caçador pode correr atrás de inseto.

## 3. Quitina

### 3.1 Como se consegue

1. Matar. O corpo cai no chão e fica como qualquer carcaça (600 s).
2. **[E] com o machado na mão:** leva as 2 quitinas na hora. Sem machado, o aviso diz que precisa dele. Não há esfolar por golpes (o `ToolYield` de carcaça continua só com couro).
3. **Carnívoro domado** (Comp, Nychus, Carno, Rex) que golpeia o corpo também coleta, pela regra atual. Nenhum dino novo é preciso agora; o coletor em escala continua sendo o Baryonyx futuro (`docs/recursos.md`, linha `shell`).

Item novo `shell`, "Quitina" ("Chitin"), 0,2 kg, não estraga. Entra em `chitin_item` e no `bag_items` dos carnívoros com carga.

### 3.2 Ralo

Hoje a quitina **não tem uso**: a pasta de cimento está desligada (`enabled = false`) e também não tem uso. Recurso sem ralo não entra. Recomendo a **armadura de quitina**, na bancada rústica:

| Peça | Receita | Redução | Peso |
|---|---|---|---|
| Camisa | 12 quitina, 6 fibra, 2 couro | 11% | 1,5 kg |
| Calça | 9 quitina, 4 fibra, 1 couro | 8% | 1,2 kg |
| Botas | 6 quitina, 2 fibra, 1 couro | 5% | 0,8 kg |
| **Total** | 27 quitina, 12 fibra, 4 couro | **24%** | 3,5 kg |

Fica entre a fibra (18%) e o ferro (teto de 40%). A cota de 27 quitinas pede 14 Meganeuras, cerca de 3 a 4 enxames.

### 3.3 Conta da fonte

- Floresta com 2 enxames de 4 = 8 corpos = **16 quitinas por visita**.
- Matar um enxame: 4 golpes (um golpe acerta um só) = 2 s de mãos ou 3,2 s de machado, mais a perseguição; recolher 4 corpos, cerca de 10 s. A floresta fica a cerca de 184 m do início (46 s andando).
- Reposição de 420 s depois que o corpo some: teto teórico de cerca de 135 quitinas por hora para quem acampa. A armadura completa sai em 2 visitas, cerca de 10 a 12 min.
- Faixas seguras: quitina por corpo 1 a 3 (com 1, a armadura vira 30 min de espera; com 4, uma visita entrega tudo); reposição 300 a 900 s.

## 4. Onde vive

**Pântano e caverna não existem no mapa** (o pântano é o item 23 de `docs/recursos.md`, com o Baryonyx). Também não há água.

| Opção | Prós | Contras |
|---|---|---|
| **A. Entrar já, provisoriamente na `z5_floresta`** (recomendado) | 70 árvores, a zona mais fechada e sombreada; aceita perigo 2; mudar depois é só dado | não é pântano; divide a zona com o Therizino |
| B. Entrar já na `z4_mata_carnotauro` | muita carcaça por perto | material de começo atrás do Carnotauro |
| C. Esperar pântano e caverna | habitat certo | adia o bicho e a quitina sem prazo |

**Proposta (A):** um `ZoneSpawn` na `z5_floresta`, 2 enxames, níveis 1 a 10, `reserves_ground = false` (save antigo também ganha). Quando houver pântano e caverna, os enxames se mudam para lá e a floresta fica com 0 ou 1.

## 5. Comportamento

### 5.1 Parada

Voa devagar num raio de 10 m. **Não caça nem ataca quem só passa.**

### 5.2 Carcaça

- Percebe carcaça **com carne** a até **18 m** (selvagem ou domada, nunca de Meganeura) e voa até ela. Todo o enxame vai.
- Pousada em volta, cada uma tira **1 carne a cada 60 s**. Enxame de 4 = 4 carnes por minuto. Nunca tira couro, quitina, sela ou carga, e não muda o relógio de apodrecer.
- **Defende a comida:** jogador ou dino de outra espécie a até **3 m** da carcaça ocupada vira alvo.
- Sem carne, ou corpo sumido, volta ao ponto de origem.

A isca é permitida: deixar carne para juntar o enxame e colher quitina é uma troca.

### 5.3 Atacar uma chama as outras

Golpear uma faz o **enxame inteiro** revidar, e também toda Meganeura selvagem a até **12 m** da atingida (mesmo de outro enxame). A chamada não se repete sozinha: só um novo golpe chama de novo. Desistem após 8 s sem apanhar ou a 20 m.

### 5.4 Frágil e fraca

- **Vida 8:** um golpe de qualquer coisa mata (mãos 10, picareta 12, machado 14, flecha 18). No nível 10, a Vida é cerca de 9.
- **Dano:** 1 a cada 1,8 s = 0,56 por segundo cada.

| Quem ataca (jogador nível 1, 100 de Vida, sem reagir) | Dano por segundo | Tempo até a morte |
|---|---|---|
| 2 Comps (referência) | 3,2 | ~31 s |
| 4 Meganeuras | 2,2 | ~45 s |
| 8 Meganeuras (dois enxames juntos) | 4,4 | ~23 s |

Reagindo com machado contra 4 (cerca de 6 s, média de 2,5 vivas), o jogador leva perto de **8 de dano**. É o "pouco dano" pedido; o custo real é a carne perdida.

### 5.5 Fuga

- A **última** viva de um enxame foge (5 m/s; correndo, o jogador a 7 m/s alcança).
- Fora isso, só foge do fogo.

### 5.6 Fogo

- **Fogueira acesa: raio de 5 m** em que Meganeura não entra. Carcaça dentro dele não atrai, e a que está ali perde o enxame.
- Golpeada de dentro do círculo, foge em vez de revidar. Isso permite flechar sem risco, mas o risco já é pequeno e a fogueira gasta lenha.
- **Tocha** (ainda não existe; spec da temperatura, bloco 194): quando entrar, raio de 3 m com a mesma regra.

## 6. Voo (a primeira criatura voadora)

**Mínimo viável: o corpo anda no chão, o desenho voa.**

- O nó usa o movimento atual no plano do chão. O modelo fica a 1,3 m, com balanço de 0,15 m. Sem navegação aérea, pouso complexo ou altitude variável. Ao morrer, o clipe `Death` derruba o modelo até o chão.
- Consequência aceita: **cerca, parede e pedregulho barram** a Meganeura como barram um Comp. "Passar por cima" fica para quando houver voador grande.
- **Colisão:** cápsula em pé, raio 0,3, do chão até 1,65 m, pelo campo novo `hover_height` na ficha. **Não** reaproveitar `footprint_radius`, que liga o comportamento de gigante.
- **Golpe do jogador:** a esfera do golpe fica a 1,0 m de altura com raio 0,8 (cobre 0,2 a 1,8 m), então o voo a 1,3 m é alcançado sem código novo.
- **Flecha:** acerta a mesma cápsula. A faixa vazia abaixo do inseto também conta como acerto: tolerância aceita.
- **Golpe dela:** `STRIKE_HEIGHT` (2 m) já compara as origens no chão.
- **Pular não escapa:** `_is_jumped_over` (bloco 192) deve devolver falso quando `hover_height > 0`. Ela voa na altura do peito.
- **Empurrão:** `is_pushable()` verdadeiro, para o enxame não prender o jogador.

**Desempenho:** o mundo nasce com no máximo 10. Sem esqueleto: corpo em 1 malha e 2 pares de asas animados por `AnimationPlayer`, sem sombra nas asas. O `DinoLod` já reduz a IA além de 80 m. A busca por carcaça roda por enxame, a cada 1 s, não por inseto a cada quadro. Teste de carga: **40 Meganeuras** à vista, medindo o tempo de quadro antes e depois (meta: menos de 3 ms a mais no PC do autor).

## 7. Sons, modelo e textos

**Vozes** (`scripts/dino_voices.gd`, `_meganeura()`), procedurais:

| Som | Desenho |
|---|---|
| IDLE | zumbido seco de asas, 90 a 120 Hz, tremor rápido (`rough_rate` 35), 0,5 a 0,8 s, volume baixo, a cada 4 a 8 s |
| AGGRO | o mesmo zumbido subindo de 120 a 220 Hz, 0,4 s, mais alto |
| HURT | estalo curto de 900 a 400 Hz, 0,1 s |
| DEATH | zumbido caindo de 120 a 50 Hz, 0,5 s |

`hit_sounds.gd`: mordida pequena. O `DinoVoicePool` toca no máximo 8 vozes: conferir se o enxame não cala os dinos.

**Modelo** (recomendado: primitivas geradas por `tools/dinos/build_meganeura.gd`, sem asset de terceiros): abdômen longo e segmentado, tórax, cabeça com dois olhos grandes, **quatro asas longas** translúcidas, seis patas curtas. Cores naturais (verde-oliva e marrom). Clipes `Idle`, `Walk`, `Run`, `Attack`, `Death`. Alternativa: modelo CC0, registrado em `CREDITS.md`.

**Textos** (`data/traducoes/texts.csv`):

| Chave | pt | en |
|---|---|---|
| `SPECIES_MEGANEURA` | Meganeura | Meganeura |
| `ITEM_SHELL` | Quitina | Chitin |
| `ITEM_SHIRT_CHITIN` | Camisa de quitina | Chitin shirt |
| `ITEM_PANTS_CHITIN` | Calça de quitina | Chitin pants |
| `ITEM_BOOTS_CHITIN` | Botas de quitina | Chitin boots |
| `NOTICE_CHITIN_NEEDS_AXE` | Precisa de um machado para tirar a quitina | You need an axe to take the chitin |

## 8. Perguntas ao autor

1. **Habitat:** entrar já na floresta, provisoriamente, ou esperar pântano e caverna? Recomendo **entrar já** (opção A).
2. **Domável?** Recomendo **não**.
3. **Uso da quitina:** armadura de quitina (24%) já neste pacote? Recomendo **sim**; sem uso, o item é peso morto.
4. **Carcaça:** elas devem **comer** a carne (1 por minuto cada) e defender o corpo? Recomendo **sim**: é o que cria a decisão.
5. **Fogueira:** espanta num raio de 5 m? Recomendo **sim**.
6. **Visual:** libélula gigante (biologia real), mesmo o pedido dizendo "mosquito"? Recomendo **sim**.

## 9. Blocos de implementação

Os números dos blocos ficam para a fila. Estado só muda no host; cada bloco com teste headless.

| Bloco | Entrega | Critérios de aceite |
|---|---|---|
| **a. Inseto que voa** | ficha, modelo, `hover_height`, vozes, spawn, chamado, fuga, `never_hunts` | 2 enxames de 3 a 5 na floresta, em mundo novo e save antigo, nenhum fora; não ataca quem passa; um golpe de mãos mata; golpear uma traz o enxame e as selvagens a 12 m, não as de 13 m; flecha acerta; pular não evita o golpe; jogador atravessa o enxame; a última foge; não doma; `species_check` e `spawn_check` passam; cliente vê voo, ataque e queda |
| **b. Quitina** | item `shell`, [E] com machado, coleta por carnívoro, 3 peças e receitas, textos, ícones | corpo dá 2 quitinas com machado e nada sem ele, com aviso; Nychus domado coleta no golpe; corpo vazio some; reabre 420 s depois; armadura soma 24% e respeita o teto de 40%; save e rede preservam itens e corpos |
| **c. Carniça e fogo** | atração, consumo, defesa, raio da fogueira | carcaça com carne a 17 m atrai, a 19 m não; 4 insetos tiram 4 carnes em 60 s; couro, sela e carga intactos; chegar a 3 m provoca; sem carne, voltam; fogueira acesa a 5 m impede a atração e faz fugir quem apanha; apagada, não; teste de 40 insetos registrado |

Cada bloco: atualizar `docs/decisoes.md` (e `docs/recursos.md` no **b**). Novos itens, receitas e espécie entram **no fim** das listas do `scripts/catalog.gd` (a posição viaja pela rede). O bloco **a** sozinho não entrega quitina: publicar **a** e **b** juntos.

## 10. Só jogando

- O inseto a 1,3 m é fácil de mirar em terceira pessoa, ou o golpe parece errar?
- O enxame na carcaça é tensão ou só chatice na terceira caçada?
- 1 carne por minuto por inseto se percebe? (faixa 30 a 120 s)
- O Comp curioso, o Therizino e as Meganeuras juntos deixam a floresta confusa demais?
- A armadura de 24% vale a ida até lá?
- O zumbido repetido cansa?
