# Decisões pendentes (2026-12-24)

Propostas da `SHIRO`. Nada foi implementado. "Calculado" vem dos dados do projeto; "só jogando" precisa de teste real.

| Decisão | Recomendação | Custo |
|---|---|---|
| 1. Carnotauro perto do início | Rugido de ronda (`roar_range` 80 m) e coleira de caça (`leash_radius` 55 m) | pequeno |
| 2. Fome, sede e comida de dino | Dois passos novos: comer uma vermelhona (2º) e instalar o comedouro (depois do dodô) | médio |
| 3. Bandos de Comp | Cercar o jogador, com no máximo 3 mordendo ao mesmo tempo | médio |
| 4a. Chocadeira (blocos 126/127) | Adiar até jogar bastante o choco do Citipati; se fizer, seguir a spec | nada agora (médio a grande depois) |
| 4b. Jogador danifica estruturas | Manter como está: jogador não fere peça | nenhum |

---

## 1. Carnotauro perto do início

### O problema medido

No playtest, um Carno matou o novato duas vezes a ~130 m da base, perto do vulcão.

Início do jogador: `SpawnPoint` em (0, 4). Vulcão em (-140, -125), com o pé a ~98 m do início.

| Zona | Perigo máx. | Centro | Raio | Centro até o início | Borda de nascimento mais perto |
|---|---|---|---|---|---|
| z4 Mata do Carnotauro | 4 | (-20, -150) | 45 | 155 m | ~111 m |
| z3 Vale dos Predadores (Rex, Nychus) | 5 | (125, -125) | 65 | 180 m | ~117 m |

- A distância mínima de nascimento de carnívoro (`PREDATOR_START_CLEARANCE`, 50 m) não interfere: a mata começa a mais de 100 m. Os 130 m da morte caem dentro dela, encostada no vulcão.
- O Carno da zona tem nível 8 a 25, 1 a 4 bandos de 1, **sem coleira** (`leash_radius` 0). Passeia 30 m (`wander_radius`), vê a 22 m, corre a 6,3 m/s.
- Mordida (estimativa): ~32 no nível 8 e ~43 no 25, a cada 0,83 s. Um jogador com 100 de Vida morre em 3 a 4 mordidas, em menos de 3 s.

Fuga simulada (jogador com 100 de Vigor, corrida 7 m/s, gasto 15/s):

| Carno começa a | Parado | Andando (4 m/s) | Correndo na hora |
|---|---|---|---|
| 22 m | pega em 3,0 s | pega em 8,2 s | 11 a 19 m de folga entre 12 e 20 s: ele desiste |
| 16 m | 2,0 s | 5,6 s | 5 a 13 m: no limite |
| 10 m | 1,1 s | 3,0 s | pega em 16 s se o interesse durar |

O Carno perde o interesse em 12 a 20 s se não morder (e se não houver outra presa à vista). Ou seja: **dá para fugir, mas só para quem percebe cedo**. O problema é de aviso. Ele já ruge ao partir para o ataque, mas aí a corrida já começou.

### Opções

**A. Avisar antes: `roar_range = 80` no Carno.** Dado que já existe (o Rex usa 120): o passeio passa a soltar o rugido, ouvido até 80 m, a cada 20 a 45 s.
- Prós: uma linha; o jogador aprende o território antes de ver o bicho; não mexe no combate.
- Contras: não ajuda quem joga sem som; 1 a 4 Carnos rugindo pode cansar.

**B. Limitar a caça: `leash_radius = 55` no Carno.** Também já existe (o Rex usa 65). Ele não persegue além de 55 m do centro da zona (a não ser com o alvo a menos de 10 m). Na direção do início, o perigo acaba a ~100 m.
- Prós: cria uma fronteira que se aprende; protege bases montadas mais perto. A defesa do ninho (90 m) ignora a coleira e continua igual.
- Contras: quem tem arco pode atirar de fora e o Carno não vem (abuso possível). Faixa segura: 50 a 70 m. Abaixo de 45 ele mal sai da própria zona; acima de 90 não muda nada.

**C. Afastar a zona.** O mapa tem 400 m e a zona cabe no máximo ~15 m mais ao sul (centro em y = -165, ~170 m do início).
- Prós: só dado.
- Contras: ganho pequeno, mexe em árvores e pedras da zona, não resolve a falta de aviso.

**D. Deixar como está.** Prós: tensão real, coerente com o perigo 4. Contras: duas mortes seguidas de um novato, sem entender o motivo, costumam encerrar a sessão.

### Recomendação

**A + B.** Se depois disso ainda houver morte injusta, baixar o nível da z4 de 8-25 para 5-18 (mordida ~30 a ~38).

Só jogando: se o rugido a 80 m é ouvido e reconhecido, e se 55 m de coleira não torna o Carno bobo.

---

## 2. Primeiro passo de fome, sede e comida de dino

### O problema medido

Os 9 passos não falam de comer, beber nem alimentar o dino.

| Necessidade | Começa em | Aviso (25) | Zera | Depois |
|---|---|---|---|---|
| Sede do jogador | 80 | ~22 min | ~32 min | -0,15 Vida/s |
| Fome do jogador | 80 | ~33 min | ~48 min | -0,1 Vida/s |
| Dodô recém-domado | 50% | | 20 min (2400 s no total) | -1% da Vida/min: morre ~100 min depois |

- A vermelhona dá 8 de fome e 8 de sede ao jogador, e sai do mesmo arbusto da fibra do passo 1.
- Dino adulto **não come da mão** (só filhote). Come do comedouro ou da própria bolsa, e o dodô não tem bolsa. Quem não sabe do comedouro perde o primeiro dino.
- Poço (12 madeira, 8 pedra, 4 fibra, bancada) e cantil (2 couro, 4 fibra) já existem, mas nada aponta para eles.

### Opções

| Opção | Passos novos | Total de XP | Prós | Contras |
|---|---|---|---|---|
| **A** (recomendada) | `eat` e `feeder` | 220 | Cobre o que mata; só 2 linhas a mais | O poço fica sem passo |
| **B** | `eat`, `feeder` e `well` | 240 | Ensina a água de verdade | Mais um passo com 12 madeiras antes da doma; alonga o começo |
| **C** | Nenhum; dica só quando a necessidade chega a 25 | 180 | Aparece na hora certa | Não ensina o comedouro; é outro sistema de dica |

Textos (20 XP cada, como os outros):

| Passo | Onde entra | Condição | pt_BR | Contador |
|---|---|---|---|---|
| `eat` | depois de `pickaxe` | comeu qualquer alimento | Coma uma vermelhona ({bolsa}): mata um pouco a fome e a sede. | vermelhona 1 |
| `feeder` | depois de `tame_dodo` | instalou um comedouro | Instale um comedouro com frutas: seu dino come dali ({e}). | madeira 8, fibra 4, palha 6 |
| `well` (só na B) | depois de `bed` | instalou o poço | Instale um poço rústico para matar a sede. | madeira 12, pedra 8, fibra 4 |

No começo o jogador já está com 80 e só é recusado a partir de 95, então o passo `eat` funciona na hora. Um comedouro cheio de frutas a 1 m do dodô basta: o contador não precisa conferir se há comida dentro.

### Custo e cuidados

`feeder` usa a condição `builds`, que já existe. `eat` precisa de uma condição nova (avisar o `FirstSteps` quando o host aceitar o uso de um alimento). Somam-se textos, pt e en, e testes. Em save antigo, os ids novos aparecem como pendentes: decidir se a migração os marca para quem já passou deles (recomendo marcar, sem XP).

Só jogando: se 11 passos ainda parecem leves.

---

## 3. Bandos de Comp

### O problema medido

Regra do autor: em 2 ou mais atacam; fracos, dano mínimo, mas podem matar um jogador fraco.

Comp: mordida de 1,2 no nível 1, a cada 0,78 s (**1,54 de dano por segundo**). Só 2 alcançam o jogador ao mesmo tempo, porque os de trás ficam bloqueados pelos corpos da frente. O bando tem 3 a 4.

| Comps mordendo | DPS | Tempo para matar 100 de Vida, parado | Com 40 de Vida |
|---|---|---|---|
| 2 (hoje, com qualquer bando) | 3,1 | ~32 s (medido: ~31 s) | ~13 s |
| 3 | 4,6 | ~22 s | ~9 s |
| 4 | 6,2 | ~16 s | ~6,5 s |

O jogador corre a 7 m/s e o Comp a 5,5: sempre dá para fugir. E Comp atacado foge junto com o bando: um golpe de volta espalha todos. A ameaça é só para quem está distraído, ferido ou ignorando.

### Opções

**A. Manter.** Prós: zero trabalho. Contras: bando de 4 igual a bando de 2; o número não significa nada.

**B. Cercar, até 3 mordendo.** Cada Comp do bando mira um ponto diferente em volta do jogador (360° dividido pelo número de atacantes, anel de ~0,8 m). O quarto ronda e entra quando um sai.
- Prós: 3 é mais forte que 2 (22 s contra 32 s); visual de matilha; 22 s ainda é muito tempo para reagir.
- Contras: mexe na movimentação da perseguição e precisa conferir rede e obstáculos (parede, pedra).

**C. Cercar todos, com flanco.** Os 4 mordem e quem está nas costas (fora dos 90° da frente) causa +50%.
- Prós: recompensa virar de costas para a parede. Com 4, um na frente e três fora do cone: até ~13 s.
- Contras: regra invisível numa mordida de 1,2; números maiores que o "mínimo" pedido; mais código e testes.

### Recomendação

**B**, com o teto em campo `@export` da espécie (`pack_max_attackers = 3`; faixa 2 a 4). Com 2 volta a ser hoje; com 4, um jogador a 40 de Vida morre em ~6,5 s, quase sem chance de reagir.

Só jogando: se o cerco é lido como cerco e se 22 s dá medo ou só irrita.

---

## 4. Itens antigos ainda abertos

### 4a. Chocadeira (blocos 126 e 127)

Situação: o choco do Citipati (bloco 125) está pronto; a chocadeira ficou para "decidir depois de jogar o 125". Spec em `docs/specs/chocadeira-citipati-racoes.md`, seção 2.

| | Fogueira | Citipati | Chocadeira (spec) |
|---|---|---|---|
| Choco | 300 s | 300 s (250 s com Aptidão 10) | 150 s |
| Ovos | os que couberem | 3 | 3 |
| Vínculo ao nascer | 25 | 50 | sem bônus |
| Custo | 5 madeiras por ovo | comida em dobro | 8 lingotes, 8 tábuas, 10 pedras, 2 couros curtidos (nível 18); 2,5 madeiras por choco |

Calculado na spec: o ciclo completo cai de 2230 s para 2080 s, só 7% (a recarga da fêmea e o crescimento mandam).

- **A. Fazer como na spec.** Prós: conforto (sem ajustar distância, 3 ovos juntos); está no tema steampunk. Contras: 2 blocos com painel, save e rede por 7%.
- **B. Adiar** (recomendada). Prós: o Citipati já resolve; decide com dado de jogo. Contras: o ferro tem um uso a menos no fim da progressão.
- **C. Cortar.** Prós: menos manutenção; dino continua sendo o único jeito avançado. Contras: a chocadeira está no tema do jogo e nas regras de ovos do autor, então pede mudança no GDD.

Pergunta para o autor: depois de criar alguns filhotes, faltou lugar ou paciência para chocar? Se sim, fazer a A.

### 4b. Jogador danificar estruturas

Situação: "Flecha e ferramenta em construção: jogador não fere peça" (`docs/regras-para-depois.md`, bloco 109). Só dino selvagem fere.

Fato relevante: hoje **qualquer jogador já desmonta qualquer peça** (não há dono) e recebe o kit de volta se ela estiver inteira.

- **A. Manter** (recomendada). Prós: co-op sem estrago por acidente; flecha que erra o alvo não quebra a casa; custo zero. Contras: não dá para quebrar peça com golpe.
- **B. Jogador fere peça, desligado por padrão** (opção do servidor). Prós: serve a servidor com disputa. Contras: PvP está fora do MVP; sem dono de peça e sem proteção de base, vira vandalismo; exige balancear ferramenta contra material. Custo médio.
- **C. Só o dono fere as próprias peças.** Prós: demolição rápida. Contras: o desmonte já faz isso e devolve material; exige criar dono. Custo médio para quase nada.

Se o incômodo for alguém desmontar a base dos outros, a decisão a tomar é outra: dono de peça e permissão de desmontar.

---

## Como as contas foram feitas

- Distâncias: `data/mundo` não existe; zonas em `data/mapa/mapa.tres`, vulcão em `scripts/map_relief.gd`, início em `scenes/mundo/test_world.tscn`.
- Fuga: simulação em passo de 0,01 s com Vigor (gasto 15/s, volta 20/s após 1 s, religa em 25), sem relevo, árvores, carga nem investida do Carno. O relevo e a carga acima de 80% (sem correr) pioram a fuga.
- Mordida do Carno nos níveis 8 e 25: estimativa com os pontos sorteados distribuídos por igual.
- Comp: dano e ciclo de `docs/decisoes.md` e `data/especies/compsognathus.tres`; o "só 2 alcançam" veio do playtest.
