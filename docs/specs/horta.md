# Spec: Horta, flores e sementes (SHIRO, 2026-12-22)

Regra do autor (2026-12-22): "Coletar flores e frutas pode extrair sementes utilizadas para a horta. Sementes de batata, nabo, milho, laranja."

Valores com (P) são propostas. Todos ficam em `@export` ou `.tres` (`data/horta/*.tres`), para o host ajustar.

**O que o jogador deve sentir:** passear e achar semente é descoberta; a horta é a comida segura da base. **Decisão com custo:** o que plantar em cada canteiro (rápido, nutritivo, ração ou água), se vale carregar água e onde gastar o adubo, que é pouco.

## 1. Regras respeitadas

- Só plantas e animais reais, sem espécie inventada. Nenhuma máquina planta, rega ou colhe (a composteira só transforma).
- Fome e sede não sobem de nível. A horta não dá bônus, só comida, água e ração.
- Só fundação impede renascimento: canteiro não conta.
- Sem teto de canteiros nem de dinos.

## 2. Fontes de semente

### 2.1 Flores (coletável novo)

- `ResourceNode` sem colisão, reserva 1, [E] à mão, sem ferramenta e sem Vigor. Some ao colher e renasce em **300 s** (P). Só fundação bloqueia (margem 0,5 m).
- A flor não vira item: ou dá a semente ("+1 Semente de milho") ou nada ("Sem semente").
- Chance **50%**, com garantia na 3ª tentativa após 2 falhas seguidas (contador por jogador, no host). Média calculada: 0,57 semente por flor, ou 1,75 flor por semente.
- Golpe de dino não colhe flor: não há o que carregar, e um golpe em luta apagaria o canteiro de flores.

| Cor | Semente | Onde (quantidade, P) |
|---|---|---|
| Vermelha | batata | campina z1 (8), resto do mapa (6), clareira (2) |
| Amarela | milho | campina leste z1b (8), resto do mapa (6), clareira (2) |
| Lilás | nabo | floresta z5 (8), campina z1 (8), clareira (2) |

Total 50 flores. A cor da flor e a da fruta apontam para a mesma semente (uma regra só para decorar).

### 2.2 Frutas silvestres (arbustos atuais)

**8% por fruta colhida** (P), à mão ou por golpe de dino, mesma chance. Um arbusto de 3 frutas dá ao menos 1 semente em 22% das vezes (0,24 em média).

| Fruta | Semente |
|---|---|
| Vermelhona | batata |
| Amarola | milho |
| Lilosa | nabo |

- À mão, a semente vai para a mochila; por golpe, para a carga do dino. Sem espaço, a semente se perde com aviso.
- A semente sai da fruta: arbusto sem fruta não dá semente.

Ritmo (calculado): com as flores da clareira, a 1ª semente sai no 1º minuto; 8 canteiros pedem ~14 flores, de 3 a 5 min de passeio.

### 2.3 Laranja: laranjeira silvestre

- Árvore própria (não entra no grupo `trees`: não dá madeira nem palha). **6 na floresta z5** (P), a ~185 m do início (26 s correndo).
- Copa com até 3 laranjas; [E] ou golpe de dino colhe; as frutas voltam em **300 s**.
- Cada laranja colhida: **35%** de semente de laranja. Uma árvore cheia dá ao menos 1 em 73%.
- A laranja é o prêmio da exploração: fica na zona mais densa e é a única comida que mata bem a sede.

## 3. Horta

### 3.1 Canteiro (peça)

| Campo | Valor (P) | Conta / motivo |
|---|---|---|
| Custo | 4 madeira + 4 palha, na bancada rústica | ~1 min (40 golpes de machado = 48 s + palha); 8 canteiros = ~8 min à mão, menos com Stego |
| Peso do kit | 2,4 kg | soma dos ingredientes |
| Medida | 1 célula 2 x 2 m, 0,2 m de altura, sem colisão | dinos e jogador passam por cima |
| Onde | **só no terreno**, com desnível máximo de 0,3 m na célula | é terra; fundação fica a 0,5 m ou mais do chão |
| Capacidade | 1 semente = 1 cultura | uma leitura por canteiro |
| Desmontar | devolve o kit como as outras peças; a planta se perde | |

Como não é fundação, o canteiro não impede dino selvagem de nascer perto: a horta fora da base corre risco, e isso é escolha do jogador.

### 3.2 Plantar, crescer, colher

- [E] no canteiro vazio planta a semente selecionada (barra 1 a 9) ou abre a lista das que o jogador tem.
- O crescimento anda só com o mundo aberto no host. Três estágios visíveis: broto, planta, madura.
- **Planta madura espera para sempre**: não apodrece nem cresce de novo sozinha.
- [E] na madura colhe e **replanta sozinho** (ligado por padrão; desliga no canteiro).
- Toda colheita anual devolve **1 semente garantida + 25% de uma extra**. Com 8 canteiros e 6 colheitas, ~12 sementes de sobra: a horta cresce sozinha devagar, e as flores servem para crescer rápido.

| Cultura | Tempo regado | Sem água | Rende | Destaque |
|---|---|---|---|---|
| Nabo | 10 min | 20 min | 2 | rápido, come cru |
| Batata | 20 min | 40 min | 3 | melhor comida (assada) |
| Milho | 30 min | 60 min | 4 | ração; menos idas à horta |
| Laranja (pomar) | 40 min para formar, depois 15 min por safra | o dobro | 3 por safra | sede; não replanta |

**Pomar:** a semente de laranja vai num canteiro e vira árvore fixa (tronco com colisão fina). A colheita deixa a árvore; não devolve semente garantida (25% por safra). Só sai desmontando o canteiro.

### 3.3 Água

- **Regar é opcional:** sem água cresce na metade da velocidade, nunca morre.
- [E] com cantil com água num canteiro seco gasta **1 gole** e rega o mirado e os 4 encostados (cruz), por um ciclo inteiro (na laranjeira, por uma safra).
- 1 cantil (4 goles) = até 20 canteiros; na prática ~16. 100 canteiros = 7 cantis = 70 s de recarga no poço.
- O custo é real: o mesmo gole mata a sede (25 pontos). Rios, quando existirem, só mudam onde encher.

### 3.4 Adubo

- **Todo dino domado e alimentado** solta 1 esterco a cada **10 min**; selvagem, a cada 20 min (só com jogador a até 60 m). Regra de `docs/recursos.md`.
- Montes a menos de 3 m se juntam num pickup só (com quantidade); sem isso, 200 dinos criariam 20 objetos por minuto. O monte some em 20 min.
- **Composteira** (6 madeira + 4 pedra, no chão): 2 esterco viram 1 adubo em 5 min; fila de até 10.
- 1 adubo por canteiro, posto no plantio (ou antes da safra): **+50% de rendimento** (nabo 3, batata 5, milho 6, laranja 5). Com replantio automático, gasta 1 da mochila se houver e a opção "adubar" estiver ligada.
- Escassez (calculado): 5 dinos = 15 adubos/h = 5 canteiros de batata sempre adubados. Base pequena escolhe onde usar; base grande aduba tudo criando mais dinos, que comem mais. O laço fecha pela comida.

### 3.5 Dinos na horta

| Espécie | Papel | Quando |
|---|---|---|
| Qualquer dino | esterco (aduba) | bloco H5 |
| **Parasauro** (montado) | golpe colhe canteiro **maduro** para a carga, com replantio se houver semente | bloco H6 |
| Phiomia (futura) | função única: esterco em escala (1 a cada 3 min) | futuro |
| Therizino | colhe a horta sozinho, na ordem "Coletar" (`therizino.md`) | bloco T4 |

- O Parasauro já é o coletor de fruta; a horta aumenta o valor dele sem dar função nova a outra espécie. Segue a coleta no golpe: até 3 canteiros por golpe, 1 canteiro inteiro por alvo, vale por acidente.
- Golpe em canteiro não maduro não faz nada. Canteiro não recebe dano de dino.
- Quando o Therizino chegar, o automático é dele; o golpe do Parasauro continua.

### 3.6 Tempo do jogador (calculado)

Colher e regar pegam o mirado e os 4 encostados. Com 20 canteiros: ~6 colheitas e ~6 regas, cerca de 30 s por ciclo. Nenhuma espera obriga a ficar parado.

## 4. Usos

### 4.1 Comida do jogador

Referência: carne assada 25 de fome, 0,5 kg (50 pontos/kg); fruta silvestre 6 de fome e 8 de sede.

| Item | Peso | Fome | Sede | Como |
|---|---|---|---|---|
| Nabo | 0,3 | 8 | 4 | cru |
| Batata | 0,3 | não se come | 0 | precisa assar |
| Batata assada | 0,3 | 18 | 0 | fogueira |
| Espiga de milho | 0,25 | 5 | 0 | cru |
| Milho assado | 0,25 | 14 | 0 | fogueira |
| Laranja | 0,2 | 8 | 15 | cru |
| **Ensopado** | 0,6 | 60 | 20 | panela: 2 batatas + 2 nabos + 1 gole, 20 s |
| Semente (qualquer) | 0,02 | | | |

Fogueira: batata e milho entram na mesma fila da carne (6 lugares, 15 s cada, sem carvão a mais). O ensopado rende 100 pontos de fome por kg: é a comida de expedição, ao custo de 40 min de horta e água.

### 4.2 Quanto a horta sustenta (por canteiro, regado, sem adubo)

| Cultura | Unid./h | Fome/h | Canteiros para 1 jogador (100 fome/h) |
|---|---|---|---|
| Nabo | 12 | 96 | 1,0 |
| Batata assada | 9 | 162 | 0,6 |
| Milho assado | 8 | 112 | 0,9 |
| Laranja | 12 | 96 (+180 de sede/h) | 1,0 |

Supõe colher na hora (teto teórico; na prática 50 a 70%). Nenhuma domina: batata dá mais comida mas precisa de fogo; nabo não precisa; milho pede um terço das idas do nabo; laranja mata sede mas demora 40 min e mora longe. Sede pede 150/h: a laranjeira cobre uma pessoa com 1 canteiro.

Faixas seguras: rendimento da batata 2 a 4 (acima, 1 canteiro alimenta o grupo e a caça perde sentido); tempo do nabo 6 a 15 min (abaixo, vira clique sem parar).

### 4.3 Ração e comida de dino

- Nabo, batata crua, milho e laranja entram em `diet_foods` dos herbívoros e no comedouro (saciedade: nabo 10, batata 10, milho 12, laranja 8; fruta silvestre = 8). Não entram como comida de doma.
- **Ração herbívora de horta** (panela): 2 ovos + 2 milhos + 2 nabos + 2 fibras = **4 rações** (a atual, com vermelhona, rende 2). O dobro premia a horta e mantém o ovo, logo o Comp. A panela tenta esta receita antes da antiga.
- Ração carnívora não muda.

### 4.4 Estrago

Vegetais, assados, ensopado, ração e semente **não estragam**: vale a regra do autor (só carne, ovo e ração estragam, e ração segue sem estrago por ora). O acúmulo é limitado porque a planta madura só volta a produzir depois de colhida. Ver decisão 1.

### 4.5 XP

Colher canteiro = "coletar à mão" (2 por unidade, dentro da cota de 600 XP/h). Flor sem semente não dá XP. Construir canteiro = 3 (peça de palha).

## 5. Co-op, save e escala

- O host é dono de tudo: chance da semente, crescimento, água, adubo. Cliente só pede por RPC; o host confere distância (4 m), dono da construção (mesma regra das outras peças) e itens.
- **Sem `_physics_process` nem sincronizador por canteiro.** Um único gerente no host (`GardenManager`) avança todos 1 vez por segundo (500 canteiros = 500 somas/s).
- Rede: enviar só mudanças de estágio, água, adubo e cultura; quem entra recebe o estado completo uma vez.
- Desenho: MultiMesh por região de 16 m, como as peças (bloco 63). Sem colisão no canteiro.
- Save por canteiro: `{crop, progress, watered, fertilized, replant}`. Flores e laranjeiras no `resources` já existente. Chaves ausentes = vazio ou cheio; `SaveGame.VERSION` não muda.
- Valores por servidor: `garden_growth_mult` (1,0), `seed_chance_mult` (1,0).

Casos de borda: dois jogadores colhendo o mesmo canteiro (o primeiro leva); mochila cheia (colhe só o que couber; o resto fica no canteiro, sem replantar); sem semente para replantar (fica vazio); arbusto e flor sob um canteiro esperam para renascer.

## 6. Blocos de implementação

| Bloco | Conteúdo | Dá para jogar |
|---|---|---|
| H1 | Flores, sementes, chance nas frutas (mão e golpe), save | sair colhendo semente |
| H2 | Canteiro, plantar, crescer, colher, replantar; nabo, batata, milho; nabo e milho crus | 1ª horta |
| H3 | Rega com cantil, assados na fogueira | cozinhar a colheita |
| H4 | Laranjeira silvestre e pomar | expedição à floresta |
| H5 | Esterco, composteira, adubo | dinos ajudando a horta |
| H6 | Comida de dino, ração de horta, ensopado, golpe do Parasauro | horta ligada à criação e à escala |

Arte (`YATORA`): 3 flores, laranjeira, canteiro com 3 estágios por cultura, composteira, monte de esterco, ícones. H1 e H2 podem usar primitivas.

## 7. Critérios de teste

**H1**
1. 1.000 flores colhidas no teste: entre 54% e 60% dão semente; nunca 3 falhas seguidas do mesmo jogador.
2. 1.000 frutas: 6% a 10% de semente, da cor certa, à mão e por golpe.
3. Flor volta em 300 s; com fundação por cima, não volta.
4. Cliente remoto colhe e recebe a semente; save antigo abre sem erro.

**H2**
5. Canteiro recusa fundação e desnível acima de 0,3 m.
6. Sem água: nabo amadurece em 1.200 s; madura continua madura depois de 1 h.
7. Colher dá 2 nabos + 1 semente (às vezes 2) e replanta; sem espaço, nada se perde.
8. Salvar e carregar no meio do crescimento mantém o progresso.

**H3**
9. 1 gole rega 5 canteiros em cruz; nabo amadurece em 600 s; cantil vazio recusa.
10. 6 batatas na fogueira: 6 assadas em 90 s; batata crua recusa comer.

**H4**
11. Laranjeira plantada: 1ª safra em 2.400 s (regada), depois a cada 900 s; não dá madeira nem palha.

**H5 e H6**
12. Dino com fome zero não solta esterco; 2 montes a menos de 3 m viram 1.
13. 2 esterco = 1 adubo em 300 s; batata adubada rende 5.
14. Golpe do Parasauro colhe só maduros; Stego e Trike não mexem no canteiro.
15. Ração de horta rende 4.
16. 500 canteiros: host sem queda perceptível de quadros e sem pacote contínuo de rede.

## 8. Decisões em aberto para o autor

| # | Pergunta | Recomendação |
|---|---|---|
| 1 | Vegetais estragam? | **Não.** Segue a sua regra atual; se a horta acumular demais, batata e nabo com 30 a 60 min |
| 2 | Água é obrigatória? | **Não:** sem água cresce na metade. Obrigatória vira tarefa sem escolha |
| 3 | O Parasauro montado colhe a horta até o Therizino existir? | **Sim.** Aumenta a função de coleta de fruta que ele já tem |
| 4 | Replantio automático com semente devolvida? | **Sim.** Sem isso, 100 canteiros viram 200 cliques a mais |
| 5 | Canteiro só no chão (não em cima da fundação)? | **Sim.** É terra; se quiser horta elevada, vira outra peça depois |

## 9. Calculado x precisa jogar

- **Calculado:** chances de semente, tempo de juntar canteiros, comida por hora, cantis por área, adubo por dino.
- **Precisa jogar:** se 10/20/30 min parecem bons; se colher em cruz é cômodo; se 8% nas frutas é percebido; se a horta tira a vontade de caçar; se as flores aparecem o bastante; se o esterco no chão polui a base.

## 10. Decisões tomadas (2026-12-22)

O autor pediu para seguir com as recomendações ("pode implementar tudo"). Decidido: (1) legumes e laranja não estragam; (2) água opcional, sem água cresce na metade da velocidade; (3) colheita replanta sozinha com a semente devolvida; (4) canteiro só no chão, nunca sobre fundação; (5) o Parasauro **não** colhe (regra de uma função principal por dino: ele é vigilante, cuida de filhotes e é montaria rápida); a colheita é à mão até o Therizino existir.
