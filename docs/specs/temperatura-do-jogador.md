# Temperatura do jogador

Spec da `SHIRO`, bloco 194. Regra do autor (2026-12-24). Usa o mesmo calor somado de `calor-do-ovo.md` (bloco 191). Todos os números são **provisórios**: a conta mostra coerência, não diversão.

## 1. Regra do autor (transcrita)

"O ser humano tem uma faixa de temperatura ideal. Muito quente: sente calor, começa a ficar superaquecido, sentindo mais sede. Frutas dão pequena recuperação de sede, bem pouco. Roupas leves vão ajudar a reduzir um pouco o calor. Próximo de muitas fontes de calor um humano começa a sentir os efeitos. Comidas especiais ajudam a superar esse calor, mas o ideal é se afastar para lugares mais frescos; corre o risco de desmaiar por um pequeno período, 20 s. Já o frio é o contrário: humanos podem começar a sentir mais fome; o frio pode matar, dá dano aos poucos quando muito alto. Roupas de frio, comidas especiais e fontes de calor podem ajudar a superar. Tocha de mão serve como fonte de pouco calor. Montar num mamute [jura] proteção do calor. Comer carne cozida ou assada dá uma pequena cura. Poção de cura pode ser fabricada na panela, mas estraga com o tempo."

**O que sentir:** o lugar pede preparo. Subir a montanha ou entrar no vulcão é uma decisão (roupa, comida, tocha ou voltar), e o ninho do Rex é quente para quem cuida dele.

### 1.1 Respostas do autor (2026-12-24)

1. O mamute protege do **frio**; entra depois, quando houver um bioma de frio.
2. Ambientes frios (neve, montanhas) e quentes (vulcão, perto de lava) têm temperatura própria. Vale também para os ovos.
3. O desmaio pode ser aos **60 s**.
4. O aliado **não acorda** o desmaiado, mas pode **arrastar** o corpo para um lugar mais fresco.
5. Couro é a primeira roupa de frio.
6. "A fruta recupera 2% da sede", então 50 frutas recuperam 100%.
7. Um pedaço de carne ativa uma regeneração de 2% por 5 s; a poção de cura ativa cura de 5% por 15 s.
8. Dia e noite e água entram nos planos.
9. Vulcão e montanhas são ricos em obsidiana e metal (o vulcão, em especial, em obsidiana); nas montanhas há cristais para fazer vidro.
10. "Construções costumam proteger da temperatura conforme o material utilizado. Palha protege pouco de frio e calor; já o metal é uma boa proteção. Mas só estar em casa não vai te salvar do frio ou do calor."

## 2. O que já existe (lido no código)

| Assunto | Hoje |
|---|---|
| Temperatura do mundo, clima, dia e noite, água no mapa | **Não existem.** Há um sol fixo; rios e mares ficaram para depois |
| Relevo | Morros de 10 a 17 m, montanhas de 40 a 62 m, vulcão de 90 m em (-140, -125), base de 80 m e rampa até 135 m. Plano até 95 m do centro |
| Zonas | `ZoneData` (centro, raio, spawns), sem campo de temperatura |
| Fome e sede | `PlayerNeeds` (host). Fome 100 em 3600 s, sede 100 em 2400 s, dano em 0. Fome e sede 80 no início |
| Frutas | Já dão sede: frutas silvestres 8, laranja 15, nabo 4. Gole do cantil: 25 |
| Cura do jogador | **Nenhuma.** A vida só volta ao renascer; `Health.heal` é usado só pelos dinos |
| Roupas | Slots peito, pernas, pés e mão esquerda (escudo). Fibra (camisa, calça), botas de palha, ferro. Só proteção contra golpe |
| Panela | Lista de receitas; cozinha a **primeira** que o inventário cobre, sem escolha. 20 s, 1 madeira |
| Itens que estragam | `spoil_epoch_seconds` + `spoils_into`; cada unidade dura de 1 a 2 épocas; geladeira 5x mais lenta |
| Carne | Assada na fogueira (comida 25, época 720 s). O ensopado atual é de batata e nabo, sem carne |
| Tocha, poção, mamute, efeitos temporários do jogador | **Não existem.** O mamute só aparece nos docs como espécie futura (fonte de pelagem em `recursos.md`; fere pedra) |

## 3. Temperatura num ponto

```
sensação = ambiente_abrigado(ponto) + fontes(ponto) - proteções
```

Unidade: a mesma "unidade de calor" do ovo. `0` é o dia ameno da clareira.

- **Fontes:** `I x limitar((R - d) / (R - 1), 0, 1)`, somadas, sem bloqueio por parede. Uma única função (`HeatRules.sources_at`) serve ovo e jogador: fogueira `I = 100`, `R = 7` vale igual para os dois; forja (`I = 120`, `R = 8`, só trabalhando) e panela (`I = 60`, `R = 5`, só cozinhando) também aquecem os dois (resposta do autor, 2026-12-24; bloco 191c). A medida no jogador é no centro do corpo.
- **Ambiente** (`HeatRules.ambient_at`) vale para o jogador **e para o ovo** (resposta 2).
- **Abrigo** (3.3) reduz só o ambiente. **Proteções** (roupa e comida) só valem para o jogador.

### 3.1 Ambiente

```
v = limitar((135 - distância_horizontal_ao_vulcão) / 110, 0, 1)
ambiente = zona + 260 x v - min(140, 3 x max(0, y - 22)) x (1 - v) + noite
```

| Parcela | Valor | Conta |
|---|---|---|
| Zona (`ZoneData.ambient_heat`) | 0 em todas hoje | gancho para neve e deserto |
| Altitude | -3 por metro acima de 22 m, teto -140 | morros (até uns 20 m) ficam amenos; "com frio" acima de 32 m, "gelando" acima de 49 m |
| Vulcão e lava | até +260, anula o frio da altitude | "com calor" a menos de 61 m do centro (sem roupa: 71 m), "superaquecido" a menos de 42 m |
| Noite (bloco 194k) | 0 de dia, -40 à noite | ver 3.2 |
| Água (dependência futura) | -60 dentro dela; margem de rio e sombra a definir | só quando houver rios ("relevo do mapa": depois) |

Pontos calculados (sem a irregularidade de 7% do relevo): centros das zonas jogáveis 0, exceto a mata do Carnotauro (+29) e a serra (-16). Picos: -54 a -72, e -120 no mais alto (62 m).

No mapa atual, **frio de dia só existe no alto das montanhas e calor natural só no vulcão**. Se as montanhas não forem escaláveis na prática, o frio quase não aparece (testar no editor).

### 3.2 Dia e noite

- Ciclo de 24 min: 14 de dia, 1 de anoitecer, 8 de noite, 1 de amanhecer (provisório). A parcela `noite` anda em linha reta nas transições.
- Relógio do mundo no host, replicado e salvo. Configurável por servidor (duração e `-40`).
- Efeito: clareira à noite fica "com frio" sem roupa de couro, casa ou fogo (fome 2x em 8 dos 24 min, ou um terço a mais de fome no ciclo). É o motivo para voltar ao fogo à noite. No pico mais alto a noite chega a -160: com couro completo, -80, no limite do "gelando".
- A luz (sol, céu, escuridão) é trabalho de `SORA` e `YATORA`; a regra de temperatura não depende dela.

### 3.3 Abrigo (casa)

**Estar dentro**, num ponto, exige as duas coisas:

1. um **teto** acima da cabeça (a mesma busca do `RoofCutaway`); e
2. nas **quatro direções** da grade, seguindo célula a célula **sob teto** no mesmo andar, chegar a uma **parede ou porta fechada** em até 12 células (24 m).

Porta ou portão aberto, cerca, coluna e vão não fecham o lado. Varanda e teto solto não contam. Um buraco fora dessas quatro linhas é ignorado (aproximação aceita).

**Desempenho, sem teto de peças:** usa o índice da grade que já existe (`StructureRules.build_index`, dicionários por célula, refeito só quando as peças mudam). Uma consulta faz no máximo 4 x 12 leituras de dicionário mais a busca do teto, com 100 ou 100 mil peças. O resultado é guardado por (célula, andar) e descartado quando `StructureRules.revision` muda. Jogadores a cada 0,5 s; ovos parados na prática só consultam o cache.

**Proteção por material:** reduz o ambiente (frio ou calor) até um teto, e **nunca mais que a metade**:

```
redução = min(|ambiente| / 2, teto_do_material)
```

| Material (nível da peça) | Teto | Existe hoje |
|---|---|---|
| Palha | 10 | sim |
| Madeira | 20 | sim |
| Pedra | 35 | só o piso |
| Metal | 50 | não |

Vale o **pior material** entre o teto e as quatro paredes achadas (uma parede de palha numa casa de metal protege como palha).

| Ambiente | Palha | Madeira | Pedra | Metal |
|---|---|---|---|---|
| Vulcão, centro (+260) | +250 super | +240 super | +225 super | +210 com calor |
| Vulcão, 35 m (+236) | +226 super | +216 com calor | +201 com calor | +186 com calor |
| Noite na clareira (-40) | -30 ideal | -20 ideal | -20 ideal | -20 ideal |
| Pico mais alto, dia (-120) | -110 gelando | -100 gelando | -85 gelando | -70 com frio |
| Pico mais alto, noite (-160) | -150 gelando | -140 gelando | -125 gelando | -110 gelando |

Casa resolve a noite amena e **nunca** resolve sozinha o extremo, como o autor pediu. A casa não reduz as fontes: ninho com três fogueiras continua quente lá dentro.

### 3.4 Fontes perto

| Situação | Sensação (ambiente 0) | Estágio sem roupa |
|---|---|---|
| 1 fogueira a 1 m | 100 | ideal |
| 2 fogueiras a 2,5 m | 150 | ideal (limite) |
| 2 fogueiras a 1 m | 200 | com calor |
| 3 fogueiras a 2,5 m (ninho do Rex) | 225 | superaquecido |
| 3 fogueiras a 1 m | 300 | superaquecido |
| 1 forja trabalhando a 1 m | 120 | ideal |
| 1 panela cozinhando a 1 m | 60 | ideal |
| Forja + panela a 1 m | 180 | com calor |
| Forja + fogueira a 1 m | 220 | com calor (no limite) |
| Forja + fogueira + panela a 1 m | 280 | superaquecido |

Uma fogueira de dia nunca causa calor. "Muitas fontes perto" causa.

## 4. Faixa e estágios

| Estágio | Entra quando | Efeito novo | Mantém |
|---|---|---|---|
| Gelando | abaixo de -80 | dano 0,5 de vida/s | fome 2x |
| Com frio | -80 a -30 | fome 2x | |
| Ideal | -30 a 150 | nenhum | |
| Com calor | 150 a 220 | sede 2x | |
| Superaquecido | acima de 220 | exaustão sobe até o desmaio | sede 2x |

- Para trocar de estágio, a sensação precisa passar o limite por 5 unidades e ficar 3 s (evita piscar).
- **Fome 2x:** cheio a zero em 30 min (de 80, 24 min). **Sede 2x:** 20 min (de 80, 16 min). Uma hora com calor gasta 300 de sede: 12 goles ou 150 frutas (seção 6).
- **Frio mata:** 100 de vida em 200 s. A 7 m/s, sair da zona gelada leva menos de 1 min. O dano ignora roupa e escudo; a morte diz "morreu de frio".

### 4.1 Desmaio

- **Exaustão** de 0 a 100, sem sorteio: superaquecido sobe 100 em 60 s (o desmaio aos 60 s, resposta 3); entre 150 e 220 desce 100 em 60 s; abaixo de 150 desce 100 em 30 s.
- Em 100: desmaia por **20 s**.
- Desmaiado: cai, não anda, não ataca, não bloqueia, não usa item nem interface; é desmontado; dinos podem atacá-lo e o dano vale normalmente; o bate-papo continua. O desmaio em si não dá dano.
- **Ao acordar**, sempre aos 20 s (ninguém acorda antes, resposta 4), a exaustão fica conforme o lugar em que ele está:

| Sensação ao acordar | Exaustão | Próximo desmaio |
|---|---|---|
| até 150 (foi levado ao fresco) | 0 | nenhum |
| 150 a 220 | 25 | não sobe; desce em 15 s |
| acima de 220 | 50 | em 30 s |

- **Ficou no calor:** sozinho ele entra num ciclo de 20 s caído e 30 s de pé. Em 30 s anda 120 m (4 m/s), o bastante para sair de qualquer área quente do mapa. Quem insiste fica exposto a dinos e gasta sede em dobro; com a sede em 0 toma o dano normal da sede. O calor em si não mata.

### 4.2 Arrastar o desmaiado (co-op)

Não há nada de arrasto no código. Reaproveita-se a interação [E], a velocidade de andar e a trava de correr e pular da carga pesada (`CarryRules`).

- [E] a até 2 m de um aliado desmaiado: **arrastar**. [E] de novo solta.
- Quem arrasta: anda a **2 m/s** (metade de 4), não corre, não pula, não ataca, não bloqueia, não usa item. Não pode arrastar montado, desmaiado ou com 100% de carga.
- O corpo segue 1,2 m atrás. O computador do desmaiado move o próprio boneco atrás de quem arrasta (o movimento é do cliente); o host decide quem arrasta.
- Solta sozinho: desmaiado acordou ou morreu; quem arrasta tomou dano, desmaiou, montou ou saiu; distância acima de 3 m ou desnível acima de 1,5 m.
- Um arrastador por corpo. Quem arrasta sente o calor normalmente.
- Conta: 20 s menos uns 3 s para chegar = até 34 m arrastados. No vulcão, quem caiu a 30 m do centro sai da zona de superaquecimento (42 m) com 12 m. Perto de fogueiras, 5 m resolvem.
- Um dino arrastar (ex.: laço do Equus, anotado em `recursos.md`) fica para depois.

## 5. Mitigação

Cada proteção **só reduz o lado dela e nunca passa de 0**: roupa de frio não esquenta quem está ameno, roupa leve não esfria.

### 5.1 Roupas (slots que já existem)

| Peça | Receita | Contra calor | Contra frio | Golpe |
|---|---|---|---|---|
| Camisa de fibra (vira a leve) | a atual | 10 | 0 | 8% |
| Calça de fibra | a atual | 10 | 0 | 6% |
| Botas de palha | a atual | 5 | 0 | 4% |
| Casaco de couro (novo) | 3 couro curtido + 4 fibra | -15 | 40 | 8% |
| Calça de couro (nova) | 2 couro curtido + 3 fibra | -10 | 25 | 6% |
| Botas de couro (novas) | 1 couro curtido + 2 fibra | -5 | 15 | 4% |
| Peças de ferro | as atuais | -10 peito, -5 pernas, 0 pés | 0 | atuais |

Valor negativo soma calor. Totais: leve 25 contra calor; couro 80 contra frio e 30 a mais no calor.

- Leve no vulcão: o superaquecimento passa a valer só a menos de 31 m (antes 42 m). "Um pouco", como pedido.
- Couro: de dia o "gelando" exigiria -160, abaixo do teto de -140; só sente frio acima de 59 m. À noite, nos picos mais altos, pode gelar (até -180): falta comida ou tocha. No ninho do Rex o couro atrapalha.
- Escolha: proteção contra golpe (ferro) piora o calor e não protege do frio.

`recursos.md` já registra roupa de frio "básica = pelagem + couro; leve = penas + couro". Pelagem e penas não existem, por isso o couro entra como primeiro degrau (resposta 5). Quando a pelagem existir: conjunto de 120.

### 5.2 Comidas especiais (panela)

| Prato | Receita (+ 1 madeira) | Fome | Sede | Temperatura (300 s) | Cura | Época de estrago |
|---|---|---|---|---|---|---|
| Salada fresca | 2 laranja + 1 nabo + 1 gole | 20 | 25 | 60 contra calor | nenhuma | 1200 s |
| Caldo quente | 1 carne crua + 2 batata + 1 gole | 40 | 10 | 60 contra frio | a da carne (2%/s por 5 s) | 1200 s |

- **Um efeito de cada tipo por vez.** Tipos: *temperatura* (fresco ou quente; um substitui o outro) e *cura* (seção 7.1).
- A panela precisa ganhar **escolha de receita**: hoje pega a primeira que o inventário cobre, e com mais pratos o jogador não controlaria o que sai.
- No vulcão: leve + salada = 85 de proteção; 260 - 85 = 175. Fica com calor, sem desmaio. No pico: caldo sem roupa = -60, só fome.

### 5.3 Tocha de mão

- Receita à mão: 1 madeira + 2 fibra. Vai no slot da **mão esquerda**: ou tocha, ou escudo.
- É fonte de calor `I = 35`, `R = 3` m, presa a quem segura. Vale para quem segura, para quem está ao lado e para ovos, pelo mesmo modelo. Sozinha só alcança o mínimo do dodô (30), e exigiria ficar 300 s parado.
- Queima 300 s equipada; ao acabar, o host gasta a próxima do inventário. Guardada, não queima e o resto é mantido (um contador por jogador, sem durabilidade por item).
- Conta: no pico (-120), tocha leva a -85 (ainda gelando); tocha + casaco leva a -45 (só fome).

### 5.4 Mamute

Depois, junto com um bioma de frio (resposta 1), em spec própria de espécie: campo `rider_cold_protection = 80` em `DinoSpecies`, valendo só montado.

## 6. Sede, fruta e carne

A sede máxima é **100** (`necessidades.tres`), então 1 ponto = 1%. Hoje a sede vai de 100% a 0 em 40 min (2,5% por minuto) e o gole do cantil dá 25%.

| Item | Sede hoje | Sede nova |
|---|---|---|
| Frutas silvestres (vermelha, lilás, amarela) | 8% | **2%** (50 frutas = 100%) |
| Laranja (horta) | 15% | 4% (proposta) |
| Nabo (horta) | 4% | 2% (proposta) |
| Ensopado | 20% | 20% |
| Gole do cantil | 25% | 25% |

- Uma fruta segura 48 s de sede (24 s com calor). Uma hora com calor gasta 300%: **12 goles** ou 150 frutas. A água passa a ser o cantil; a fruta é o "bem pouco". A comida das frutas não muda.
- **Risco no começo do jogo:** o cantil pede 2 couro, 4 fibra e a bancada rústica, e sem cantil o poço não mata a sede. Só com fruta, de 80% chega-se a 0 em 32 min, comendo uma a cada 48 s. Recomendo, no mesmo bloco, o cantil passar a pedir 2 madeira + 6 fibra, sem couro (pergunta 2).

### 6.1 Carne

- Carne **cozida ou assada** ativa regeneração de **2% da Vida máxima por segundo, por 5 s** (10% no total). Carne crua e podre não curam.
- Leitura escolhida para "2% por 5 s" (pergunta 1): a outra (2% no total) daria 2 de vida por carne, imperceptível, e deixaria a poção (5% no total em 15 s) mais lenta que a carne.
- Comer com fome >= 95% hoje é recusado. Passa a ser permitido quando o item cura e a vida não está cheia.
- Custo: Vida cheia a partir de quase zero = 10 carnes (150 s de fogueira) e 50 s comendo. 2%/s empata com um Comp (3 de dano a cada 1,5 s) e perde de um Nychus (15/s).

## 7. Poção de cura

| Campo | Valor |
|---|---|
| Receita (panela) | 4 fruta lilás + 1 laranja + 1 gole + 1 madeira |
| Cura | **5% da Vida máxima por segundo, por 15 s** (75% no total) |
| Peso | 0,4 kg |
| Estrago | época de 900 s: cada uma dura de 15 a 30 min; na geladeira, de 75 a 150 min |
| Engarrafada (bloco 194l) | a mesma receita + 1 frasco: época de 1800 s |
| Vira | `food_rotten` |

- Não mata fome nem sede. Usa-se pela barra rápida, mesmo com fome cheia.
- Vale mais que a carne (2,5x a taxa, 7,5x o total) e cobra laranja (horta), água e validade: não dá para estocar. Não vence sozinha um Nychus (15/s contra 5/s), só alonga a fuga.
- A planta venenosa (`herb`) não entra, para não confundir.

### 7.1 Um efeito de cura por vez

- Só existe **um** efeito de cura no jogador. Carne e poção **não somam**.
- A cura mais forte substitui a mais fraca. A poção substitui a carne.
- A mesma cura de novo **renova a duração cheia**, sem somar taxa nem tempo.
- Cura mais fraca com uma mais forte ativa: recusada sem gastar o item. Se o item também mata fome e a fome está abaixo de 95%, come-se: vale a fome, a cura é ignorada.
- Dano não cancela o efeito. A morte cancela. O efeito segue durante o desmaio.

## 8. Interface (tela limpa)

- Um ícone pequeno junto das barras de fome e sede, **escondido no ideal**: um floco (com frio), dois (gelando), uma chama (com calor), duas (superaquecido). Forma e número, não só cor. Desenhado por código, no mesmo estilo das barrinhas do ovo.
- Superaquecido ou exaustão acima de 0: anel em volta do ícone enchendo até o desmaio.
- Aviso ao entrar no estágio, só no registro de atividades. Em 50 (faltam 30 s): "Muito calor: procure um lugar fresco". Em 75 (faltam 15 s): "Você vai desmaiar", com a borda da tela pulsando de leve.
- Efeito ativo de comida na linha de efeitos que já existe (`hud_effects_row`), com o tempo.
- No inventário, ao passar o mouse no ícone: a barra de temperatura do ovo com a faixa humana (-30 a 150).

## 9. Co-op e save

- **Host:** calcula a cada 0,5 s a sensação, o estágio, a exaustão, o desmaio, os efeitos e o tempo da tocha. Recusa ações de quem está desmaiado. Aplica fome, sede e dano.
- **Dono:** recebe sensação (de 5 em 5), estágio, exaustão, segundos de desmaio e efeitos. Como o movimento é do cliente, é ele que trava o próprio comando ao receber o desmaio.
- **Todos:** veem a pose caída e a tocha acesa.
- **Save:** exaustão, desmaio restante (sair e voltar não escapa), efeitos, tempo da tocha. Valores limitados no load. Save antigo: tudo zero. Quem arrasta quem não é salvo. O relógio do dia é salvo no mundo (save antigo começa de manhã).
- **Morte:** zera tudo. O renascimento só sorteia lugares com sensação entre -30 e 150, e a proteção de renascimento também vale para a temperatura.
- **Servidor:** `temperature_severity` (1,0; 0 desliga) multiplica ambiente, fome, sede, dano e exaustão; limites, taxas, noite, duração do ciclo e tetos do abrigo num `.tres`, como `necessidades.tres`.

## 10. Recursos novos: obsidiana, cristal e vidro

Sem um recurso lá, o jogador só evita o vulcão e a montanha. Com eles, a temperatura vira o preço da viagem. `recursos.md` listava obsidiana como cortada; a resposta do autor substitui isso, e cristal deixa de estar fundido em `gem`.

| Recurso | Onde | Quem coleta | Para que serve |
|---|---|---|---|
| Obsidiana (`obsidian`) | Veios no vulcão, de 30 a 55 m do centro (dentro da zona quente); muitos | **Ankylosaurus** no golpe (`per_strength` 0,1, como o minério; Força 22 dá 2,2 por golpe). Jogador: picareta, 1 a cada 10 golpes | Flecha de obsidiana |
| Cristal (`crystal`) | Veios nas montanhas acima de 32 m (zona fria); poucos | **Ankylosaurus** (`per_strength` 0,06, 1,3 por golpe). Jogador: picareta, igual | Vidro |
| Minério (já existe) | Veios extras no vulcão e nas montanhas | como hoje | como hoje |
| Vidro (`glass`, refinado) | Forja: 2 cristal + 1 carvão vegetal | (não se coleta) | Frasco e lampião |

O Anky já é o coletor de metal e sílex: obsidiana e cristal são minerais, a função dele continua uma só. O Doedicurus (futuro) segue na pedra. O Anky não tem temperatura (dinos ficam fora desta spec), mas o dono montado sim, e desmaiado cai da sela: subir é decisão dos dois.

| Uso | Receita (provisória) | Onde | Efeito |
|---|---|---|---|
| Flecha de obsidiana (6) | 1 obsidiana + 1 madeira + 1 fibra | Bancada de carpinteiro | Dano 34, **não se recupera** (ferro: 26, recuperável; comum: 18). Ralo constante |
| Frasco (2) | 1 vidro | Forja | Poção dura o dobro. Gasto junto com a poção |
| Lampião | 2 vidro + 1 lingote de ferro | Mesa de ferreiro | Luz à noite; fonte `I = 40`, `R = 4`, queima madeira; ajuste fino de ninho |

A escolha entre flechas: obsidiana bate mais e se perde; ferro se recupera. Tudo dentro do steampunk leve. Quantidade de veios, renascimento (como as rochas, 480 s, longe de construção) e dano da flecha são para ajustar jogando.

## 11. Ordem de implementação

Blocos 194a a 194e não dependem de pergunta aberta.

| Bloco | Entrega | Aceite |
|---|---|---|
| 194a | `HeatRules`: fontes somadas e ambiente (zona, altitude, vulcão), só regra e testes | Fogueira a 1, 4 e 7 m dá 100, 50 e 0. Clareira 0; y = 49 m dá -81; a 20 m do vulcão dá 260 |
| 194b | Temperatura do jogador: estágios e ícone, sem efeitos | Fogueira a 1 m dá 100 no jogador. Sensação oscilando no limite não pisca. Cliente vê o estágio do host |
| 194c | Fome, sede e dano de frio | Gelando: 100 de vida em 200 s (erro de 2 s). Sede 100% a 0 em 1200 s com calor. Com `severity = 0` tudo volta ao normal. Morto e protegido não sofrem |
| 194d | Desmaio e avisos | 60 s superaquecido desmaia por 20 s; avisos em 50 e 75; a exaustão ao acordar segue a tabela 4.1. Desmaiado o host recusa ataque e uso; montado desce; sair e voltar mantém o tempo restante |
| 194e | Arrastar o desmaiado | Aliado a 2 m arrasta a 2 m/s sem correr, pular nem atacar; dano solta; dois não arrastam o mesmo; ninguém acorda antes dos 20 s; cliente arrasta cliente |
| 194f | Cura pela carne, fruta a 2% e cantil | Carne assada ou cozida cura 10% da Vida máxima em 5 s; duas seguidas não passam de 2%/s. Comer ferido com fome cheia funciona. Fruta silvestre dá 2% de sede. Efeito salvo volta no load |
| 194g | Escolha na panela, salada, caldo e poção | O jogador cozinha o prato escolhido mesmo cobrindo outros. Caldo substitui salada. Poção cura 75% em 15 s e substitui a da carne; carne sem fome durante a poção é recusada sem gastar. Poção apodrece entre 900 e 1800 s e 5x mais devagar na geladeira |
| 194h | Proteções nas roupas e roupas de couro | Proteção nunca passa de 0. Leve a 35 m do vulcão não superaquece. Couro completo no pico, de dia, não toma dano. Save antigo mantém as peças |
| 194i | Tocha | Soma 35 a 1 m, 0 a 3 m. Gasta uma a cada 300 s equipada. Exclui o escudo |
| 194j | Abrigo | Os valores da tabela 3.3. Porta aberta ou um lado sem parede = fora. Vale o pior material. Com 20 mil peças, 400 consultas sem mudança na grade gastam menos de 5 ms |
| 194k | Ciclo de dia e noite | Clareira à noite dá -40; transição sem salto; cliente vê a mesma hora; relógio salvo |
| 194l | Obsidiana, cristal, vidro, flecha, frasco e lampião | Cada recurso tem fonte, coletor (jogador e Anky) e ralo. Veios só nas áreas descritas. Flecha de obsidiana não se recupera |

Ovo: **191a** (calor somado e faixas) depois do 194a; **191b** (barrinhas); **191d** (ambiente no ovo) depois do 191a; **191c** (forja e panela como fontes, também para o jogador) depois do 191a; o abrigo do ovo entra no 194j, e a noite, no 194k. Ver `calor-do-ovo.md`.

Depois: mamute e bioma de frio; água e sombra (quando houver rios).

## 12. Só jogando

- As montanhas e o vulcão dão vontade de ir, ou a temperatura só atrapalha?
- 60 s até o desmaio dá tempo de reagir? 20 s parado é tenso ou só chato? Arrastar a 2 m/s ajuda ou é tarde demais?
- O calor no ninho do Rex é divertido ou irrita quem só queria cuidar do ovo?
- Noite de 8 min com fome 2x é motivo para acender fogo ou só incômodo?
- Fruta a 2% deixa o começo do jogo duro demais?
- Ícone sozinho basta para entender por que a sede disparou?

## 13. Perguntas ao autor

1. **Cura:** "2% por 5 s" é 2% **por segundo** durante 5 s (10% no total; recomendado e usado aqui) ou 2% no total ao longo de 5 s? O mesmo para a poção (75% ou 5% no total).
2. **Cantil:** com a fruta a 2%, o cantil pode deixar de pedir couro (2 madeira + 6 fibra)? Recomendo sim.
