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
- **Abrigo:** recomendo que valha para o ovo igual ao jogador (pergunta 1). No pico, uma casa de metal leva -120 a -70; nunca zera.

### 2.1 Fontes

| Fonte | `I` | `R` | Quando conta | Entra |
|---|---|---|---|---|
| Fogueira | 100 | 7 m | com combustível | bloco 1 |
| Forja | 120 | 8 m | só trabalhando | bloco 191c (resposta do autor) |
| Panela | 60 | 5 m | só cozinhando | bloco 191c (resposta do autor) |
| Lampião | 40 | 4 m | aceso | não existe ainda; serve de ajuste fino |

Forja e panela aquecem ovo **e** jogador (resposta do autor, 2026-12-24), pelo mesmo modelo somado. Hoje só a fogueira está no grupo `heat_source`.

| Forja ou panela e o ovo | Conta | Resultado |
|---|---|---|
| 1 forja | 120 a 1 m | choca Dodô até 6,2 m, Citipati até 5,1, Parasauro até 4,5, Stego até 3,3, Carno até 2,8; Bronto e Rex não |
| Forja + fogueira a 1 m | 220 | ninho do Rex com duas peças |
| Forja + panela a 1 m | 180 | Rex choca, só enquanto as duas trabalham |
| 1 panela | 60 a 1 m | só Dodô (até 3 m), Comp e Citipati; cozinha em 20 s, então é um empurrão, não um ninho |

Forja e panela só aquecem trabalhando: para os 300 s de choco a forja precisa de fila e combustível, e o ovo esfria quando ela para. `I` e `R` são campos exportados da fonte.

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

Resposta do autor (2026-12-24): "seria legal ele estabilizar a temperatura sozinho. Se ficar desbalanceado, vamos ajustar." É o comportamento de hoje, mantido sem limite:

`calor_final = meio_da_faixa` para o ovo sob cuidado, com ou sem fogo, em qualquer ambiente.

- Vale para qualquer ovo, inclusive Bronto e Rex, no pico, no vulcão ou de noite.
- Raio de 2,5 m, 3 ovos, fome em dobro, ritmo (1 + Aptidão), recuperação de integridade, `brooded`, vínculo 50 e a escolha entre dois Citipatis não mudam.
- A barra mostra o ponteiro no meio da faixa.
- **O que pode desbalancear:** com um Citipati, o ninho do Rex deixa de custar 10 a 15 madeiras e posição. O custo que resta é domar e alimentar o Citipati (dobro) e o limite de 3 ovos. Se ficar fácil, o ajuste é um campo exportado `brood_max_offset` (correção máxima de 120 faria o Rex pedir uma fogueira); não implementar agora.

## 4. Visual (tela limpa)

A plaquinha deixa de ter texto e porcentagem. Três barrinhas empilhadas, 0,6 m de largura:

1. **Temperatura** (7 cm de altura): escala fixa de 0 a 300 para todas as espécies (acima de 300 o ponteiro encosta no fim). Fundo azul à esquerda e vermelho à direita, faixa ideal da espécie em verde **com um traço em cada ponta** (não depende só de cor), ponteiro branco no calor atual, floco à esquerda e chama à direita, desenhados por código. A posição do ponteiro responde "perto ou longe". Com escala fixa, a faixa do Rex é visivelmente menor que a do dodô.
2. **Choco** (5 cm): enche da esquerda para a direita, `incubação / 300`. Brilha quando está avançando.
3. **Estragar** (5 cm): esvazia. `segundos_restantes / 900`, onde `segundos_restantes = mínimo(900 - idade, integridade / perda_atual)`, com perda atual de 100/300 por segundo fora da faixa no chão, 100/1200 guardado e zero na faixa (aí vale só a idade). Cinza quando o limite é a idade, laranja quando é a integridade. **Vermelha** quando `segundos_restantes < (300 - incubação) / ritmo`: assim como está, não vai nascer.
   - A barra encolhe de uma vez quando o ovo sai da faixa e volta quando é salvo. É proposital.

As barrinhas aparecem só a até 6 m do jogador local ou com o ovo mirado. A prévia de colocação mostra a barra de temperatura com o ponteiro no ponto da prévia (calculado no computador de quem coloca, com o ambiente e as fontes, incluindo forja e panela trabalhando; o Citipati não entra na prévia).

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

O autor confirmou (2026-12-24) que Stego, Trike e Bronto passam a pedir o fogo mais perto. Muda o hábito: os grandes passam a querer o fogo **mais perto**, e encostar o ovo numa única fogueira (100) deixa de ser "quente" para qualquer espécie.

## 6. Critérios de aceite

1. Fogueira acesa a 1, 4 e 7 m dá 100, 50 e 0 (erro de até 1). Apagada dá 0. Duas a 4 m dão 100.
2. Para cada espécie, um ovo com calor igual a `mín` ou `máx` incuba; com 1 a menos ou a mais, não incuba e perde integridade.
3. Rex e Bronto: nenhuma posição com uma só fogueira choca. Rex com duas a 1,5 m choca; com três a 1 m fica quente.
4. Dodô choca com uma fogueira a 0,7 m e a 5 m.
5. Citipati sem fogo choca qualquer ovo, Bronto e Rex inclusive, no pico, no vulcão e de noite, com `brooded` contando. Três fogueiras a 1 m em volta do ovo cuidado também não o esquentam.
6. Save antigo: ovo no chão fora da nova faixa mantém a integridade por 300 s e o aviso sai uma vez.
7. A barra de estragar usa o menor entre idade e integridade, fica vermelha quando não dá para chocar, e o cliente vê os mesmos valores do host (atraso de até 5 s).
8. Nenhuma porcentagem na plaquinha; no inventário não há ponteiro.
9. 400 ovos e 100 fogueiras em headless: o cálculo de calor gasta menos de 10 ms por segundo de jogo.
10. Ambiente: sem fogo, um ovo de Rex a 50 m do vulcão incuba; um de dodô no pico mais alto, com uma fogueira a 1 m, não (-120 + 100 = -20).
11. Noite: Rex com três fogueiras a 2,5 m incuba de dia e à noite.
12. Forja trabalhando a 1 m dá 120 e parada dá 0; panela cozinhando dá 60. Forja e fogueira a 1 m chocam o Rex; o jogador no mesmo ponto sente 220.

Ordem dos blocos (os `194x` estão em `temperatura-do-jogador.md`, seção 11):

| Ordem | Bloco | Entrega | Aceite | Depende |
|---|---|---|---|---|
| 1 | 194a | `HeatRules`: fontes somadas e ambiente | ver a spec do jogador | nada |
| 2 | 191a | Calor somado nos ovos, faixas nas fichas, Citipati sem limite e migração | 1 a 6 | 194a |
| 3 | 191b | Barrinhas no mundo, prévia e inventário | 7 a 9 | 191a |
| 4 | 191c | Forja e panela como fontes (ovo e jogador) | 12 | 191a |
| 5 | 191d | Ambiente do lugar no ovo | 10 | 191a |
| 6 | 194j e 194k | Abrigo e noite também no ovo | 11 | pergunta 1 (abrigo) |

## 7. Só jogando

- A escala de 300 e a faixa são legíveis a 6 m?
- Dá para montar o ninho do Rex olhando só o ponteiro, sem irritar?
- 300 s sem perder integridade de carência basta?
- A barra de estragar pulando ao sair da faixa é clara ou parece defeito?

## 8. Perguntas ao autor

1. **Casa e ovo:** a proteção das paredes vale também para o ovo (recomendado) ou só para o jogador?
