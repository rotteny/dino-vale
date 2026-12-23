# Ovo selvagem e mãe irritada (Fase 3)

Spec da `SHIRO`, bloco 130. Cobre "Criação: ficou para depois" de `docs/regras-para-depois.md`. Números são propostas: a conta mostra que são coerentes, não que são divertidos.

Regras do autor que valem: a fêmea selvagem bota na natureza, **com o nível dela**; ovo fertilizado pode ser chocado; o ovo estraga.

## 1. O que sentir

Achar um ninho é oportunidade; pegar o ovo é risco. A escolha é entre três caminhos:

| Caminho | Custo | Nível do dino | Risco | Demora |
|---|---|---|---|---|
| Domar (existe) | comida ou ração, golpes ou dardos | selvagem L + até 50% (20 vira até 30; 30 até 45) | o da luta | doma |
| Roubar ovo (novo) | fogueira e mão para o filhote | L da mãe, sem bônus; vínculo 25 | a fuga | 300 s de choco + 1800 s crescendo |
| Criar (existe) | casal domado | herda dos pais, pode mutar | nenhum | 10 + 120 + 300 + 1800 s |

O ovo não domina a doma: nasce com menos nível e leva 35 min até ficar adulto. Também não vira fonte de recurso: ovo fértil não é comida nem ingrediente.

## 2. Ninho

### 2.1 Quando aparece

| Regra | Valor |
|---|---|
| Quem bota | fêmea selvagem adulta, viva, acordada, fora de briga, de espécie com `tameable = true` |
| Fértil | há macho selvagem adulto, vivo, da mesma espécie na zona dela. **Sem macho, não há ninho** (não existe ovo estéril) |
| Limite | **1 ninho por zona e espécie** (hoje 11; no máximo 11 ovos no mundo) |
| Recarga | 1200 s depois que o ninho some (ovo pego ou vencido); mundo novo ou save antigo sorteia de 0 a 1200 s |
| Checagem | a cada 10 s, só no host |
| Onde | ao lado da fêmea, em chão livre, a >= 50 m de fundação (mesma folga do renascimento) |
| Duração no ninho | 900 s; depois some sem aviso. **Não choca sozinho e não há filhote selvagem** |

O limite vale só para a natureza: ovos de dinos domados e bases continuam sem teto. O custo de desempenho é de 11 temporizadores, qualquer que seja o número de jogadores.

**Rex e Bronto ficam de fora** enquanto `tameable = false`: o ovo entregaria a doma deles antes da hora. Quando virarem domáveis, entram sem código novo.

**Frequência:** se todo ovo é pego na hora, 3 por hora por ninho; ignorado, um a cada 35 min (1,7 por hora). Recarga e duração ficam em `data/mapa/ninhos.tres`, para o servidor ajustar.

**Solitários:** Carno e Anky têm bando de 1. Só há ninho se a zona tiver outro bando com macho; caçar todos os machos para os ovos até a reposição.

### 2.2 O ovo do ninho

- Enquanto está no ninho, a mãe cuida: idade, choco e integridade parados.
- Genes: `DinoGenes.roll(nível da mãe)` na postura. Sexo, pontos e potencial sorteados; sem mutação (mutação é prêmio de quem cria). Não usa `breed()`, que puxaria o filhote acima da mãe.
- Ao pegar, vira o ovo comum do bloco 90, com idade 0, choco 0, integridade 100 e **dono = quem pegou**. Daí em diante valem as regras atuais.
- Filhote: igual ao de criação (bebê, barriga cheia, segue o dono, vínculo 25).
- Enquanto o ninho existe, a mãe passeia a até 10 m dele e o bando usa o ninho como centro.
- Morte ou nocaute da mãe não apaga o ninho.

## 3. Mãe irritada

Dispara quando um jogador pega um ovo de ninho. Reagem os selvagens adultos, acordados, da espécie, a até 30 m do ninho, e o bando deles a até 40 m (`Herd.ALERT_RANGE`). É o "apanhou" que já existe (`_react_to`), mirando em quem pegou.

| Espécie | Reação |
|---|---|
| Trike, Stego, Anky (herbívoro pacífico) | perseguem e batem, mesmo sem ter apanhado |
| Nychus, Carno | perseguem e batem |
| Parasaur, Citipati, Comp (`flees_when_attacked`) | dão o grito de alerta e fogem com o bando; o ovo sai de graça |

A raiva acaba no que vier primeiro: **60 s**, o jogador passar do **raio de guarda** (distância do ninho) ou o jogador morrer. Durante ela, os 60 s substituem o `calm_seconds` (10 s) e o raio de guarda substitui a coleira da espécie. Depois disso, o carnívoro volta a caçar normalmente.

Raio de guarda (`DinoSpecies.egg_guard_radius`): **40 m**; Carno (e o Rex, no futuro) **90 m**.

### 3.1 Dá para fugir?

Jogador: corre a 7 m/s por 6,7 s (vigor 100 / 15 por segundo, uns 47 m), depois anda a 4 m/s. Simulado com o perseguidor partindo 8 m atrás e alcançando a 2,5 m, sem relevo, obstáculos nem golpes.

| Perseguidor | m/s | Raio | A pé |
|---|---|---|---|
| Anky | 4,0 | 40 | escapa com folga |
| Stego | 5,0 | 40 | escapa (19 m de folga) |
| Trike | 6,0 | 40 | escapa (14 m) |
| Nychus (3) | 7,5 | 40 | escapa por pouco (5 m); começar mais perto é apanhar |
| Carno | 6,3 | 90 | **alcançado** a uns 64 m do ninho |

Saídas para o Carno: montaria mais rápida (Parasaur 8,5; Nychus 7,5), dardo de sono na mãe antes, ou matá-la. Morrer com o ovo deixa-o na sacolinha, envelhecendo.

## 4. Fêmea domada que bota longe da fogueira

**Basta como está.** No chão e no frio o ovo perde a integridade em 300 s, e desde o bloco 90 dá para pegar e levar ([E]); guardado, aguenta até 900 s de idade. Falta só o jogador saber: aviso no registro ao dono quando ela botar.

> "Seu {dino} botou um ovo. Pegue com [E] e ponha perto de uma fogueira." / "Your {dino} laid an egg. Pick it up with [E] and put it by a campfire."

## 5. Empurrar o ovo e levar à chocadeira

- **Empurrar: fica fora.** Não traz decisão que carregar não traga, e pede física, sincronização em rede e tratamento de parede, escada e relevo. Riscar do `regras-para-depois.md`.
- **Chocadeira:** levar é pelo inventário e pelo painel dela (blocos 126 e 127 de `chocadeira-citipati-racoes.md`). Nada novo aqui; o ovo selvagem entra como qualquer outro.

## 6. Blocos

Cada um com teste headless. Estado só muda no host.

| Bloco | Entrega | Critérios de aceite |
|---|---|---|
| **131** | Regras puras do ninho e `data/mapa/ninhos.tres` | Sem macho na zona: nada; com macho e recarga zerada: 1 ninho; nunca 2 da mesma zona e espécie; fêmea filhote, dormindo ou brigando não bota; `tameable = false` não bota; nível do ovo = nível da mãe (1000 sorteios, sem mutação) |
| **132** | Ninho no mundo, save e rede | Aparece ao lado da fêmea e nunca a menos de 50 m de fundação; some aos 900 s; recarga de 1200 s começa aí; mãe fica a até 10 m; save e load mantêm ninhos e recargas (save antigo carrega sem ninho); cliente vê o ninho; genes e potencial não vão pela rede; mundo de teste tem um ninho pronto |
| **133** | Pegar o ovo do ninho | [E] leva ao inventário com idade 0 e integridade 100; dono = quem pegou; dois pedidos ao mesmo tempo dão um só ovo; coberto por parede o host recusa; choca e nasce com vínculo 25 |
| **134** | Mãe irritada | Trike a 20 m persegue quem pegou; a 35 m sem bando ignora; Parasaur grita e foge; termina em 60 s, a 40 m do ninho (Carno 90) ou na morte do ladrão; mãe dormindo não reage; domado não entra; outro jogador não vira alvo; a tabela 3.1 se confirma |
| **135** | Aviso de postura da fêmea domada | Só o dono recebe, uma vez por ovo, nos dois idiomas; ovo de ninho selvagem não avisa |

## 7. O que só jogando responde

- 1200 s de recarga faz o ninho parecer achado ou rotina?
- Dá para notar o ninho no mato sem marcador na tela?
- A fuga do Nychus (5 m de folga) é tensa ou injusta no relevo real?
- Ovo de Parasaur, Citipati e Comp sem risco incomoda? (Domá-los já é barato.)
- O ovo de Anky ou Stego ficou fácil demais, já que são lentos?

## Perguntas para o autor

1. **Rex e Bronto sem ninho** até a doma deles entrar? *Recomendo: sim; o ovo furaria o momento planejado.*
2. **Sem macho, nada de ninho** (em vez de um ovo estéril que só serve de comida)? *Recomendo: sim; ovo como comida pede item e receita próprios, que ficam para depois.*
3. **Ovo esquecido no ninho some**, sem filhote selvagem? *Recomendo: sim; filhote selvagem exige crescimento, IA e população próprios e quase não se veria.*
