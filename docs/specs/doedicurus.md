# Doedicurus: o coletor de pedra

Spec da `SHIRO`, bloco 212 (2026-12-24). Pedido do autor: incluir o *Doedicurus*. A função já estava registrada (`decisoes.md`, 2026-12-21: "Doedicurus = pedra"). Números **provisórios**: a conta mostra coerência, não diversão. **Nada implementado.**

**Atenção (2026-12-24, bloco 215):** o autor mudou parte desta spec (nasce de ovo, coleta sozinho, 16 pedras por rocha, apelido "Doedi", pedra com 50% do peso na carga). Vale o que está em `docs/decisoes.md`.

**Originalidade:** o animal é real (gliptodonte da América do Sul, Pleistoceno, parente dos tatus: cerca de 1,5 m de altura, 4 m de comprimento com a cauda, 1,5 t, carapaça fixa de placas ósseas, cauda com clava na ponta, pastador). Regras, números, visual, textos e sons são do Dino Vale.

## 1. Função principal única: coletor de pedra

**Só no golpe**, montado ou não (regra do autor: nenhum dino sai para coletar sozinho, só os especiais; o único hoje é o Therizino). Sem ordem "Coletar". O combate é atributo, não função. Como os outros coletores grandes, o golpe também esvazia arbusto de fruta (decisão de 2026-12-21). Não tira sílex nem minério (Anky), madeira (Stego) nem palha (Trike).

**O que sentir:** peso. Poucas pancadas de clava, a rocha estoura, a carga enche de pedra. A decisão é onde levar: a serra tem as rochas, mas o Anky tira sílex **das mesmas rochas**.

Jogador a pé continua igual: picareta na rocha = pedra, machado = sílex.

### 1.1 Regra de coleta (dado novo `data/coleta/stone_rock.tres`)

`source = ROCK`, `item = stone`, `per_strength = 0.15`; mais `fruit_bush` na lista da espécie.

1. Golpe de Doedicurus domado vivo em rocha rende `poder x 0,15 x (1 + Aptidão)` pedras; com poder 18 são 2,7, ou seja, **3 golpes esvaziam a rocha** (8 pontos = 8 pedras).
2. `strikes_behind = true`: a cauda acerta atrás e dos lados, como no Stego. Até 3 alvos, potência dividida.
3. Carga cheia: a rocha não gasta reserva. Selvagem, filhote e nocauteado não coletam.
4. A reserva é uma só: pedra tirada pelo Doedicurus é sílex que o Anky não tira até a rocha voltar (480 s).

### 1.2 Conta (montado, golpe a cada 2,0 s, 4 s até a rocha seguinte)

| Coletor | Recurso | Por golpe | Por minuto | kg por minuto |
|---|---|---|---|---|
| Jogador (picareta) | pedra | 0,1 | 4,5 | 4,5 |
| **Doedicurus** | pedra | 2,7 (8 em 3 golpes) | **cerca de 44** (9x a mão) | 44 |
| Anky | sílex, mesma rocha | 2,1 | cerca de 34 | 14 |
| Stego (tabela do bloco 70) | madeira | 2,0 | 45,5 | 23 |

- Ciclo por rocha: 3 x 2,0 s + 4 s = 10 a 11 s, com 8 pedras.
- **Suprimento:** as zonas do mapa têm 80 rochas, 40 delas na serra. A serra repõe 40 x 8 / 8 min = **40 pedras por minuto**: sustenta um Doedicurus, sem folga. Dois, ou um mais um Anky no sílex, precisam rodar outras zonas.
- **Reserva de ajuste, se as rochas acabarem jogando:** `yield_mult = 2` (16 pedras por rocha, cerca de 80 por minuto). Hoje o `_gather_node` ignora `yield_mult`, então exige código. Não recomendo começar assim.
- Arco da cauda, 3 alvos: rochas juntas não aumentam o total por golpe, só poupam a mira.

**Faixas seguras:** `per_strength` 0,12 a 0,2 (abaixo, 4 ou 5 golpes e rende menos que o Stego; acima de 0,22, a rocha some em 2 golpes e o minuto é quase só caminhada).

### 1.3 Ralo da pedra: o ponto fraco

Hoje a pedra vai em pouca coisa: fundação de pedra (6), forja (30), poço (8), bancadas e ferramentas (poucas unidades). Um piso de pedra 4 x 4 pede 96, cerca de **2 min** de Doedicurus. Depois disso ele fica sem trabalho. Não mexo em receitas neste bloco; a saída natural é a construção de pedra (parede, portão, coluna), que merece um bloco próprio (pergunta 7). Sem ela, a espécie custa mais do que entrega.

## 2. Ficha

| Campo | Doedicurus | Anky | Stego | Trike |
|---|---|---|---|---|
| Vida base | **250** | 240 | 320 | 260 |
| Vida por nível / por ponto | 0,022 / 0,058 | 0,025 / 0,06 | 0,0225 / 0,055 | 0,025 / 0,06 |
| Força / por nível / por ponto | **30** / 0,009 / 0,055 | 22 / 0,01 / 0,05 | 20 / padrão / 0,06 | 25 |
| `strike_power_scale` / golpe nv 1 | 0,6 / **18** | 0,6 / 13 | 0,44 / 9 | 0,6 / 15 |
| Ciclo de ataque alvo | **2,0 s** | o da animação | o da animação | o da animação |
| Vigor / por ponto | 150 / 0,085 | 180 | 160 | 200 |
| Andar / correr / montado (m/s) | 1,0 / **3,8** / 2,8 | 1,1 / 4,0 / 3,0 | 1,3 / 5,0 / 3,5 | |
| `danger` | **2** | 3 | 2 | 2 |
| Torpor máximo | **120** | 130 | 80 | |

Outros campos: `id` `doedicurus`, `name_key` `SPECIES_DOEDICURUS`; `body_height` 1,8 (1,5 m de carapaça mais o relevo, para a montaria), `body_length` 4,0, `body_radius` 1,0, `body_mass` 1800; `strength_per_point` e os demais ritmos próprios, sem padrão; `strikes_behind` sim, `attack_lunge` não, `breaks_stone` **não**, alcance 3,0, arco padrão; regeneração 0,001 e pastando 0,006; estrelas Vida 4, Vigor 2, Força 3, Carga 4, Aptidão 3; carne 8, couro 5, reposição 1200 s.

Conta das lutas (nível 1, golpe a golpe): o Doedicurus causa 9 por segundo; um Carno (33 por segundo) o derruba em cerca de 8 s e fica com uns 70% de Vida, coerente com "Carno é o maior dano". O Nychus evita presa tão pesada (massa 24x a dele). O Rex o caça (Vida dentro de 70 a 700). A carapaça **não** vira atributo novo de armadura: a defesa extra vem da sela. **Faixas seguras:** Vida de 230 a 260 (acima passa o Trike e contraria a ordem do autor, Stego > Trike); golpe de 15 a 22.

### 2.1 Selvagem

- **Pacífico.** Não caça, não tem território, ignora jogador e outros dinos.
- **Revida com a cauda** se ferido (`flees_when_attacked = false`): a clava acerta atrás e dos lados, e o ponto fraco é a frente (cone de 45°). Lento: o jogador (7 m/s) escapa. `forget_distance` 18, `calm_seconds` 8, `wander_radius` 12, `alert_level` 1.
- **Solitário** (`herd_size` 1 a 1).
- **Zona:** `z6_serra` (pedregosa, 40 rochas, `max_danger` 3), **2 indivíduos**, níveis 5 a 20, `reserves_ground = false` para não mudar a posição das fontes do save. Não vai para a clareira. O animal real era de planície aberta; a serra é escolha de jogo (pedra perto do coletor de pedra).

### 2.2 Golpe de cauda quebra estrutura de pedra?

**Recomendo não** (`breaks_stone = false`). No código, domado nunca fere construção, então a marca só valeria para o selvagem, que é pacífico: o efeito seria quase só punir quem caça perto da base. E manter pedra frágil só a Rex e Therizino (e mamute) preserva o valor da fundação de pedra. Quebrar **rocha** é coleta, outra regra.

## 3. Criação: mamífero não bota ovo

O sistema atual termina a gestação em ovo (`Breeding._lay_egg`), e o ovo choca em 300 s com calor.

**Recomendo nascimento vivo:**

- Acasalamento igual ao de hoje (mesmo dono, adultos, comida >= 50%, até 12 m).
- Gestação de **420 s** (os 120 s atuais mais os 300 s de chocar), com a mãe podendo andar, seguir e ser montada. Se morrer grávida, perde o filhote.
- Ao fim, o filhote aparece ao lado da mãe, domado, do mesmo dono, com os genes do casal. Estágios de filhote, jovem e adulto como hoje. Se o mundo não puder receber o nascimento naquele passo (mãe nocauteada), espera.
- Sem item de ovo, ninho selvagem, calor nem chocadeira. Recargas de casal padrão (fêmea 1200 s, macho 300 s).

O custo é que se perde o cuidado com o ovo; o risco passa para a mãe. Em código: um campo `live_birth` na espécie e um `_give_birth` no `Breeding`, que o mamute e os outros mamíferos reaproveitam. Alternativa mais barata: **sem criação por enquanto** (`breeds = false`, a criar) até haver um segundo mamífero.

## 4. Doma, montaria e selas

- **Doma:** nocaute com flecha de sono (torpor 120, 25 por flecha: 5 no nível 1, cerca de 15 no 30) e comida herbívora (lista do Trike), `taming_food` fruta vermelha, `taming_food_amount` **8**. A flecha vale em qualquer lado; a cauda só protege atrás e dos lados.
- **Montável:** sim. A regra é "todo dino grande o bastante" e 1,5 m x 4 m sobra. O cavaleiro senta no alto da carapaça, numa sela plana.

### 4.1 Selas (regra nova do autor)

| Situação | Slots | Capacidade (base) | Armadura |
|---|---|---|---|
| Sem sela | **4** | 550 kg | 0 |
| Sela normal (níveis 1, 2, 3) | **8** | 550 kg | 10 / 20 / 30% |
| Sela de carga | **48** | **632 kg (+15%)** | 0 (recomendação do bloco 210) |

`bag_capacity` 550, `bag_per_point` 0,056, `bag_items`: pedra e as quatro frutas. Montar só com sela.

Com pedra (1 kg, pilha de 100):

| Situação | Pedras que cabem | Enche em (44 por minuto) | Limite |
|---|---|---|---|
| Sem sela | 400 | 9 min | slots |
| Sela normal | 550 | 12,5 min | peso |
| Sela de carga | 632 | 14 min | peso |

Para pedra pura, a sela de carga rende só +15%: a escolha continua sendo quase sempre a normal (armadura), o que é aceitável. Ela ganha quando há frutas ocupando slots.

`selas-combate-e-carga.md` (bloco 210) ainda diz 4 slots na de combate, peso x1,25 e slots por espécie. **Aqui vale a regra nova (4 / 8 / 48, +15%)**; aquela spec precisa ser atualizada.

| Sela | Receita | Estação, nível | Peso do item |
|---|---|---|---|
| Normal 1 | 10 tábuas, 14 fibras, 8 palhas, 5 couros | bancada de carpinteiro, 10 | 7 kg |
| Normal 2 | sela 1, 4 couros curtidos, 12 fibras, 6 tábuas | bancada de carpinteiro, 14 | 7 kg |
| Normal 3 | sela 2, 12 lingotes, 3 couros curtidos | mesa de ferreiro, 22 | 7 kg |
| De carga | 10 tábuas, 14 fibras, 8 palhas, 6 couros | bancada de carpinteiro, 10 | 8 kg |

Nenhuma sela pede pedra, para não exigir o que o próprio dino coleta.

## 5. Modelo e vozes

**Modelo por primitivas** em `tools/dinos/build_doedicurus.gd`, como o dodô. Não há gliptodonte nos pacotes CC0 já creditados; se o `YATORA` achar um CC0 com animações, pode trocar.

Forma: domo alto e largo (meia esfera achatada, cerca de 2,4 x 1,8 m) com placas poligonais em relevo; borda da carapaça baixa, quase cobrindo as coxas; cabeça pequena e baixa, focinho curto e largo, escudo ósseo no alto; quatro pernas curtas e grossas; cauda de anéis ósseos; ponta grossa e achatada com 6 a 8 cravos. Tons de marrom e areia, placas um pouco mais claras; pelos ralos sugeridos pela cor, sem penas. A silhueta tem de se distinguir do Anky a 30 m: domo alto e liso contra corpo baixo com espinhos laterais. Animações `Idle`, `Walk`, `Run`, `Attack` (quadris giram e a cauda varre), `Death`.

**Vozes** procedurais em `scripts/dino_voices.gd` (`_doedicurus()`):

| Som | Desenho |
|---|---|
| IDLE | 3 variações: bufar pelo nariz (ruído alto, 0,3 s) e grunhidos curtos em par, 80 a 130 Hz |
| AGGRO | dois bufos fortes e um grunhido subindo de 90 a 170 Hz |
| HURT | guincho grave descendo de 260 a 120 Hz |

Formantes perto de 220 e 700 Hz, pouco vibrato. `hit_sounds.gd`: `[TAIL, LARGE]`.

## 6. Integração

`data/especies/doedicurus.tres`, `data/coleta/stone_rock.tres`, `data/selas/doedicurus.tres` e `dorsos/`, itens e receitas de sela, `assets/models/dinos/doedicurus.scn`, `scripts/catalog.gd` (**sempre no fim**: a posição viaja pela rede), `data/mapa/mapa.tres`, `texts.csv` (mensagem de filhote nascido), `dino_voices.gd`, `hit_sounds.gd`, `build_icons.gd`, `species_check.gd`, `gather_ratio_check`, `CREDITS.md`, `decisoes.md`.

## 7. Perguntas ao autor

1. **Criação:** nascimento vivo com gestação de 7 min (recomendado) ou sem criação por enquanto?
2. **Coleta só no golpe**, sem andar sozinho? Recomendo sim.
3. **Golpe de cauda quebra construção de pedra** (só o selvagem poderia)? Recomendo não.
4. **Zona:** 2 solitários na serra, junto dos Ankys? Recomendo sim.
5. **Nome na tela:** "Doedicurus" (recomendado, é o que você usou nas notas) ou um apelido curto como "Doedi"?
6. **8 pedras por rocha** (recomendado, sem código novo) ou 16?
7. **Mais uso para a pedra** (parede, portão e coluna de pedra) num bloco próprio? Recomendo sim, logo depois.

## 8. Blocos de implementação (`SORA`) e critérios de aceite

| Bloco | Entrega | Aceite | Depende |
|---|---|---|---|
| D1 | Modelo, vozes, ficha selvagem e mapa | `species_check` e `spawn_check` passam; mundo novo e save antigo ganham 2 na serra e nenhum fora; jogador ao lado não é atacado; ferido, revida só atrás e dos lados; não fere fundação de pedra; save antigo mantém rochas e árvores no lugar | nada |
| D2 | Doma e coleta de pedra | 5 flechas e 8 comidas no nível 1; rocha cheia com 3 golpes dá 8 pedras na carga; arbusto dá fruta; rocha não dá sílex; carga cheia não gasta a rocha; selvagem não coleta; cliente vê a carga; `gather_ratio_check` passa com 40 a 50 pedras por minuto | D1 |
| D3 | Selas | monta só com sela; 4, 8 e 48 slots; capacidade 550, 550 e 632 kg; 100 de dano vira 90, 80 e 70 com a normal e 100 com a de carga; troca pela tela do dino; save preserva a carga | D2 e o bloco das selas de carga |
| D4 | Nascimento vivo | casal domado gera filhote em 420 s, sem ovo; genes, dono e estágios como no ovo; gestação salva e sincronizada; mãe morta grávida não deixa filhote; espécies de ovo não mudam | D1; pergunta 1 |

## 9. Calculado e a validar jogando

**Calculado:** pedras por golpe e por minuto, reposição das rochas, capacidade por sela, lutas no nível 1. O tempo entre rochas (4 s) e o ciclo de 2,0 s são estimativas: o `gather_ratio_check` confere.

**Só jogando:** se a clava lenta é gostosa ou arrastada; se as rochas da serra acabam; se ele é escolhido depois de a base ter o piso de pedra; se mirar a cauda montado irrita; se o nascimento sem ovo parece sem graça; se o domo se distingue do Anky.
