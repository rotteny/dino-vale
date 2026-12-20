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

- O ovo é fértil se houver um macho adulto da espécie por perto; sem macho, só serve de comida.
- Pegar o ovo irrita a mãe e os dinos da espécie por perto.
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

## Já no jogo, mas ainda fora do GDD

Níveis de 1 a 30, pontos sorteados, eficiência da doma, sexo e carnívoros que caçam outros dinos, inclusive os que estão sendo domados. Detalhes em `decisoes.md`.
