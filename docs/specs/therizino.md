# Therizino: o coletor andarilho

Spec da `SHIRO`, bloco 191, revista no bloco 194 com a resposta do autor (2026-12-24). Espécie nova: *Therizinosaurus*, nome na tela **"Therizino"** em português e inglês (decisão de 2026-12-21). Números **provisórios**: a conta mostra coerência, não diversão.

**Originalidade:** o animal é real (Cretáceo da Mongólia, cerca de 10 m, herbívoro, bípede, pescoço longo, barriga grande e garras de cerca de 50 cm de osso nas mãos). Regras, números, visual, textos e sons são do Dino Vale.

## 1. Regra do autor (transcrita)

"É um herbívoro que compete com o Carnotauro e até com o Rex. Bom em combate, ele também tem um modo coletor, que faz com que colete fibra andando pelo mapa. Cuidado, porque ele pode se meter em brigas e sumir no mapa ao ficar vagando em lugares abertos." E: "Sim, o Therizino coleta hortas também."

**O que sentir:** um gigante que trabalha sozinho e que você nunca deixa solto sem pensar. A decisão é: **cercar** (gastar muro e portão, e ele colhe só o que há dentro) ou **soltar** (colhe o mapa e pode brigar, se perder ou morrer, e morte é permanente).

### 1.1 Função principal única

**Principal: coletor** (fibra dos arbustos, com a fruta que vem junto, e horta). O combate é **atributo**, como a Vida do Stego ou o golpe do Trike: todo dino briga, e o combate dele não produz item nem abre trabalho que só ele faça. Não colhe carcaça como o Carno (sem `gather_rules` de carcaça), não corta madeira, não tira palha, não vigia.

O risco de conflito está na pergunta 2: como montaria de guerra ele passa o Carno.

## 2. Ficha de combatente

| Campo | Therizino | Carno (hoje) | Rex (hoje) |
|---|---|---|---|
| Vida base | **400** | 250 | 500 |
| Vida por nível / por ponto | 0,02 / 0,05 | 0,02 / 0,05 | 0,02 / 0,05 |
| Força / por ponto | **38** / 0,06 | 40 / 0,08 | 40 / 0,08 |
| `strike_power_scale` / golpe nv 1 | 0,85 / **32** | 0,675 / 27 | 1,0 / 40 |
| Ciclo de ataque | **1,1 s** | 0,83 s | 1,3 s |
| Dano por segundo nv 1 | **29** | 33 | 31 |
| Vigor / por ponto | 170 / 0,09 | 200 | 300 |
| Correr / montado | 5,5 / 3,5 m/s | 6,3 / 3,8 | 6,0 / não monta |
| Bote (`attack_lunge`) | **não** | sim | sim |
| `danger` | **4** | 4 | 5 |

Outros campos: `id` `therizinosaurus`, `name_key` `SPECIES_THERIZINOSAURUS`; altura x comprimento 4,0 x 6,0 m, raio 1,0 m (passa no portão médio de 3,6 x 4,2 m); `body_mass` 4000; torpor 150; andar 1,3 m/s; alcance 3,8; `attack_hit_time` 0,4; arco 0,2 (varrida larga); regeneração 0,0012 e pastando 0,006; estrelas Vida 4, Vigor 3, Força 5, Carga 3, Aptidão 4; `structure_tier` 1; corpo com 10 carnes e 6 couros, reposição 1500 s. O ciclo de 1,1 s é o alvo: `attack_speed` e `attack_cooldown` se ajustam à animação.

Posição no `ORDER` do `species_check`: Vida entre Stego (320) e Rex (500); Força entre Trike (25) e Carno (40); Vigor entre Stego e Parasauro; torpor entre Anky e Rex.

### 2.1 Conta das lutas

Script (golpe a golpe, mesmo nível, pontos divididos por igual, sem bônus de vínculo ou casal). Sobra = vida de quem vence.

| Luta | nv 1 | nv 15 | nv 30 |
|---|---|---|---|
| Therizino x Carno | vence, sobra 32% | vence, 29% | vence, 30% |
| Therizino x 2 Carnos | perde | perde | perde |
| Therizino x Rex | **perde**, Rex fica com 29% | perde, 29% | perde, 32% |
| Therizino com sela 1 x Rex | perde, 10% | perde, 17% | perde, 21% |
| Therizino com sela 3 x Rex | **vence, sobra 9%** | vence, 6% | vence, 2% |
| Therizino x 3 Trikes | perde, Trikes com 42% | 40% | 39% |

Leitura: ganha do Carno com folga, chega perto do Rex, e só passa do Rex com a melhor sela e por um fio. Nível pesa: um Therizino 25 sem sela deixa um Rex 30 com 42%.

**Faixas seguras:** Vida de 360 a 420 (abaixo de 330 o Carno empata; acima de 440 vence o Rex só com sela 1); golpe de 29 a 34; ciclo de 1,0 a 1,3 s.

## 3. Selvagem: territorial

- **Não caça.** Tem espaço pessoal de **9 m**: se um jogador a pé ou um carnívoro (menos Comp) entrar, ele ergue o pescoço e brame por **2 s**; quem ficar, apanha; quem sair, é deixado em paz. Ignora herbívoros e quem está montado em herbívoro.
- **Revida sempre** (`flees_when_attacked = false`), sem fugir de ninguém (não tem medo do Rex). Desiste a 20 m (`forget_distance`), `calm_seconds` 8, `wander_radius` 20, `alert_level` 2.
- **Enfrenta o Carno:** sim, dos dois lados. O Carno selvagem já caça herbívoro, e o Therizino ataca o Carno que entra nos 9 m. O Rex também o caça enquanto a Vida dele couber na faixa de presa (70 a 700). O Nychus o evita (Vida acima de 450 é fora da faixa, e é muito maior).
- **O jogador escapa:** sem bote e correndo a 5,5 m/s (jogador 7).
- **Zona:** `z5_floresta` (20 arbustos), 1 a 2 indivíduos **solitários**, níveis 8 a 25, `reserves_ground = false`. O `max_danger` da zona sobe de 3 para **4**. Não vai para a clareira nem para as campinas.

## 4. Doma, sela e carga

- **Doma:** nocaute com flecha de sono (torpor 150, 25 por flecha: 6 flechas no nível 1, 17 no 25) e comida herbívora (lista do Trike), `taming_food` amarela, `taming_food_amount` 12 (o dobro do Carno). Nocautear um bicho desses é a parte cara.
- **Montável**, com sela própria, redução 10/20/30%, 7 kg:

| Nível | Receita | Estação |
|---|---|---|
| 1 | 10 tábuas, 16 fibras, 8 palhas, 6 couros | bancada rústica |
| 2 | sela 1, 4 couros curtidos, 12 fibras, 6 tábuas | bancada de carpinteiro, nível 14 |
| 3 | sela 2, 12 lingotes, 3 couros curtidos | mesa de ferreiro, nível 22 |

- **Bolsa:** 300 kg, +5% por ponto de Carga. `bag_items`: fibra, frutas, laranja, batata, nabo, milho e as sementes.
- **Golpe montado:** `gather_rules` `fiber_bush` e `fruit_bush` (5x, um golpe esvazia o arbusto, até 3 alvos).

## 5. Ordem "Coletar"

Ordem nova na tela do dino, ao lado de Seguir e Ficar, só para quem tem `gathers_plants`. Vale para adulto, domado, acordado, sem cavaleiro e com comida acima de zero. Outra ordem, montar ou nocaute encerram. A ordem é salva e sincronizada; só o host simula, em qualquer distância dos jogadores.

### 5.1 Como anda e escolhe

1. Procura, num raio de **30 m em volta dele mesmo** (não do ponto da ordem), o alvo mais perto: arbusto com fibra ou fruta, ou canteiro **maduro**. Dois coletores nunca escolhem o mesmo.
2. Vai, colhe em **6 s** (Aptidão: -2% por ponto, até -20%) e procura o próximo a partir de onde está.
3. Sem alvo no raio, anda 15 a 25 m numa direção sorteada e procura de novo.
4. **Não há coleira nem volta automática.** Só paredes e portões fechados o seguram. Alvo que ele não alcança em 4 s sem avançar vai para a lista de espera (regra do `Forager`).

### 5.2 O que colhe

| Alvo | Leva | Observação |
|---|---|---|
| Arbusto | 6 fibras e 3 frutas (x2 e x1) | esvazia os dois, senão o arbusto nunca volta |
| Canteiro anual maduro | o produto e as sementes que sobram | replanta se o canteiro estiver com replantio ligado, gastando 1 semente, como o jogador |
| Laranjeira madura | 3 laranjas | a árvore fica |

Não rega, não planta canteiro vazio e **não aduba**: o adubo continua sendo decisão do jogador. O adubado antes rende o que renderia para o jogador.

### 5.3 Para onde vai e quando para

- Tudo vai para a **bolsa** dele. Não volta à base.
- Come da própria bolsa normalmente. A fome anda **em dobro** (40 para 20 min por barra).
- **Para** com **300 fibras** ou bolsa cheia: fica **onde estiver**, na ordem "ficar", e o dono recebe uma linha no registro. Fruta: guarda até 100; o excedente se perde. Canteiro que não cabe fica maduro.
- Com comida zerada não coleta (e perde Vida, regra atual).

### 5.4 Briga e sumiço

- Coletando, vale o território: **ataca** carnívoro selvagem (menos Comp) a até 9 m e **revida** quem o ferir, mesmo no modo passivo (a tela avisa: "Coletando, ele briga com quem chega perto"). Nunca ataca jogador nem herbívoro.
- Persegue até 20 m e **retoma a coleta de onde a luta acabou**. É isso, mais os passos sorteados, que o leva longe.
- O dono recebe **um aviso** por luta quando a Vida dele cai abaixo de 50%. Sem marcador de posição: achar é com os olhos e os ouvidos.
- Morte é permanente; a bolsa segue a regra atual do corpo.

### 5.5 Conta

- Floresta: 20 arbustos em 50 m de raio, vizinho a uns 10 m. Ciclo = 7,7 s andando (1,3 m/s) + 6 s = 13,7 s → **26 fibras por minuto**; 300 fibras em **11 a 12 min**. A floresta inteira repõe 60 por minuto, então dois coletores cabem e três já disputam.
- Montado: 15 fibras por golpe a cada ~4,4 s de viagem = até 200 por minuto. Sozinho rende 8x menos e não domina.
- Passos sorteados de 20 m em terreno sem arbusto: depois de 30 passos (~8 min) o afastamento típico é de 110 m, e as zonas do mapa ficam a essa ordem de distância. Solto em campo aberto, ele **vai** parar em briga de vez em quando.
- Cercado: o rendimento é o dos arbustos e canteiros de dentro (4 arbustos = 12 fibras por minuto). Fundação em cima de arbusto impede que ele volte.
- Comida: coletando fruta, ele se sustenta sozinho. O custo real é a doma, a sela e o risco, não a comida (**precisa jogar**).

**Faixas seguras:** fibra x1 a x3; colheita de 4 a 10 s; raio de busca de 20 a 40 m; parada de 150 a 400 fibras; espaço pessoal de 6 a 12 m.

## 6. Criação e ovo

Casal, gestação e recargas padrão; ovo selvagem pelo sistema de ninho atual. Item `egg_therizinosaurus` "Ovo fértil de Therizino" ("Fertile Therizino egg"), 5,5 kg, cor (0,78; 0,72; 0,56), `egg_guard_radius` 40. Calor **80 a 170** (`calor-do-ovo.md`); se o bloco vier antes do calor somado, 2 a 5 m.

## 7. Vozes

Procedurais em `scripts/dino_voices.gd` (`_therizinosaurus()`), graves e anasaladas:

| Som | Desenho |
|---|---|
| IDLE | 2 ou 3 variações: mugido grave com vibrato lento, 90 a 160 Hz, 0,6 a 1,0 s |
| AGGRO | sopro (ruído alto) seguido de bramido subindo de 130 a 260 Hz; é o aviso dos 2 s |
| HURT | grito curto descendo de 320 a 150 Hz |

Formantes perto de 300 e 900 Hz, `rough_rate` 20, volume das espécies grandes. `hit_sounds.gd`: `[CLAW, LARGE]`. Sem `roar_range`.

## 8. Modelo

Derivado do `velociraptor.fbx` por `tools/dinos/build_therizino.gd` (mesmo caminho do Citipati: bípede, ossos de braço, pescoço, cauda e animações; CC0 já creditado), com o golpe ajustado para uma varrida dos braços. Forma: cabeça pequena com bico, pescoço longo erguido, barriga larga, cauda curta, penas no dorso e nos braços, 3 garras longas e curvas em cada mão. Manter `Idle`, `Walk`, `Run`, `Attack`, `Death`. Registrar em `CREDITS.md`.

## 9. Integração

- `data/especies/therizinosaurus.tres`, `assets/models/dinos/therizino.scn`, `tools/dinos/build_therizino.gd`.
- Itens: ovo e sela (1, 2, 3); receitas; `data/selas/therizinosaurus.tres` e `dorsos/`.
- `scripts/catalog.gd`: itens, receitas e `SPECIES`, **sempre no fim** (a posição viaja pela rede). A ordem "Coletar" entra no fim dos enums.
- `data/mapa/mapa.tres`: `ZoneSpawn` e `max_danger` 4 na `z5_floresta`.
- `Forager`: passa a ter o modo andarilho e o canteiro (`GardenBed`); `gathers_fruit` vira `gathers_plants`, com fatores, raio e tetos exportados. Espaço pessoal em campo exportado (`territorial_range`, 0 nas outras espécies).
- `texts.csv`, `dino_voices.gd`, `hit_sounds.gd`, `build_icons.gd`, `species_check.gd`, `CREDITS.md`, `docs/decisoes.md`.

## 10. Blocos e critérios de aceite

| Bloco | Entrega | Aceite | Depende |
|---|---|---|---|
| T1 | Modelo, ficha selvagem e território | `species_check` e `spawn_check` passam; mundo novo e save antigo ganham 1 a 2 na floresta e nenhum fora; jogador que entra nos 9 m ouve o bramido e, saindo em até 2 s, não é atacado; Comp e herbívoro não disparam; em headless, vence um Carno do mesmo nível com 20 a 40% e perde para um Rex do mesmo nível deixando-o com 20 a 40% (nv 1, 15 e 30) | nada |
| T2 | Doma, selas e ovo | doma com 6 flechas e 12 comidas no nível 1; monta só com sela; golpe montado em arbusto cheio dá 15 fibras e 15 frutas; ovo de casal domado choca na faixa | T1; 191a para a faixa em calor |
| T3 | Ordem "Coletar" nos arbustos | com um arbusto cheio a 10 m, ganha 6 fibras e 3 frutas em até 20 s; segue para o próximo sem voltar ao ponto da ordem; sem arbusto, anda e procura; num cercado fechado não sai em 10 min; para em 300 fibras onde estiver e avisa; fome em dobro; Carno a 8 m é atacado mesmo no modo passivo; um aviso de vida baixa por luta; save e cliente veem ordem, posição e bolsa | T1 |
| T4 | Horta | canteiro maduro no raio vai para a bolsa e replanta como o jogador; laranjeira fica; imaturo e vazio são ignorados; bolsa cheia deixa o canteiro maduro; não aduba | T3 |

`gather_ratio_check` roda em T2 e T3.

## 11. Só jogando

- O bramido de 2 s é aviso suficiente para quem só passava?
- Soltar o coletor é uma aposta divertida ou uma perda que faz largar o jogo?
- Achar um Therizino parado longe é aventura ou chatice?
- A floresta, cheia de Comps, deixa o nocaute divertido ou caótico?
- Alguém ainda usa o Carno para brigar?

## 12. Perguntas ao autor

1. **Carga cheia:** fica onde estiver (recomendado: é o "sumir" que você descreveu) ou volta ao ponto da ordem?
2. **Carno:** o Therizino é melhor de briga que o Carno e, com sela 3, vence um Rex por pouco. O Carno continua sendo o de carcaça, mais rápido, com bote e mais barato. Fica assim (recomendado) ou o Therizino deve perder força montado, para a briga não virar a segunda função dele?
