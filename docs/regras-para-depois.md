# Regras de design para depois

Regras ditas pelo autor que ainda não foram implementadas nem passadas para o GDD.
O GDD continua sendo a fonte da verdade: quando uma regra for para lá, ela sai daqui.

## Acasalamento

**Regras do autor (2026-12-20)**

- Todo dino tem sexo, e só macho com fêmea acasalam. (O sexo já existe em `DinoGenes`.)
- Um macho pode acasalar com várias fêmeas.

## Ovos

**Regras do autor (2026-12-20)**

- Uma fêmea selvagem pode botar um ovo na natureza, com o nível dela.
- Se o ovo for fertilizado, o jogador pode chocá-lo.
- O ovo estraga com o tempo. Se for chocado antes disso, nasce um filhote.
- Para chocar, o ovo precisa estar na temperatura ideal, que é diferente em cada espécie.
- A temperatura vem do ambiente e é ajustada com fontes de calor.
- A chocadeira é a forma mais moderna de chocar um ovo.
- Alguns dinos ajustam a temperatura ao redor e ajudam a chocar.

**Sugestões do Claude, ainda não aprovadas**

- O ovo é fértil se houver um macho adulto da espécie por perto; sem macho, só serve de comida. (Nos ninhos selvagens, sem macho não há ninho; ovo como comida fica para depois.)
- ~~Pegar o ovo irrita a mãe e os dinos da espécie por perto.~~ Feito (bloco 134).
- Mostrar só "frio", "ideal" ou "quente". Fora do ideal, o ovo perde vida aos poucos.
- A chocadeira é mais rápida, mas gasta energia. O dino choca sem gastar, e o filhote nasce com mais vínculo (máquina não substitui dino).
- Citipati como espécie que choca ovos.
- Tempos iniciais: 5 minutos para chocar, 15 para o ovo estragar.

## Filhotes

**Regras do autor (2026-12-20)**

- O filhote não come do cocho (o comedouro do GDD) até virar adolescente.
- Até lá, precisa de um dino capaz de cuidar de filhotes ou de comida adequada no próprio inventário.
- Herbívoros comem frutas, carnívoros comem carne, e onívoros, se houver, comem qualquer coisa.
- Insetos costumam comer carne estragada.

**Sugestões do Claude, ainda não aprovadas**

- Só carne, ovos e rações estragam; a carne estragada vira comida de inseto.
- Maiasaura como espécie que cuida de filhotes.
- Tempos iniciais: 10 minutos até adolescente, 30 até adulto.

## Doma

**Regra do autor (2026-12-20)**

- Algum tipo de catalisador de doma influencia a eficiência.

**Sugestão do Claude, ainda não aprovada**

- Um calmante de ervas, feito na cozinha, que reduz a perda de eficiência.

## Água e afogamento

**Regra do autor (2026-12-20)**

- Se um dino que não é aquático dormir na água, o oxigênio dele começa a cair, e ele pode morrer afogado.

Depende de existir água no mapa.

## Chefes

**Regras do autor (2026-12-20)**

- A vida do chefe aumenta conforme o número de jogadores.
- O desafio mínimo de um chefe é pensado para 1 jogador com pelo menos 10 dinos, estratégia bem montada e equipamentos fortes.
- Na arena entram no máximo 20 dinos no total, independente do número de jogadores.
- Na arena entram no máximo 5 jogadores.

**Sugestões do Claude, ainda não aprovadas**

- Contar os jogadores que estão na arena no momento da invocação, e não os conectados ao servidor. O valor fica fixo até o fim da luta.
- Cada jogador a mais soma pouca vida (por exemplo, +15%; com 5 jogadores, +60%). Como o limite de 20 dinos é do grupo todo, a força do grupo quase não cresce com mais jogadores.
- Aumentar só a vida. Com mais dano, os dinos morreriam mais, e a morte é permanente.
- Com mais de um jogador, o grupo combina quem leva quais dinos; o altar mostra a contagem (por exemplo, 14/20) antes da invocação.

## Já no jogo, mas ainda fora do GDD

Níveis de 1 a 30, pontos sorteados, eficiência da doma, sexo e carnívoros que caçam outros dinos, inclusive os que estão sendo domados. Dino só foge com torpor alto, e o golpe dos dinos é em área. Detalhes em `decisoes.md`.

## Rações e panela (para depois)

- ~~A ração melhora o vínculo inicial (GDD).~~ Feito (bloco 123, `ItemData.ration_bond`). Falta o vínculo subir com a convivência; hoje só vem da doma e do nascimento (50 se o Citipati chocou).
- ~~Estrago de ração.~~ Feito (bloco 122): 40 a 80 min na mochila. O ovo fértil já tem regra própria e o ovo de Comp não estraga.
- Descoberta de receitas por combinação de ingredientes.
- Receitas liberadas por nível.
- Dietas onívora, de peixe e de inseto (hoje só herbívora e carnívora).

## Criação: ficou para depois (parte 1 feita em 2026-12-20)

- ~~**Citipati que choca os ovos:**~~ Feito (bloco 125, `docs/decisoes.md`). Falta a **chocadeira** (steampunk, gasta combustível, mais rápida; blocos 126 e 127, decidir depois de jogar o 125).
- ~~**Carregar o ovo:** pegar e levar até a fogueira.~~ Feito (bloco 90). Falta: levar até a chocadeira. Empurrar o ovo ficou fora (`docs/specs/ovo-selvagem.md`, seção 5). Pegar ovo de ninho selvagem já irrita a mãe (bloco 134).
- ~~**Temperatura por espécie:** faixa própria, com perda de integridade também no calor demais.~~ Feita (bloco 90; números em `docs/decisoes.md`).
- ~~**Ovo selvagem e mãe irritada:** a fêmea selvagem botar na natureza, o ovo ser fértil se houver macho por perto, e a mãe e a espécie reagirem a quem pega.~~ Feito (blocos 131 a 134). Falta: ninho de Rex e Bronto (entra sozinho quando ficarem domáveis) e ovo como comida.
- **Fator 0,8 de herança:** se a criação ficar forte demais, passar a herdar `0,8 * valor` dos pais (o nível dos filhotes ficaria abaixo dos pais e exigiria mais gerações).
- ~~**Fêmea que bota longe da fogueira.**~~ Feito (bloco 135): o dono recebe no registro um aviso dizendo se o ovo caiu no frio, no calor ou perto demais do fogo. O ovo continua caindo ao lado dela.
- **Acasalar com dono diferente** (emprestado) e botão de controle para a ação de acasalar.
- ~~**Parte 2:** estágios BABY/JUVENILE/ADULT, escala crescente, restrições por estágio e alimentar o filhote na mão.~~ Feita (conferido em 2026-12-22).

## Criação: ideias para depois do filhote

**Sugestões do Claude, ainda não aprovadas**

- Cuidador automático: um Maiasaura domado e em ordem de trabalho alimentaria os filhotes por perto, no lugar do dono (o filhote ainda não come do comedouro).
- Ração de criação: uma ração especial que acelera o crescimento do filhote (por exemplo, o tempo corre 1,5x enquanto ele está alimentado com ela).
- Berçário e conforto: um posto ou área de conforto que reduza a fome do filhote ou acelere o crescimento.

## Inventário: ficou para depois (kits e layout RPG feitos em 2026-12-20)

- **Barra rápida com dardos e comida:** feito (bloco 117). A tecla da comida come na hora; a da flecha (a de sono é o antigo dardo) a escolhe e põe o arco na mão.
- **Desmontar construção:** pegar a construção de volta devolvendo o kit (e talvez uma perda de material).
- **Arrastar e soltar entre slots:** reorganizar a grade e, no co-op, passar um kit para outro jogador. Hoje a ordem dos slots segue o catálogo.
- **Ações "Comer" e "Largar":** feito (bloco 142). "Comer" já existia; "Largar" e "Largar 1" ficam no detalhe e no menu do clique direito. Falta escolher uma quantidade livre.
- **Ícones com arte própria:** feito (bloco 89). Os PNGs de `assets/ui/icons/items/` saem de `tools/icons/build_icons.gd`; item novo precisa de um `_icon_<id>` lá, senão usa a malha renderizada.
- **Pesos dos kits:** os valores (3/4/5/6/8 kg) são provisórios, para balancear.

## Dano em construção: ficou para depois (bloco 109, 2026-12-22)

- **Flecha e ferramenta em construção:** jogador não fere peça.
- ~~**Escada e teto** não são golpeados.~~ Feito no bloco 137.
- ~~O aviso de base atacada não diz onde nem qual peça.~~ Feito no bloco 137.
- ~~**Som próprio** de madeira/pedra quebrando.~~ Feito no bloco 138 (palha, madeira e pedra; falta o autor ouvir e ajustar). Continuam sem som próprio o móvel que quebra junto com o piso e o desmonte pelo jogador.
- **Reparo (bloco 112):** não há reparo por dino nem em área. ~~Melhorar o material durante o combate devolve a vida cheia (contorna os 10 s).~~ Feito no bloco 116.
- ~~**Cobertura (bloco 112):** coletar, esfolar carcaça e coleta do dino ainda alcançam através de parede. O dino que não fere a peça continua tentando golpear o alvo coberto, sem contornar.~~ Feito no bloco 116.
- ~~**Cobertura (bloco 116):** a colheita autônoma do Parasaurolophus e pegar item solto no chão ainda não olham a parede.~~ Feito no bloco 120.
- ~~**Desmontar sob ataque (bloco 116):** desmontar peça recém-ferida e instalar outra contornava o bloqueio.~~ Feito no bloco 120.
- **Dino de cauda em vão estreito** (ex.: Anky) pode ficar girando sem acertar o alvo do outro lado.

## Progressão por estações: ficou para depois (bancada rústica e ferramentas feitas em 2026-12-20)

- **Tiers seguintes:** bancada de carpinteiro (depende da serraria), forno, forja e mesa de ferreiro (dependem de minério do Ankylosaurus) e, depois, vapor.
- **Parte 2 da progressão:** feita (arco, flechas, flecha de sono, saco de dormir).
- **Arco composto e besta:** a besta (mecânica, sem pólvora) usa as mesmas flechas, incluindo a de sono: basta uma arma com `accepts_ammo = &"arrow"`. Não entra ainda.
- **Flecha reforçada:** cortada no bloco 144 (a flecha de ferro já é ela).
- **Saco de dormir:** conforto e sono com o ciclo dia/noite (hoje só define o ponto de renascimento); soltar um saco cujo dono nunca volta.
- **Durabilidade e ferramentas melhores:** fechadas no bloco 144: sem durabilidade (plano B em `docs/specs/ferramentas-durabilidade.md`) e nenhum tier acima do ferro (quebraria a coleta 5x dos dinos, protegida por `tests/gather_ratio_check.gd`).
- **Arco montado:** feito (blocos 145 e 146). Falta jogar: se 1,5 s parece lento e se o Parasauro vira torre móvel (se ficar fácil, recarga 2,0 s).
- **Galhos extras ao golpear árvore:** fechado no bloco 150, sem mudança: galho e madeira são o mesmo item (`wood`), que o machado e os dinos já tiram da árvore.
- **Energia a vapor da geladeira:** hoje a geladeira funciona sem combustível; quando o vapor entrar (gerador fixo na base), ela deve depender dele.
- **Barra rápida com comida:** feito (junto da fome; conferido no bloco 117).
- **Atribuir pelo controle:** feito (bloco 149): na mochila, LB/RB escolhem o espaço e X põe ou tira o item.
- **A e B do controle nos menus:** `ui_accept` e `ui_cancel` não têm botão de controle no Input Map (achado no bloco 149): o controle anda pelo foco, mas A não aperta botão e B não fecha a mochila (fecha com Voltar/Select). Para corrigir, no editor: Projeto > Configurações > Mapa de Entrada > mostrar ações embutidas, e adicionar A em `ui_accept` e B em `ui_cancel` (conferir o pulo ao fechar).
- **Therizinosaurus coletor de palha e fibra:** em escala (função principal única), junta palha e fibra dos arbustos e das árvores, como o Triceratops faz com a madeira.
- **Construções de palha** (próximo bloco): paredes e telhados de palha para a era 1, usando a palha que agora existe no jogo.

## Sobras do bloco 128 (comportamento)

- **Placas do Stego:** conferir no jogo se o dorso sem as placas sob a sela ficou bom (só medido sem render). Alternativa, se ficar pelado: encolher as placas em vez de escondê-las, ou uma sela que passe por cima.
- **Curiosos sem bando** (ou de bandos diferentes) ainda entram no ataque cada um no seu tempo.
