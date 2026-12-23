# Dodô: a galinha do jogo

Spec da `SHIRO`, bloco 160. Pedido do autor (2026-12-23): ave pacífica, fonte inicial de carne e couro, que trabalha no galinheiro e bota ovos úteis na doma de carnívoros como o Nychus. Números são propostas: a conta mostra coerência, não diversão. Tudo que está marcado com (S) foi decidido pela `SHIRO`; o autor pode rever.

**Originalidade:** o dodô (*Raphus cucullatus*) é um animal real e livre. Outros jogos também o usam, mas aqui não se copia nada deles: nomes, números, visual, textos, sons ou mecânicas próprias (rações por tamanho de ovo, por exemplo). A ração continua sendo a do Dino Vale (ovo + carne ou erva + fibra).

## 1. O que sentir

É o primeiro bicho do jogo: fácil de pegar, fácil de domar, útil para sempre. A escolha com custo é **abater (carne e couro agora) ou domar (ovos depois)**.

**Função principal única: poedeira.** Põe ovos de comida no galinheiro. Não choca (Citipati), não coleta, não luta, não carrega, não é montaria.

## 2. Ficha

| Campo | Valor |
|---|---|
| `id` / nome | `dodo` / "Dodô" ("Dodo") |
| Comportamento | passivo, nunca ataca nem caça; foge quando apanha (`flees_when_attacked`) (S) |
| Andar / correr | 0,8 / 3,5 m/s: o jogador andando (4) alcança por pouco (S) |
| Altura x comprimento / raio | 1,0 x 1,0 m / 0,3 m |
| Massa | 15 kg |
| Vida / Força / Vigor / torpor | 25 / 1 / 60 / 15 |
| Vida por nível / por ponto | 0,015 / 0,04 |
| Bolsa / montaria | nenhuma (`bag_capacity` 0) / não |
| Dieta | herbívora: frutas, legumes, assados (lista do Citipati, sem cozido) (S) |
| Corpo | **3 carnes, 2 couros**; reposição em 300 s |
| Bando | 3 a 4 |
| Casal | regras padrão (acasala 10 s, gestação 120 s, fêmea 1200 s); ovo no calor de 0 a 3 m |
| Alerta | 0 |
| Estrelas (bloco 157) | Vida 1, Vigor 1, Força 1, Carga 1, Aptidão 4 |

**Corpo, comparado (à mão):**

| Espécie | Carne | Couro | Reposição | Risco |
|---|---|---|---|---|
| Comp | 2 | 1 | 300 s | ataca em grupo |
| **Dodô** | **3** | **2** | 300 s | nenhum |
| Citipati | 3 | 2 | 900 s | nenhum, corre 8 m/s |

Um bando médio (3,5) rende cerca de 10 carnes e 7 couros. A carne estraga em 12 min, então não acumula.

## 3. Onde vive

| Zona | Bandos | Níveis |
|---|---|---|
| `z0_clareira` (início) | 2 | 1 a 10 |
| `z1_campina` | 1 a 2 | 1 a 10 |

(S) O começo fica na clareira, porque é a fonte inicial. `reserves_ground = false`, para não mudar pedregulhos de save antigo. Os Nychus da clareira podem caçar dodôs (regra atual, sem exceção): é motivo para cercar o galinheiro.

## 4. Doma e criação

- **Doma sem nocaute** (S): [E] com fruta vermelha num dodô selvagem acordado. 3 frutas (nível 1, +3,5% por nível), uma a cada 10 s. Flecha de sono também vale. Se apanhar, foge, e cada golpe tira eficiência como na doma atual. Campo novo `passive_taming`, só o dodô liga.
- **Criação:** casal domado, como os outros. O ovo fértil é outro item, `egg_dodo_fertile` ("Ovo fértil de dodô"), e usa `EggRules`, fogueira, Citipati e chocadeira sem código novo.
- **Sem ninho fértil selvagem** (S): campo `wild_nest = false`. No chão selvagem só há ovo de comida, para não confundir os dois.
- **Ovo de comida (`egg_dodo`) nunca choca.** A população cresce só pelo casal, limitado pela recarga de 1200 s.

## 5. O ovo (`egg_dodo`)

Item "Ovo de dodô" ("Dodo egg"), 0,3 kg (S), **não estraga** (como o ovo de Comp que ele substitui), jogador não come cru. Ovo assado para o jogador fica para depois (S).

### 5.1 De onde vem

| Fonte | Regra |
|---|---|
| Galinheiro | 1 ovo a cada 30 s por dodô domado adulto em "trabalhar"; guarda 30. Aptidão: +2% de ritmo por ponto, teto +20% (S) |
| Chão (selvagem) | cada fêmea adulta bota 1 a cada 600 s, com jogador a até 60 m; no máximo 3 no chão por zona; some em 900 s; pega com [E] (S) |

Um dodô domado = 120 ovos/h; o selvagem, no máximo 6/h por fêmea. Domar rende 20x mais.

### 5.2 Comida preferida de Nychus e Comp

Campo novo na espécie: `favorite_food` = `egg_dodo`. Cada ovo vale **2 comidas** e perde **1,5%** de eficiência (carne: 3%). Mastigação normal (5 s), sem vínculo. Ordem usada ao alimentar: ração, ovo, comida comum. O Carnotauro não aceita (S): o ovo é para carnívoro pequeno.

Comidas necessárias no Nychus, eficiência e nível final (sem golpes):

| Nível | Carne | Ovo de dodô | Ração carnívora |
|---|---|---|---|
| 1 | 4 (88%) | 2 (97%) | 2 (100%) |
| 10 | 5 (85%) → 14 | 3 (96%) → 15 | 3 (100%) → 15 |
| 20 | 7 (79%) → 28 | 4 (94%) → 29 | 4 (100%) → 30 |
| 30 | 8 (76%) → 41 | 4 (94%) → 44 | 4 (100%) → 45 |

Comp (2 carnes no nível 1) vira 1 ovo. A ração continua melhor (100%, vínculo 50, mastiga na metade do tempo); o ovo fica no meio e custa menos (a ração gasta 1 ovo + 1 carne + 1 fibra por 2 comidas).

Faixas seguras: comidas por ovo 1,5 a 2 (acima de 2 a ração perde o sentido); perda 0,01 a 0,02; ritmo do galinheiro 30 a 60 s.

### 5.3 Rações

As receitas de ração trocam `compy_egg` por `egg_dodo`, nas mesmas quantidades. A conta da economia não muda (mesmo ritmo de 30 s).

## 6. Galinheiro e o Compsognathus

- O posto volta a se chamar **Galinheiro** (en: Coop) (S), id interno `henhouse`, mesma receita, mesmo anel e capacidade 30. Produto: `egg_dodo`. `work_kind = &"henhouse"` sai do Comp e entra no dodô.
- **Comp deixa de trabalhar no galinheiro.** Sem bloco novo, ele continua curioso, ataca em grupo, segue, defende e tira um pouco de carne e couro de carcaça (função secundária).
- **Nova função principal do Comp: achar mel** (colmeias silvestres; o jogador colhe com fumaça), já anotada em `docs/recursos.md` (S). Precisa de spec própria (mel ainda não existe). Até lá o Comp fica sem função principal: é uma pendência conhecida.

### 6.1 Saves antigos

| O que o save tem | Vira |
|---|---|
| Comp em "trabalhar" | passa a "seguir" (o carregamento já faz isso para espécie sem `work_kind`); o dono recebe `LOG_COMP_FREED`: "Comp liberado do galinheiro: agora quem põe ovos é o dodô". O aviso atual é fixo no Trike e precisa variar por espécie |
| Ovos guardados no galinheiro | ficam: o save guarda só a quantidade, que passa a ser de `egg_dodo` |
| `compy_egg` em mochila, barra, baú, sacola, chão | `Catalog.LEGACY_ITEM_IDS[&"compy_egg"] = &"egg_dodo"`, 1 para 1; quantidades somam |
| Ovo fértil `egg_compsognathus` | não muda |
| Mundo sem dodô | os bandos novos nascem nas zonas pelo `WildPopulation` |

## 7. Modelo

Precisa de modelo low-poly naturalista de dodô (ou ave terrestre parecida), CC0 ou CC BY, com bico curvo e asas pequenas, cerca de 1 m. Animações: **Idle, Walk, Run, Death**; Eat se houver. Ataque não é preciso. Registrar em `CREDITS.md`. Sem modelo, o bloco 160a pode usar um provisório.

## 8. Blocos

Cada um com teste headless; estado só muda no host.

| Bloco | Entrega | Testes esperados |
|---|---|---|
| **160a** | Espécie, item `egg_dodo_fertile`, `wild_nest`, spawn, abate, estrelas | 2 bandos na clareira em mundo novo e em save antigo; golpe faz o bando fugir sem revidar; corpo dá 3 carnes e 2 couros; volta em 300 s; sem sela nem bolsa; nunca há ninho fértil selvagem; casal domado bota ovo que choca; `species_check` passa |
| **160b** | `egg_dodo`, galinheiro, rações, migração | dodô adulto em "trabalhar" põe 1 ovo em 30 s (25 s com Aptidão 10) e para em 30; Comp não aceita o posto; save com Comp trabalhando carrega seguindo, com aviso ao dono; ovos guardados e `compy_egg` viram `egg_dodo` sem perder quantidade; as 3 receitas pedem `egg_dodo` |
| **160c** | `passive_taming` e `favorite_food` | dodô acordado doma com 3 frutas; outra espécie acordada recusa; Nychus nível 20 doma com 4 ovos e acorda nível 29; ordem ração, ovo, carne; Carnotauro recusa ovo; funciona com cliente |
| **160d** | Ovo selvagem no chão | só fêmea adulta, só com jogador a até 60 m; teto de 3 por zona; some em 900 s; pickup vai pela rede e pelo save |

## 9. O que só jogando responde

- 3,5 m/s é fuga engraçada ou só chata?
- Os Nychus limpam a clareira de dodôs antes de o jogador domar um?
- 2 couros por dodô barateiam demais a roupa e o couro curtido do começo?
- 30 s por ovo com vários dodôs torna o limite de 30 irrelevante?
- Domar sem nocaute deixa o primeiro dino fácil demais?
