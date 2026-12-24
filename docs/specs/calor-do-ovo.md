# Calor do ovo: calor somado e barrinhas

Spec da `SHIRO`, bloco 191. Pedido do autor (2026-12-24): barrinhas no lugar das porcentagens, indicação de perto ou longe da temperatura ideal, temperatura como faixa, dodô com faixa larga, Rex com faixa estreita e que pede muito fogo, e fogo demais também impede. Todos os números são **provisórios**: a conta mostra coerência, não diversão.

## 1. O que sentir

Montar o "ninho quente" é a decisão: quantas fogueiras, a que distância, e quanta madeira gastar. Ovo pequeno perdoa; ovo de Rex pede preparo e vigia.

## 2. Modelo de calor

- Cada fonte **acesa** dá calor conforme a distância `d` (m, 3D, da origem da fonte à do ovo): `calor = I x limitar((R - d) / (R - 1), 0, 1)`. Valor cheio até 1 m, cai em linha reta até zero em `R`.
- O calor do ovo é o **ambiente do lugar** mais a **soma** de todas as fontes. Parede e andar não bloqueiam as fontes (como hoje).
- Frio: `calor < mín`. Ideal: `mín <= calor <= máx` (qualquer ponto choca na mesma velocidade). Quente: `calor > máx`.
- Fora da faixa, no chão: integridade cai 100 em 300 s, frio ou quente, perto ou longe (como hoje).
- Choco (300 s), idade máxima (900 s) e perda guardado (100 em 1200 s) não mudam.

### 2.0 Ambiente e abrigo (resposta do autor, 2026-12-24)

Neve, montanha, vulcão, lava e noite esfriam ou esquentam os ovos, com a mesma função e os mesmos valores do jogador (`temperatura-do-jogador.md`, 3.1 a 3.3): `calor = ambiente_abrigado + fontes`. Roupa e comida não valem para ovo.

- Clareira de dia é 0: a tabela 2.2 não muda.
- **Montanha:** no pico mais alto (-120) o dodô pede 150 de fogo (duas fogueiras a até 2,5 m); o Stego, três; o Rex, três a até 1,2 m.
- **Vulcão:** sem fogo nenhum, o dodô choca entre 50 e 122 m do centro e o Rex entre 38 e 63 m (sem contar a altitude). É um ninho natural, pago com a viagem, os predadores e o calor no jogador. Não domina: a madeira de um ninho comum custa pouco (5 a 15). Medir jogando.
- **Noite (-40):** a menor faixa (a do Rex, 60) é maior que a queda, então sempre há um ninho que serve de dia e de noite (calor das fontes entre `mín + 40` e `máx`; Rex: 210 a 230, três fogueiras a 2,5 m). Regra para os dados: `máx - mín >= 60`.
- **Abrigo:** recomendo que valha para o ovo igual ao jogador (pergunta 4). No pico, uma casa de metal leva -120 a -70; nunca zera.

### 2.1 Fontes

| Fonte | `I` | `R` | Quando conta | Entra |
|---|---|---|---|---|
| Fogueira | 100 | 7 m | com combustível | bloco 1 |
| Forja | 120 | 8 m | só trabalhando | depois, se o autor quiser |
| Panela | 60 | 5 m | só cozinhando | depois, se o autor quiser |
| Lampião | 40 | 4 m | aceso | não existe ainda; serve de ajuste fino |

Hoje só a fogueira está no grupo `heat_source`. `I` e `R` são campos exportados da fonte.

Uma fogueira: 1 m = 100; 2,5 m = 75; 4 m = 50; 5,5 m = 25; 7 m = 0.

### 2.2 Faixa por espécie (unidades de calor)

| Espécie | mín | máx | largura | 1 fogueira (m) | 2 fogueiras, mesma distância (m) | 3 fogueiras (m) |
|---|---|---|---|---|---|---|
| Dodô | 30 | 200 | 170 | até 5,2 | até 6,1 | 3,0 a 6,4 |
| Comp | 40 | 180 | 140 | até 4,6 | 1,6 a 5,8 | 3,4 a 6,2 |
| Citipati | 50 | 170 | 120 | até 4,0 | 1,9 a 5,5 | 3,6 a 6,0 |
| Nychus | 60 | 160 | 100 | até 3,4 | 2,2 a 5,2 | 3,8 a 5,8 |
| Parasauro | 60 | 160 | 100 | até 3,4 | 2,2 a 5,2 | 3,8 a 5,8 |
| Stego | 80 | 170 | 90 | até 2,2 | 1,9 a 4,6 | 3,6 a 5,4 |
| Trike | 80 | 170 | 90 | até 2,2 | 1,9 a 4,6 | 3,6 a 5,4 |
| Therizino | 80 | 170 | 90 | até 2,2 | 1,9 a 4,6 | 3,6 a 5,4 |
| Anky | 80 | 160 | 80 | até 2,2 | 2,2 a 4,6 | 3,8 a 5,4 |
| Carno | 90 | 170 | 80 | até 1,6 | 1,9 a 4,3 | 3,6 a 5,2 |
| Bronto | 130 | 200 | 70 | **não dá** | até 3,1 | 3,0 a 4,4 |
| Rex | 170 | 230 | 60 | **não dá** | até 1,9 | 2,4 a 3,6 |

Distâncias calculadas em script (passo de 1 cm, a partir de 0,7 m, o mais perto que o ovo encosta na fogueira).

**Custo:** choco de 300 s com madeira (60 s) = 5 madeiras por fogueira acesa. Dodô: 5. Rex ou Bronto: 10 a 15. Uma fogueira aquece quantos ovos couberem, então o custo por ovo cai chocando em lote (já é assim hoje).

**Faixas seguras:** `máx - mín` de 50 a 180 (abaixo de 50 a posição vira tentativa e erro). `mín` do Rex de 110 a 190 (abaixo de 110 quase basta uma fogueira; acima de 190 exige três). `R` da fogueira de 6 a 9 m.

## 3. Citipati no modelo

Hoje ele força a temperatura ideal, ignorando qualquer fogo. Proposta: ele é um **termostato com limite**. Para o ovo sob cuidado:

`calor_final = calor + limitar(meio_da_faixa - calor, -120, +120)`

- Do Dodô ao Carno (`mín <= 120`), o Citipati sozinho, sem fogo, continua chocando: o comportamento de hoje se mantém.
- Bronto pede Citipati + 10 de calor (uma fogueira a até 6,4 m). Rex pede Citipati + 50 (uma fogueira a até 4 m).
- Perto de fogo demais ele resfria até 120; acima disso o ovo esquenta.
- Ritmo (1 + Aptidão), recuperação de integridade, `brooded` e vínculo 50 valem **só com o calor final na faixa**. Fora dela o ovo perde integridade como qualquer outro.
- Raio de 2,5 m, 3 ovos, fome em dobro e escolha entre dois Citipatis não mudam.
- A barra mostra o calor final.

## 4. Visual (tela limpa)

A plaquinha deixa de ter texto e porcentagem. Três barrinhas empilhadas, 0,6 m de largura:

1. **Temperatura** (7 cm de altura): escala fixa de 0 a 300 para todas as espécies (acima de 300 o ponteiro encosta no fim). Fundo azul à esquerda e vermelho à direita, faixa ideal da espécie em verde **com um traço em cada ponta** (não depende só de cor), ponteiro branco no calor atual, floco à esquerda e chama à direita, desenhados por código. A posição do ponteiro responde "perto ou longe". Com escala fixa, a faixa do Rex é visivelmente menor que a do dodô.
2. **Choco** (5 cm): enche da esquerda para a direita, `incubação / 300`. Brilha quando está avançando.
3. **Estragar** (5 cm): esvazia. `segundos_restantes / 900`, onde `segundos_restantes = mínimo(900 - idade, integridade / perda_atual)`, com perda atual de 100/300 por segundo fora da faixa no chão, 100/1200 guardado e zero na faixa (aí vale só a idade). Cinza quando o limite é a idade, laranja quando é a integridade. **Vermelha** quando `segundos_restantes < (300 - incubação) / ritmo`: assim como está, não vai nascer.
   - A barra encolhe de uma vez quando o ovo sai da faixa e volta quando é salvo. É proposital.

As barrinhas aparecem só a até 6 m do jogador local ou com o ovo mirado. A prévia de colocação mostra a barra de temperatura com o ponteiro no ponto da prévia (calculado no computador de quem coloca, com o ambiente e as fontes; o Citipati não entra na prévia).

### 4.1 No inventário e na sacolinha

O ovo guardado não choca e não tem temperatura, então **não tem ponteiro**. O painel do item mostra:

- a barra de temperatura **só com a faixa da espécie** marcada (referência para quem vai colocar);
- por ovo (até 5 linhas, como hoje): barra de choco (cinza, parada) e barra de estragar, com o tempo em `m:ss`;
- texto: "Choca dentro da faixa marcada. No inventário não choca." Para Bronto e Rex, mais "Uma fogueira não basta."

## 5. Rede, save e desempenho

- Só o host calcula. O ovo replica `incubation`, `integrity`, `is_brooded`, `heat` (arredondado de 5 em 5) e `spoil_left` (de 5 em 5 s). O estado frio, ideal ou quente é derivado com a ficha.
- O resumo do ovo guardado ganha `age`; o host o reenvia a cada 5 s enquanto houver ovo.
- `LOG_EGG_LAID_*` continua, usando o mesmo estado.
- **Desempenho:** recalcular o calor de cada ovo a cada 0,5 s, em quadros alternados; fontes numa grade de células de 8 m, como a dos ovos (bloco 139).

### 5.1 Migração

- `egg_heat_min` e `egg_heat_max` passam de **metros** para **calor**, em todas as fichas (tabela 2.2). O padrão da classe vira 60 e 160.
- O ovo salvo não guarda temperatura: nada a converter no estado dele.
- Bases montadas para a regra antiga podem ficar fora da faixa (ex.: Stego a 5 m da fogueira dá 33, frio). Ovo no chão vindo de save anterior ganha `grace = 300` s sem perder integridade (a idade anda), salvo no ovo, e o dono recebe uma linha no registro: "O calor dos ovos mudou: confira a barrinha".

| Espécie | Hoje (m) | Em calor de 1 fogueira | Novo (calor) |
|---|---|---|---|
| Comp | 0 a 3 | 67 a 100 | 40 a 180 |
| Dodô | 0 a 3 | 67 a 100 | 30 a 200 |
| Carno | 0 a 3,5 | 58 a 100 | 90 a 170 |
| Nychus | 1,5 a 4 | 50 a 92 | 60 a 160 |
| Citipati | 1,5 a 3,5 | 58 a 92 | 50 a 170 |
| Parasauro | 1,5 a 5 | 33 a 92 | 60 a 160 |
| Trike | 2 a 6 | 17 a 83 | 80 a 170 |
| Rex | 2 a 4,5 | 42 a 83 | 170 a 230 |
| Stego | 2,5 a 6 | 17 a 75 | 80 a 170 |
| Anky | 3 a 6 | 17 a 67 | 80 a 160 |
| Bronto | 3 a 7 | 0 a 67 | 130 a 200 |

Muda o hábito: os grandes passam a querer o fogo **mais perto**, e encostar o ovo numa única fogueira (100) deixa de ser "quente" para qualquer espécie.

## 6. Critérios de aceite

1. Fogueira acesa a 1, 4 e 7 m dá 100, 50 e 0 (erro de até 1). Apagada dá 0. Duas a 4 m dão 100.
2. Para cada espécie, um ovo com calor igual a `mín` ou `máx` incuba; com 1 a menos ou a mais, não incuba e perde integridade.
3. Rex e Bronto: nenhuma posição com uma só fogueira choca. Rex com duas a 1,5 m choca; com três a 1 m fica quente.
4. Dodô choca com uma fogueira a 0,7 m e a 5 m.
5. Citipati sem fogo choca do Dodô ao Carno; não choca Bronto nem Rex. Com uma fogueira a 3 m, choca Rex, com `brooded` contando.
6. Save antigo: ovo no chão fora da nova faixa mantém a integridade por 300 s e o aviso sai uma vez.
7. A barra de estragar usa o menor entre idade e integridade, fica vermelha quando não dá para chocar, e o cliente vê os mesmos valores do host (atraso de até 5 s).
8. Nenhuma porcentagem na plaquinha; no inventário não há ponteiro.
9. 400 ovos e 100 fogueiras em headless: o cálculo de calor gasta menos de 10 ms por segundo de jogo.
10. Ambiente: sem fogo, um ovo de Rex a 50 m do vulcão incuba; um de dodô no pico mais alto, com uma fogueira a 1 m, não (-120 + 100 = -20).
11. Noite: Rex com três fogueiras a 2,5 m incuba de dia e à noite.

Entrega sugerida, na ordem de `temperatura-do-jogador.md`, seção 11:

| Bloco | Entrega | Depende |
|---|---|---|
| 191a | Calor somado (`HeatRules` do 194a), faixas nas fichas e migração; aceite 1 a 6 | 194a; perguntas 1 e 3 (sem resposta, vale o recomendado, são só dados e uma função) |
| 191b | Barrinhas no mundo, prévia e inventário; aceite 7 a 9 | 191a |
| 191d | Ambiente do lugar no ovo; aceite 10 | 191a |
| 194j e 194k | Abrigo e noite também no ovo; aceite 11 | pergunta 4 (abrigo) |
| 191c | Forja e panela | pergunta 2 |

## 7. Só jogando

- A escala de 300 e a faixa são legíveis a 6 m?
- Dá para montar o ninho do Rex olhando só o ponteiro, sem irritar?
- 300 s sem perder integridade de carência basta?
- A barra de estragar pulando ao sair da faixa é clara ou parece defeito?

## 8. Perguntas ao autor

1. **Citipati:** termostato com limite (recomendado: Rex ainda pede fogo) ou continua resolvendo tudo sozinho?
2. **Forja e panela** aquecem ovo? Recomendo depois: só a fogueira no primeiro bloco.
3. A grande maioria passa a pedir o ovo perto do fogo (tabela 5.1). Está certo, ou Stego, Trike e Bronto devem continuar querendo calor brando?
4. **Casa e ovo:** a proteção das paredes vale também para o ovo (recomendado) ou só para o jogador?
