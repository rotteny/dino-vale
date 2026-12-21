# Recursos, refinados e cadeias de produção

Proposta da `SHIRO` (v2, 2026-12-20), ainda não aprovada. O GDD tem precedência. Referência de mecânica: jogos de sobrevivência do gênero. Aqui entendemos como funcionam e refazemos simplificado: mesma diversidade, menos itens, nomes e números próprios. Sem elemento, tek ou mods.

Legenda: **[existe]** já está no jogo, **[novo]** a criar. Eras: 1 palha e madeira, 2 madeira, 3 pedra, 4 pedra reforçada (ossos e metal rústico), 5 vapor. Valores marcados (P) são proposta a testar jogando.

## 0. Regras que valem para tudo

1. **A ferramenta escolhe QUAL recurso sai.** Mão pega o que está solto; machado rende madeira de árvore e sílex de rocha (P: o par machado/sílex é leitura nossa); picareta rende pedra de rocha e metal de veio. Trocar de ferramenta é trocar de recurso, não de quantidade.
2. **Jogador coleta pouco, dino coleta muito.** Machado e picareta rendem 1 unidade a cada 10 golpes. O dino da função rende pelo menos 3x a taxa do jogador (alvo 4 a 5x), sem gastar vigor nem atenção. Conta: com 1 golpe por segundo (P: conferir o ritmo real em `melee_attack.gd`), o jogador faz 6/min; o dino deve fazer 18 a 30/min. Se o dino ficar abaixo de 3x, domar não compensa.
3. **Poucos coletores universais, um por grupo:** fibra = Therizinosaurus (sozinho) e Parasaurolophus (montado); metal e sílex = Ankylosaurus; pedra = Doedicurus; madeira = Stegosaurus; palha = Triceratops; carcaça = todo carnívoro; margem e mar = Baryonyx. **Todo golpe de dino domado que acerta o recurso dele coleta**, montado ou não; nenhum sai para coletar sozinho, só os especiais (ver `docs/specs/coleta-no-golpe.md`).
4. **Produção passiva, sem matar:** esterco (todo dino), pena (muda de dino emplumado), mel (colmeia). Ver seção 3.
5. **Raros caem por acaso da coleta comum** (chance por coleta, (P) 5 a 20%): seiva do machado em árvore, gema da picareta, carvão mineral no veio fundo.
6. **Refinos curtos, 2:1 ou 1:2.** Estação melhor faz o mesmo refino mais rápido (seção 2).
7. **Função secundária é permitida pelo GDD** ("uma principal e uma secundária"): usada em palha (Triceratops), esterco (todos) e peso (dinos de carga).

## 1. Recursos brutos (25 ids; 26 com cobre separado)

Existem 8 (`fiber`, `herb`, 3 frutas, `meat`, `compy_egg`, `stone`, `wood`); 16 são novos.

| id | Nome | Fonte | Dino em escala | Era | Usos |
|---|---|---|---|---|---|
| `fiber` | Fibra | Mão, arbustos [existe] | Therizinosaurus, Parasaurolophus | 1 | Corda, kits, rações |
| `thatch` | Palha | Grama alta, à mão [novo]; árvore só para o Triceratops | Triceratops | 1 | Construção rústica, cama, isolar ovo |
| `wood` | Madeira | Galho do chão na mão, machado em árvore (1 a cada 10 golpes) [existe] | Stegosaurus | 1 | Ferramentas, kits, lenha, tábua, construção, carvão vegetal |
| `stone` | Pedra | Mão em pedra solta; picareta em rocha, 1 a cada 10 golpes [existe] | Doedicurus | 3 | Construção, forno, panela |
| `flint` | Sílex | Machado em rocha (P) [novo] | Ankylosaurus | 1 | Faca, ponta, faísca |
| `ore` | Minério | Veio de rocha (montanha), picareta de pedra [novo] | Ankylosaurus | 4 | Lingote (`ore_iron`; `ore_copper` na era 5) |
| `clay` | Argila | Margem de rio e lago [novo] | Baryonyx | 3 | Tijolo, vidro, potes |
| `sand_salt` | Areia e sal | Praia e salina [novo] | Baryonyx | 4 | Vidro, conserva, argamassa |
| `sap` | Seiva | Raro do machado em árvore resinosa [novo] | Therizinosaurus | 2 | Cola, óleo de lampião, argamassa |
| `herb` | Erva | Mão [existe] | Therizinosaurus | 1 | Sonífero, calmante, rações |
| `red_berry`, `lilac_berry`, `yellow_berry` | Frutas | Arbustos [existe] | Therizinosaurus | 1 | Doma, rações |
| `grain` | Grão | Roça adubada [novo] | Therizinosaurus | 2 | Farinha, ração |
| `honey` | Mel | Colmeia silvestre, mão com fumaça [novo] | Compsognathus (acha colmeias) | 2 | Doma (catalisador), conservante |
| `meat` | Carne | Caça [existe] | Deinonychus | 1 | Ração, assado, isca |
| `hide` | Couro (sem pelo) | Carcaça de dino e réptil [novo] (provisório, ver seção 6) | Deinonychus | 2 | Corda grossa, mochila, sela, roupa (camada externa) |
| `fur` | Pelagem | Carcaça de mamífero de clima frio (mamute-lanoso, rinoceronte-lanoso, Megaloceros) [novo] | Deinonychus | 4 | Roupa de frio |
| `shell` | Casco e quitina | Insetos, animais com exoesqueleto e tartarugas [novo] | Baryonyx (margem) | 3 | Armadura, argamassa |
| `bone` | Osso | Carcaça [novo] (provisório) | Deinonychus | 3 | Reforço da era 4, farinha |
| `fat` | Gordura | Carcaça [novo] (provisório) | Deinonychus | 2 | Lampião, sabão, curtir |
| `feather` | Pena | Muda de dino emplumado, passiva [novo] | Parasaurolophus, Pteranodon | 2 | Flecha, cama, roupa de frio leve |
| `compy_egg` | Ovo | Posto de ovos [existe] | Compsognathus | 1 | Ração, chocar |
| `manure` | Esterco | Todo dino, inclusive selvagem [novo] | Qualquer; Phiomia dedicado (futuro) | 2 | Composteira, adubo |
| `coal` | Carvão mineral | Raro da picareta em veio fundo [novo] | Ankylosaurus | 5 | Forja e caldeira |
| `gem` | Gema | Marisco à mão; raro da picareta em geodo [novo] | Baryonyx (mergulho) | 5 | Lente do lampião, conforto |

Ferramenta por recurso: mão = madeira (galho do chão), fibra, fruta, erva, pedra solta, mel, pena do chão. Mão também = palha da grama alta. Machado = madeira (raro: seiva), sílex na rocha (P). Picareta = pedra, minério e carvão no veio, gema no geodo.

## 2. Refinados (14 ids) e estações

Progressão de criação (decisão do autor): **mão -> bancada rústica -> bancada de carpinteiro -> forno -> forja -> mesa de ferreiro -> vapor.** Cada estação abre refinos novos e acelera os anteriores (estação melhor = metade do tempo, (P)).

| Estação | Refinos que abre | Ferramentas e construção |
|---|---|---|
| Mão | `rope` (3 fibra, lento) | Ferramenta de madeira e pedra, kits rústicos |
| Bancada rústica [existe, bloco 16] | `plank` (1 madeira -> 1 tábua, 20 s), `rope` rápido | Machado (a picareta sai na mão desde 2026-12-21), construção da era 2, **sela de Trike nível 1 (bloco 24: 10 madeira, 8 fibra, 8 palha, 4 pedra; 10% de proteção)** |
| Bancada de carpinteiro [novo] | `plank` 1 -> 2 (10 s), `tanned_hide` (couro + gordura, 3 min de espera) | Móveis, melhoria da sela (nível 2, 20%), bolsa de carga |
| Forno de barro [novo] | `brick` (2 argila -> 1), `glass` (areia + carvão vegetal), `charcoal` (2 madeira -> 1), `preserved_meat` (carne + sal) | Construção da era 3, chaminé |
| Forja [novo, fixa] | `iron_ingot`, `copper_ingot` (2 minério + 1 carvão -> 1 lingote, 20 s) | Era 4, ferro rústico |
| Mesa de ferreiro [novo] | Ferramenta e peça de ferro, `mortar` (pedra moída + seiva + sal) | Machado e picareta de ferro, reforço |
| Vapor [novo, era 5] | Lingote em 5 s, `oil` (gordura ou seiva), `flour` por moinho | Caldeira, chocadeira, lampião |
| Composteira [novo, passiva] | `compost` (2 esterco -> 1 adubo, 5 min sem vigília) | Adubo vai para a roça |

**Selas (bloco 24, decisão do autor):** cada espécie montável tem uma sela com receita própria, com materiais que combinam com ela (a sela de uma espécie não serve em outra). Um dino usa uma só, melhorada em níveis (cada nível é um item próprio), e toda sela reduz o dano que ele sofre em até 30% (teto único, constante `SaddleData.MAX_REDUCTION`). Hoje só existe o nível 1 do Trike; os níveis 2 (couro, corda, 20%) e 3 (lingote de ferro, 30%) esperam os materiais existirem. `shell` (quitina) fica para a sela de uma espécie de inseto, exoesqueleto ou tartaruga, nunca para o Trike.

Moinho de pedra girado por dino (Triceratops ou Brachiosaurus) faz `flour` antes do vapor; o vapor só acelera. Refino dentro de construção passiva (panela, composteira, forno) segue o padrão já existente: o jogador carrega e volta depois.

## 3. Produção passiva e conservação

- **Esterco:** todo dino domado e alimentado solta 1 esterco a cada ~10 min (P); selvagem solta a cada ~20 min (P), cai no chão, qualquer um recolhe. Phiomia (mamífero pré-histórico real, futuro) é o produtor dedicado: 1 a cada 3 min (P). Sem besouro. Esterco -> composteira -> adubo -> roça -> grão -> ração -> dino -> esterco: laço fechado, limitado pela comida do dino (o esterco só existe se o dino comeu).
- **Pena:** dino emplumado domado muda a cada ~15 min (P); a pena fica no chão. Sem matar, sem tesoura.
- **Roupa de frio (decidido pelo autor):** básica = pelagem + couro (aquece bem, exige ir ao bioma frio); leve = penas + couro (aquece menos, disponível cedo).
- **Mel:** colmeia selvagem renasce em ~15 min (P); Compsognathus acha, mão com fumaça colhe. Estraga rápido (conserva).
- **Estrago como sistema (decisão em aberto, ver pendências):** carne, mel e fruta estragam; sal e a caixa de conserva (construção) estendem; `preserved_meat` não estraga e é ração de viagem.
- **Peso:** dinos de carga reduzem o peso de uma categoria na carga deles (ex.: Brachiosaurus -50% em madeira e pedra, (P)). É boa função secundária de carga sem criar dino novo.

## 4. Cadeias de produção (dino indispensável em negrito)

1. Madeira: jogador tira pouco com machado; **Stegosaurus** golpeando árvores tira 3x ou mais -> serraria -> tábua -> casa era 2.
2. Ferro: **Ankylosaurus** golpeando o veio -> minério -> forja + carvão vegetal (da madeira do **Stegosaurus**) -> lingote -> mesa de ferreiro -> construção de metal, armas, armaduras, selas de nível 3 e ferramentas. O minério nunca entra direto numa receita de item.
3. Roça: esterco de qualquer dino -> composteira -> adubo -> grão colhido por **Therizinosaurus** -> farinha no moinho (**Brachiosaurus** gira) -> ração.
4. Couro: **Deinonychus** caça -> couro e gordura -> carpinteiro -> couro curtido -> sela e bolsa de carga.
5. Mar e vidro: **Baryonyx** junta argila e areia -> forno -> tijolo e vidro -> lampião e estufa.
6. Conserva: **Deinonychus** caça + sal do litoral (**Baryonyx**) -> forno -> carne que dura -> ração de expedição.
7. Ovos: **Compsognathus** -> ovo -> chocadeira (vapor) ou **Citipati** (sem custo, mais vínculo) -> filhote.

Prova da regra: cada recurso de era 2 em diante tem uma cadeia com um dino diferente, e nenhum posto ou máquina colhe sozinho (forja e forno só transformam). O jogador consegue um começo manual de tudo, mas só com dino atinge escala.

Espécies futuras anotadas: **Therizinosaurus** (palha e fibra em escala); **Phiomia** (esterco); **Equus** (função única: laçar dino desacordado e arrastar para local seguro; serve à doma e ao "resgate de dino caído" do MVP).

## 5. Ordem sugerida de implementação

| Bloco | Conteúdo | Por quê |
|---|---|---|
| 15 | Instalar pelo inventário | Existe |
| 16 | Bancada rústica, machado, picareta, rochas, barra 1 a 9 | Existe; coleta pequena do jogador já nasce aqui (1 a cada 10 golpes) |
| 17 | Arco, flechas, flecha tranquilizante, saco de dormir | Decidido pelo autor |
| 18 | Galho e madeira viram `wood`; palha (grama alta à mão desde o bloco 35; antes, picareta na árvore), fogueira com palha e madeira, palha nas receitas | Decidido pelo autor |
| 19 | Coleta no golpe (Stegosaurus na madeira, Triceratops na palha) e serraria que faz `plank` | Fecha o 3x do dino sobre o jogador |
| 20 | Carcaça (couro, osso, gordura) e `rope`, `tanned_hide`, bancada de carpinteiro | Dá uso ao Deinonychus |
| 21 | Ankylosaurus (metal, sílex) e Doedicurus (pedra), fósforo; forno e `brick` | Era 3 |
| 22 | Esterco, composteira, roça, grão, moinho, rações por dieta | Fecha a ração do GDD |
| 23 | Argila, sal, bioma de pântano/praia; Baryonyx | Primeiro bioma novo |
| 24 | Minério, forja, lingote, mesa de ferreiro; construção da era 4 | Marco forte de progressão |
| 25 | Conservas, mel (doma), calmante | Liga cozinha e doma |
| 26 | Vidro, lampião, caldeira, chocadeira, carvão mineral, cobre | Era 5, só depois de tudo |

Verificação por bloco: cada recurso novo precisa de fonte, ralo e dino; sem os três, corta-se.

## 6. Em aberto e cortado

- **Carcaça: couro/osso/gordura genéricos ou por espécie?** Adiado pelo autor. Enquanto isso, `hide`, `bone` e `fat` são provisórios e genéricos; trocar depois só muda a tabela de dados, não as cadeias.
- Cortado (fora do GDD ou sem ralo): enxofre, obsidiana, polímero, gasolina, eletrônicos, veneno como recurso (sonífero é erva), flor e cogumelo raros, partes de chefe (entram com o desenho dos chefes), lã e tosa (a pena cobre a produção passiva), refinaria industrial.
- Fundidos: galho e madeira em `wood` (decisão do autor, menos um recurso); cristal e pérola em `gem`; cimento e pasta em `mortar`; quitina, queratina e casco de tartaruga em `shell` (só de insetos, exoesqueleto e tartaruga, nunca de dino ou mamífero); pelagem separada do couro (`fur`, mamíferos de frio); calcário, sal e areia em `sand_salt`.

## Pendências de decisão do autor

1. Estrago de comida (carne, mel, fruta) com sal e caixa de conserva entra já na era 3 (junto do forno) ou só quando a roça e as rações existirem (bloco 22)? Adiantar dá uso ao sal cedo, mas cria pressão de tempo em quem ainda aprende.
2. A redução de peso do dino de carga vale só na carga do próprio dino ou também no inventário do jogador montado? Na segunda, a atributo Carga do jogador perde valor.
