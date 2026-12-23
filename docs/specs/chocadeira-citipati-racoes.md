# Chocadeira, Citipati e rações (Fase 3)

Spec da `SHIRO`, bloco 121. Cobre "Rações e panela" e "Criação: ficou para depois" de `docs/regras-para-depois.md`. Números são propostas: a conta mostra que são coerentes, não que são divertidos.

## 1. O que sentir

Criar é cuidar. A escolha do jogador é **onde pôr o ovo**:

| | Fogueira (existe) | Citipati | Chocadeira |
|---|---|---|---|
| Tempo de choco | 300 s | 300 s (250 s com Aptidão máxima) | 150 s |
| Combustível | lenha/palha | comida do Citipati (2x a fome) | lenha/carvão |
| Ajustar distância | sim, por espécie | não | não |
| Ovos | os que couberem no anel | 3 por Citipati | 3 por chocadeira |
| Vínculo do filhote | 25 (Leal) | **50 (Companheiro)** | 25 (Leal) |
| Custo de entrada | 3 itens baratos | domar | ferro, nível 18 |

A máquina ganha em **velocidade**; o animal ganha em **vínculo** e não gasta combustível. Nenhum dos dois substitui o outro, e a chocadeira não faz nada que dê vínculo.

## 2. Chocadeira

Caldeira pequena de ferro e pedra com berço de tábua: steampunk leve, fixa, sem sistema de energia. Queima combustível como a fogueira.

**Receita** (mesa de ferreiro, nível 18; kit instalado sobre qualquer fundação, quebra com ela):

| Ingrediente | Qtd | Custo de origem |
|---|---|---|
| Lingote de ferro | 8 | 16 minérios + 8 carvões (320 golpes de picareta; 224 com a reforçada) |
| Tábua | 8 | 16 madeiras |
| Pedra | 10 | coleta |
| Couro curtido | 2 | 4 couros + 2 carvões |

Peso do kit: 8x1,2 + 8x0,6 + 10x1,0 + 2x0,7 = **25,8 kg**. Referência: geladeira usa 6 lingotes no nível 15.

**Regras**

1. [E] abre painel: até **3 ovos**, um campo de combustível e o progresso de cada ovo.
2. Ovo dentro, com fogo: temperatura sempre ideal da espécie; incubação a **2x**.
3. Combustível: palha 20 s, madeira 60 s, carvão vegetal 180 s; teto 600 s. **Só queima se houver ovo dentro.** Não gera carvão.
4. Sem combustível: não choca e perde integridade como ovo guardado (100 em 20 min), não como ovo no frio.
5. A idade continua andando (900 s até estragar).
6. Ao chocar, o filhote nasce ao lado. Quebrou ou desmontou: os ovos caem no chão como `FertileEgg`, com o mesmo estado.
7. Não entra no grupo `heat_source` (não aquece ovo no chão).
8. Sem limite de chocadeiras por base.

**Conta do combustível**

| Caso | Tempo | Madeira | Madeira por ovo |
|---|---|---|---|
| Fogueira, 1 ovo | 300 s | 5 | 5 |
| Chocadeira, 1 ovo | 150 s | 2,5 | 2,5 |
| Chocadeira, 3 ovos | 150 s | 2,5 | 0,83 |
| Chocadeira, 3 ovos, carvão | 150 s | 1 carvão (sobram 30 s) | 0,33 |

O carvão rende 180 s contra 120 s das 2 madeiras que o fazem na forja (+50%). Carvão não vira madeira, então não há laço.

**Ganho real (calculado):** acasalar 10 + gestação 120 + choco + crescer 1800 s dá 2230 s com fogueira e 2080 s com chocadeira: só **7% a menos**. A recarga da fêmea (1200 s) continua mandando na produção, então a chocadeira não infla a população. O valor dela é conforto: não ajustar distância, 3 ovos juntos e menos ovo perdido.

## 3. Citipati (*Citipati osmolskae*)

Oviraptorossauro com penas do Cretáceo da Mongólia, achado em posição de choco sobre o ninho. **Função única: chocar ovos.**

| Atributo | Citipati | Comp | Nychus | Parasauro |
|---|---|---|---|---|
| Vida | 70 | 30 | 80 | 110 |
| Vigor | 130 | 80 | 120 | 180 |
| Força | 7 | 3 | 12 | 10 (padrão) |
| Carga (bolsa) | 8 | 3 | 10 | 20 |
| Aptidão | pontos (ver 3.1) | | | |
| Andar / correr (m/s) | 1,6 / 8,0 | 1,2 / 7,0 | 1,8 / 7,5 | 1,6 / 8,5 |
| Altura x comprimento (m) | 1,7 x 2,6 | 0,5 x 0,6 | 1,6 x 2,0 | 3,7 x 4,7 |
| Massa (kg) | 80 | 3 | 75 | 3000 |
| Torpor máximo | 45 | 20 | 50 | 70 |
| Comida para domar | 4 frutas amarelas ou 2 rações | 2 | 4 | 4 |

- **Dieta:** herbívora (frutas, legumes, assados, cozido). O jogo ainda não tem onívoro.
- **Barriga:** 100, dura 40 min (padrão).
- **Bando:** 1 a 2. **Comportamento:** pacífico, foge quando atacado, não caça (`flees_when_attacked`).
- **Regeneração:** 0,001/s, mais 0,006/s pastando (como o Parasauro).
- **Montaria:** não. Tem a massa do Nychus e o porte de um humano. A regra é "grande o bastante é montável".
- **Corpo:** 3 carnes, 2 couros. **Volta:** 900 s.
- **Ovo:** `egg_citipati`, 3 kg, na fogueira de 1,5 a 3,5 m.
- **Spawn:** zona `z1_campina`, 1 a 2 bandos, nível 1 a 15.
- **Modelo:** provisório com `velociraptor.fbx`, tingido, com crista.

### 3.1 Choco

1. Domado, adulto, acordado, vivo, com comida > 0 e na ordem **ficar**.
2. Cuida de até **3 ovos** no chão a até **2,5 m** (os mais próximos).
3. Ovo chocado por ele: temperatura sempre ideal (vale mesmo com fogo quente demais perto).
4. Velocidade 1,0x, +2% por ponto de Aptidão, teto +20% (mesma regra da coleta).
5. Recupera integridade: +100 em 600 s.
6. Enquanto há ovo sob cuidado, a fome anda a 2x. Por choco de 300 s: 25 pontos (cerca de 3 frutas).
7. Um ovo usa só **uma** fonte, a mais rápida. Dois Citipatis ou Citipati mais fogo não somam.
8. O vínculo 50 vale se o Citipati fez **mais da metade** da incubação.

## 4. Vínculo, rações e estrago

### 4.1 Vínculo mínimo

Feito no bloco 123 (`Taming.bond`; antes não existia vínculo no jogo). Os bônus já estão em `niveis-unicos.md` (seção 8). Aqui entram o valor (0 a 100, no save) e a origem. Como sobe com convivência fica para outra spec.

| Faixa | Nível | Causar/coletar | Receber |
|---|---|---|---|
| 0 a 24 | Arisco | 0% | x1,00 |
| 25 a 49 | Leal | +3% | x0,98 |
| 50 a 74 | Companheiro | +6% | x0,96 |
| 75 a 100 | Inseparável (sem fonte ainda) | +10% | x0,94 |

Dino já salvo carrega com 0: nada muda nele.

### 4.2 Ração melhora o vínculo

`ItemData.ration_bond = 50` nas duas rações.

`vínculo = 50 x fração do progresso feita com ração x eficiência`

| Doma | Fração | Eficiência | Vínculo |
|---|---|---|---|
| Só ração, sem golpes | 1,0 | 1,00 | 50 (Companheiro) |
| Metade ração, metade comida | 0,5 | 0,94 | 23 (Arisco) |
| Só ração, apanhando | 1,0 | 0,60 | 30 (Leal) |
| Só comida comum | 0 | qualquer | 0 |

Custo, sem mudança: 1 ração = 1 ovo de Comp + 1 carne ou erva + 1 fibra, e vale 2 comidas. O gargalo é o ovo: 1 a cada 30 s por Comp no ninhal. Um Trike pede 3 rações (90 s de um Comp).

### 4.3 Estrago

| Comida | Máximo na mochila | Bolsa ou cocho (2x) | Geladeira (5x) |
|---|---|---|---|
| Carne crua (existe) | 12 min | 24 min | 60 min |
| Frutas (existe) | 20 min | 40 min | 100 min |
| Legumes, assados, cozido (existe) | 40 min | 80 min | 200 min |
| **Rações (novo)** | **80 min** (época 2400 s) | 160 min | 400 min |

Ração herbívora vira comida estragada; carnívora vira carne estragada. A bolsa dos dinos não leva ração (só a carga que a espécie coleta): vale o cocho (2x) e a geladeira (5x). Dura o dobro do assado porque é a comida de expedição de doma. O ovo de Comp (ingrediente) continua sem estragar.

### 4.4 Ovo fértil: não muda

A integridade e a idade já bastam: fora do calor perde 100 em 300 s no chão e em 20 min guardado; aos 900 s de idade estraga de qualquer jeito. Sem terceira regra.

## 5. Blocos de implementação

Cada bloco com teste headless e sem limite novo de jogadores, dinos ou construções. Estado só muda no host.

| Bloco | Entrega | Critérios de aceite |
|---|---|---|
| **122** | Ração estraga (só dados e teste) | Ração some em 40 a 80 min na mochila; herbívora vira comida estragada, carnívora vira carne estragada; no cocho 2x, geladeira 5x; save antigo carrega ração fresca |
| **123** | Vínculo mínimo e `ration_bond` | Os 4 casos da tabela 4.2 dão 50, 23, 30 e 0; nascido tem 25; bônus entra em `get_cause_bonuses()` e na defesa; casal + vínculo respeita teto 1,30 e piso 0,55; tela do dino mostra o nível; vínculo vai no save e na rede |
| **124** | Espécie Citipati, item de ovo, spawn | Aparece em `z1_campina`, foge ao apanhar, doma com fruta ou ração herbívora, não aceita sela; acasala e bota ovo; entra no mundo de teste; save e load ok |
| **125** | Choco do Citipati | Critérios 1 a 8 de 3.1: ovo a 2 m choca em 300 s sem fogo; a 3 m não; 4º ovo fica de fora; 2 Citipatis não aceleram; Aptidão 10 choca em 250 s; fome 2x só com ovo; filhote nasce com 50 |
| **126** | Chocadeira: regra, combustível e save | 1 ovo em 150 s com 3 madeiras (sobram 30 s); sem ovo não queima; sem combustível perde 100 em 20 min; 4º ovo recusado; save e load mantêm ovos e fogo |
| **127** | Chocadeira: kit, receita, painel e rede | Receita só na mesa de ferreiro no nível 18; só sobre fundação; cliente põe e tira ovo e combustível; desmontar solta os ovos; potencial não vai pela rede; ícone do kit |

## 6. O que só jogando responde

- 150 s contra 300 s se sente, já que o ciclo todo cai só 7%?
- 2,5 m de raio e 3 ovos bastam para quem cria vários casais?
- O vínculo +6% muda alguma decisão, ou só o número na tela?
- 80 min de ração atrapalham uma expedição de doma longa?
- A campina aguenta Citipati junto do Parasauro sem ficar lotada?

## Perguntas para o autor

1. **Vínculo mínimo agora** (bloco 123)? Sem ele a ração e o Citipati não têm o que melhorar. *Recomendo: sim, só o valor inicial; convivência depois.*
2. **Chocadeira antes da era do vapor**, com caldeira própria a lenha ou carvão? `recursos.md` a coloca na era 5, com vapor. *Recomendo: agora, na mesa de ferreiro, sem sistema de energia.*
3. **Citipati herbívoro**, mesmo sendo provável onívoro na vida real? *Recomendo: sim; revisar quando houver dieta onívora.*
4. **Citipati antes da chocadeira** (ordem dos blocos acima)? A chocadeira custa muito e encurta só 7% do ciclo. *Recomendo: sim, e decidir se o bloco 126 vale depois de jogar o 125.*
