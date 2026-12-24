# Temperatura do jogador

Spec da `SHIRO`, bloco 194. Regra do autor (2026-12-24). Usa o mesmo calor somado de `calor-do-ovo.md` (bloco 191). Todos os números são **provisórios**: a conta mostra coerência, não diversão.

## 1. Regra do autor (transcrita)

"O ser humano tem uma faixa de temperatura ideal. Muito quente: sente calor, começa a ficar superaquecido, sentindo mais sede. Frutas dão pequena recuperação de sede, bem pouco. Roupas leves vão ajudar a reduzir um pouco o calor. Próximo de muitas fontes de calor um humano começa a sentir os efeitos. Comidas especiais ajudam a superar esse calor, mas o ideal é se afastar para lugares mais frescos; corre o risco de desmaiar por um pequeno período, 20 s. Já o frio é o contrário: humanos podem começar a sentir mais fome; o frio pode matar, dá dano aos poucos quando muito alto. Roupas de frio, comidas especiais e fontes de calor podem ajudar a superar. Tocha de mão serve como fonte de pouco calor. Montar num mamute [jura] proteção do calor. Comer carne cozida ou assada dá uma pequena cura. Poção de cura pode ser fabricada na panela, mas estraga com o tempo."

**O que sentir:** o lugar pede preparo. Subir a montanha ou entrar no vulcão é uma decisão (roupa, comida, tocha ou voltar), e o ninho do Rex é quente para quem cuida dele.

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
sensação = ambiente(ponto) + fontes(ponto) - proteções
```

Unidade: a mesma "unidade de calor" do ovo. `0` é o dia ameno da clareira.

- **Fontes:** `I x limitar((R - d) / (R - 1), 0, 1)`, somadas, sem bloqueio por parede. Uma única função (`HeatRules.sources_at`) serve ovo e jogador: fogueira `I = 100`, `R = 7` vale igual para os dois; forja e panela, quando entrarem para o ovo, entram para o jogador junto. A medida no jogador é no centro do corpo.
- **Ambiente** vale só para o jogador neste bloco. O ovo continua só com fontes (pergunta 3).

### 3.1 Ambiente

```
v = limitar((135 - distância_horizontal_ao_vulcão) / 110, 0, 1)
ambiente = zona + 260 x v - min(140, 3 x max(0, y - 22)) x (1 - v)
```

| Parcela | Valor | Conta |
|---|---|---|
| Zona (`ZoneData.ambient_heat`) | 0 em todas hoje | gancho para neve e deserto |
| Altitude | -3 por metro acima de 22 m, teto -140 | morros (até uns 20 m) ficam amenos; "com frio" acima de 32 m, "gelando" acima de 49 m |
| Vulcão | até +260, anula o frio da altitude | "com calor" a menos de 61 m do centro (sem roupa: 71 m), "superaquecido" a menos de 42 m |
| Noite (futuro) | -40 | só quando houver ciclo dia e noite |
| Água (futuro) | -60 dentro dela | só quando houver água |

Pontos calculados (sem a irregularidade de 7% do relevo): centros das zonas jogáveis 0, exceto a mata do Carnotauro (+29) e a serra (-16). Picos: -54 a -72, e -120 no mais alto (62 m).

No mapa atual, **frio só existe no alto das montanhas e calor natural só no vulcão**. Se as montanhas não forem escaláveis na prática, o frio quase não aparece (testar no editor).

### 3.2 Fontes perto

| Situação | Sensação (ambiente 0) | Estágio sem roupa |
|---|---|---|
| 1 fogueira a 1 m | 100 | ideal |
| 2 fogueiras a 2,5 m | 150 | ideal (limite) |
| 2 fogueiras a 1 m | 200 | com calor |
| 3 fogueiras a 2,5 m (ninho do Rex) | 225 | superaquecido |
| 3 fogueiras a 1 m | 300 | superaquecido |

Uma fogueira nunca causa calor. "Muitas fontes perto" causa.

### 3.3 Abrigo

Teto acima da cabeça (mesma detecção do `RoofCutaway`): o **frio** do ambiente vale a metade. O calor do vulcão vem do chão e as fontes não mudam. Paredes sozinhas não contam: uma regra só, fácil de entender. Não há sombra enquanto não houver sol que esquente.

## 4. Faixa e estágios

| Estágio | Entra quando | Efeito novo | Mantém |
|---|---|---|---|
| Gelando | abaixo de -80 | dano 0,5 de vida/s | fome 2x |
| Com frio | -80 a -30 | fome 2x | |
| Ideal | -30 a 150 | nenhum | |
| Com calor | 150 a 220 | sede 2x | |
| Superaquecido | acima de 220 | exaustão sobe até o desmaio | sede 2x |

- Para trocar de estágio, a sensação precisa passar o limite por 5 unidades e ficar 3 s (evita piscar).
- **Fome 2x:** cheio a zero em 30 min (de 80, 24 min). **Sede 2x:** 20 min (de 80, 16 min). Uma hora com calor gasta 300 de sede: 12 goles ou 38 frutas.
- **Frio mata:** 100 de vida em 200 s. A 7 m/s, sair da zona gelada leva menos de 1 min. O dano ignora roupa e escudo; a morte diz "morreu de frio".

### 4.1 Desmaio

- **Exaustão** de 0 a 100, sem sorteio: superaquecido sobe 100 em 60 s; entre 150 e 220 desce 100 em 60 s; abaixo de 150 desce 100 em 30 s. O "risco" é o jogador que insiste (pergunta 4).
- Em 100: desmaia por **20 s** e a exaustão zera. Ao acordar tem 60 s para sair antes do próximo.
- Desmaiado: cai, não anda, não ataca, não bloqueia, não usa item nem interface; é desmontado; dinos podem atacá-lo e o dano vale normalmente; o bate-papo continua. O desmaio em si não dá dano.
- **Co-op:** um aliado com água no cantil aperta [E] e gasta 1 gole para acordá-lo na hora (pergunta 5).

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
- Couro: o "gelando" exigiria -160, abaixo do teto de -140. Só sente frio acima de 59 m. No ninho do Rex o couro atrapalha.
- Escolha: proteção contra golpe (ferro) piora o calor e não protege do frio.

`recursos.md` já registra roupa de frio "básica = pelagem + couro; leve = penas + couro". Pelagem e penas não existem, por isso o couro entra como primeiro degrau (pergunta 6). Quando a pelagem existir: conjunto de 120.

### 5.2 Comidas especiais (panela)

| Prato | Receita (+ 1 madeira) | Fome | Sede | Efeito (300 s) | Época de estrago |
|---|---|---|---|---|---|
| Salada fresca | 2 laranja + 1 nabo + 1 gole | 20 | 25 | 60 contra calor | 1200 s |
| Caldo quente | 1 carne crua + 2 batata + 1 gole | 40 | 10 | 60 contra frio; cura 15 em 15 s | 1200 s |

- **Um efeito de cada tipo por vez.** Tipos: *temperatura* (fresco ou quente; um substitui o outro) e *cura*.
- A panela precisa ganhar **escolha de receita**: hoje pega a primeira que o inventário cobre, e com mais pratos o jogador não controlaria o que sai.
- No vulcão: leve + salada = 85 de proteção; 260 - 85 = 175. Fica com calor, sem desmaio. No pico: caldo sem roupa = -60, só fome.

### 5.3 Tocha de mão

- Receita à mão: 1 madeira + 2 fibra. Vai no slot da **mão esquerda**: ou tocha, ou escudo.
- É fonte de calor `I = 35`, `R = 3` m, presa a quem segura. Vale para quem segura, para quem está ao lado e para ovos, pelo mesmo modelo. Sozinha só alcança o mínimo do dodô (30), e exigiria ficar 300 s parado.
- Queima 300 s equipada; ao acabar, o host gasta a próxima do inventário. Guardada, não queima e o resto é mantido (um contador por jogador, sem durabilidade por item).
- Conta: no pico (-120), tocha leva a -85 (ainda gelando); tocha + casaco leva a -45 (só fome).

### 5.4 Mamute

Não existe. Proposta, **depois**, em spec própria de espécie: campo `rider_cold_protection = 80` em `DinoSpecies`, valendo só montado. É lanoso, então recomendo proteger do **frio** (pergunta 1).

## 6. Fruta e carne

- **Fruta:** manter o que há (8 frutas silvestres, 15 laranja). 8 é um terço de gole e 192 s de sede: já é "bem pouco" (pergunta 7).
- **Carne assada:** cura **10 de vida em 10 s** (1/s). Carne crua e podre não curam. Comer de novo renova, não soma.
- Comer com fome >= 95 hoje é recusado. Passa a ser permitido quando o item cura e a vida não está cheia.
- Custo: 100 de vida = 10 carnes (cada uma assa em 15 s, ou seja 150 s de fogueira). 1/s não vence uma luta, só recupera depois dela.

## 7. Poção de cura

| Campo | Valor |
|---|---|
| Receita (panela) | 4 fruta lilás + 1 laranja + 1 gole + 1 madeira |
| Cura | 50 de vida em 10 s (5/s) |
| Peso | 0,4 kg |
| Estrago | época de 900 s: cada uma dura de 15 a 30 min; na geladeira, de 75 a 150 min |
| Vira | `food_rotten` |

- Não mata fome nem sede. Usa-se pela barra rápida, mesmo com fome cheia.
- Tipo *cura*: substitui a cura da comida. Uma cura mais fraca é recusada enquanto a poção age (não gasta o item).
- Vale a mais que a carne (5x mais rápida) e cobra laranja (horta), água e validade: não dá para estocar.
- A planta venenosa (`herb`) não entra, para não confundir.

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
- **Save:** exaustão, desmaio restante (sair e voltar não escapa), efeitos, tempo da tocha. Valores limitados no load. Save antigo: tudo zero.
- **Morte:** zera tudo. O renascimento só sorteia lugares com sensação entre -30 e 150, e a proteção de renascimento também vale para a temperatura.
- **Servidor:** `temperature_severity` (1,0; 0 desliga) multiplica ambiente, fome, sede, dano e exaustão; limites e taxas num `.tres`, como `necessidades.tres`.

## 10. Ordem de implementação

Depende do **191a** (calor somado).

| Bloco | Entrega | Aceite |
|---|---|---|
| 194a | `HeatRules` comum, ambiente, estágios, ícone, sem efeitos | Fogueira a 1 m dá 100 para ovo e jogador. Clareira 0; y = 49 m dá -81; a 20 m do vulcão dá 260. Teto corta à metade só o frio. Sensação oscilando no limite não pisca. Cliente vê o estágio do host |
| 194b | Fome, sede e dano de frio | Gelando: 100 de vida em 200 s (erro de 2 s). Sede 100 a 0 em 1200 s com calor. Com `severity = 0` tudo volta ao normal. Morto e protegido não sofrem |
| 194c | Desmaio e avisos | 60 s superaquecido desmaia por 20 s; avisos em 50 e 75. Desmaiado o host recusa ataque e uso; montado desce; sair e voltar mantém o tempo restante |
| 194d | Proteções nas roupas e roupas de couro | Proteção nunca passa de 0. Leve a 35 m do vulcão não superaquece. Couro completo no pico não toma dano. Save antigo mantém as peças |
| 194e | Efeitos temporários e cura da carne | Carne assada cura 10 em 10 s; duas seguidas não passam de 1/s. Comer ferido com fome cheia funciona. Efeito salvo volta no load |
| 194f | Escolha na panela, salada, caldo e poção | O jogador cozinha o prato escolhido mesmo cobrindo outros. Caldo substitui salada. Poção cura 50, apodrece entre 900 e 1800 s e 5x mais devagar na geladeira |
| 194g | Tocha | Soma 35 a 1 m, 0 a 3 m. Gasta uma a cada 300 s equipada. Exclui o escudo |
| depois | Mamute (spec própria) | Montado protege 80; desmontado, nada |

## 11. Só jogando

- As montanhas dão vontade de subir, ou o frio só atrapalha?
- 60 s até o desmaio dá tempo de reagir? 20 s parado é tenso ou só chato?
- O calor no ninho do Rex é divertido ou irrita quem só queria cuidar do ovo?
- Fome e sede 2x são percebidas sem virar manutenção constante?
- Ícone sozinho basta para entender por que a sede disparou?

## 12. Perguntas ao autor

1. "Montar num mamute jura proteção do calor": protege do **calor** ou do **frio**? Recomendo frio (é lanoso).
2. O mamute entra agora como espécie nova? Recomendo depois, em spec própria (modelo, sela, doma, região fria, pelagem).
3. O ambiente (altitude, vulcão) também esquenta ou esfria **ovos**? Recomendo depois: mudaria as faixas do bloco 191.
4. Desmaio garantido após 60 s superaquecido, como proposto, ou sorteio de chance?
5. Aliado pode acordar o desmaiado com 1 gole de água?
6. Couro como primeira roupa de frio, deixando pelagem e penas para quando existirem?
7. Fruta: manter 8 (laranja 15) ou reduzir para 5?
8. "Carne cozida ou assada": basta a assada (fogueira) e o caldo (panela) curarem?
9. Criar ciclo dia e noite (e água) entra nos planos? Sem ele não há noite fria nem sombra.
10. Há algo no vulcão ou no alto das montanhas que valha a viagem? Sem um recurso lá, o jogador só evita o lugar e a temperatura vira enfeite.
