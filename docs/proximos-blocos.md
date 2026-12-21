# Próximos blocos

Registro de 2026-12-20: o que já foi decidido e falta implementar, em ordem.

## 1. Boneco humano do jogador

Hoje o jogador é uma cápsula; o autor quer aparência humana (sobrevivente em couro e fibra, como na arte-chave). Candidato: pacote CC0 da Quaternius (ex.: "Universal Animation Library", Standard, 15 MB). Baixar só com autorização do autor e registrar no CREDITS.md.

## 2. Chat flutuante com log (bloco 21)

```
Bloco 21 (pedido do autor 2026-12-20): CHAT + LOG flutuante
- Caixa flutuante translúcida (substitui/estende o ActivityLog) acima da barra de vida; texto pequeno; esmaece quando parada.
- Mostra: log de coleta/avisos (como hoje) + mensagens de outros jogadores ("Nome: msg", cor por jogador) + sistema (entrou/saiu).
- T abre a linha de digitação (trava movimento/ações, libera teclado), Enter envia, Esc cancela; enquanto digita, caixa opaca e com rolagem das últimas 50 linhas.
- Rede: cliente envia ao host por RPC; host valida (≤200 caracteres, rate limit ~3 msg/2 s, remove BBCode/controle) e repassa a todos; nome vem do host, não do cliente.
- T hoje é "mate": mover acasalar para outra tecla livre e avisar o autor.
- Testes: envio/recepção, sanitização, limite, T não dispara mate, Esc fecha digitação antes de abrir pausa.
```

## 3. Bônus de casal

```
Spec bônus de casal (SHIRO, 2026-12-20)

ACHADOS: HP passa por Health.take_damage(amount, source) (scripts/health.gd:58); fome usa source=null (dino.gd:1131). Torpor separado em taming.gd. Golpe: _strike_area() (dino.gd:687) damage = _strength * get_damage_multiplier(). net_sex já sincroniza. _call_herd (dino.gd:914) tem padrão de varredura por espécie.

VALORES: dano causado x1,10; recebido x0,90 (@export no DinoSpecies: pair_damage_dealt, pair_damage_taken, pair_radius_mult=3). Faixa segura 1,05-1,20 / 0,80-0,95.

REGRAS: parceiro = mesma species, sexo oposto, vivo, não dormindo/nocauteado (taming.is_asleep). Raio = max(8 m, body_length*3). Checagem a cada 1 s só no host, timer escalonado. Vale para selvagens e domados, inclusive misturados. Só ADULT e JUVENILE; BABY não. Não acumula (bool has_mate). Perde em até 1 s.

ONDE: causado em _strike_area() multiplicando por species.pair_damage_dealt se has_mate. Recebido: Health.incoming_multiplier=1.0; em take_damage `if source != null: amount *= incoming_multiplier` (fome não reduz). Torpor não é tocado. Rede: net_has_mate:bool no StateSync. Indicador: ícone de coração ao lado do sexo na _nameplate (show_identity, dino.gd:890).

decisoes.md: bônus de casal x1,10 causado / x0,90 recebido no HP, adultos/jovens vivos e acordados da mesma espécie e sexo oposto dentro de max(8, body_length*3) m; não acumula; não afeta torpor nem fome; vale para selvagens e domados; host a cada 1 s, replicado como bool. Motivo: incentiva manter casais juntos sem criar dano novo; valores em @export por espécie.

TESTES: (1) M+F Deinonychus a 5 m: has_mate, golpe 13,2, -10% recebido; (2) dois machos: sem; (3) a 9 m Deinonychus sem, Triceratops (raio 15) com; (4) fêmea nocauteada: macho perde em ≤1 s; (5) BABY sem, JUVENILE com; (6) dois pares = x1,10; (7) fome sem redução; (8) torpor igual; (9) domado+selvagem: com; (10) cliente: ícone sincroniza; (11) espécies diferentes: sem.
```

## 4. Construções de palha

Piso, parede, porta e teto de palha em grade de 2 m com giro de 90°; classe `Structure` com vida, `tier` e `hardness` (palha 0, madeira 15); só golpe corpo a corpo de dino selvagem que persegue e fica bloqueado 1 s fere; projétil não; domado nunca; reparo com [E] gastando 1 palha = 15% da vida; destruída devolve 40% dos ingredientes; parede e porta exigem piso vizinho; cascata de apoio fica para depois.
