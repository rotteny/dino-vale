# Próximos blocos

Registro de 2026-12-20: o que já foi decidido e falta implementar, em ordem.

## 1. Construções de palha

Piso, parede, porta e teto de palha em grade de 2 m com giro de 90°; classe `Structure` com vida e `tier` (o material; palha agora, sem `hardness`); só golpe corpo a corpo de dino selvagem que persegue e fica bloqueado 1 s fere; projétil não; domado nunca; reparo com [E] gastando 1 palha = 15% da vida; destruída devolve 40% dos ingredientes; parede e porta exigem piso vizinho; cascata de apoio fica para depois.

## 2. Equipamento do personagem (pedido do autor, 2026-12-21)

Painel do que está equipado no personagem: um slot para camisa, calça, botas, mão direita (arma ou ferramenta) e mão esquerda (secundário, como escudo). Especificação em `docs/specs/equipamento.md`. Entra depois da etapa A das construções de palha e antes da etapa B.
