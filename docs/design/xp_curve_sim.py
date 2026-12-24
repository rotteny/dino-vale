"""Ritmo de XP do jogador: curva antiga x curvas candidatas.

Os ganhos saem de progression_config.gd e primeiros_passos.tres; o ritmo de ações
(quando o jogador fabrica, doma, coleta) é MODELO, não medição de jogo.
Rodar: py docs/design/xp_curve_sim.py
"""
import math

MAX_LEVEL = 50


def xp_to_next(n, scale, exp, flat, step=5):
    return int(math.floor(scale * n ** exp / step)) * step + flat


def total(level, curve):
    return sum(xp_to_next(n, *curve) for n in range(1, level))


# Primeiros 30 min de um jogador novo (minuto, XP): passos, 1a fabricação, obra, doma.
EVENTS = [
    (0.5, 40), (2, 80), (3, 20), (5, 82), (7, 80), (8, 80), (10, 40), (12, 230),
    (14, 80), (16, 70), (18, 160), (20, 80), (21, 40), (22, 80), (24, 70),
    (25, 240), (27, 80), (28, 40), (30, 180),
]
GATHER_PER_MIN = 25.0  # ferramenta: 10 golpes x 0,7 s = 5 XP/7 s; com caminhada ~25/min
# XP por hora depois dos 30 min (cota de coleta 600 + obra + mortes + doma + passivo)
RATES = [(2, 2000.0), (10, 2200.0), (50, 2800.0), (10 ** 9, 3500.0)]
FIRST_30 = sum(x for _, x in EVENTS) + min(30 * GATHER_PER_MIN, 600 + (30 * GATHER_PER_MIN - 600) * 0.2)


def xp_at(minute):
    if minute <= 30:
        return sum(x for m, x in EVENTS if m <= minute) + min(minute * GATHER_PER_MIN, 600 + 0.2 * max(minute * GATHER_PER_MIN - 600, 0))
    xp, start = FIRST_30, 0.5
    hours = minute / 60.0
    for end, rate in RATES:
        span = min(hours, end) - start
        xp += span * rate
        if hours <= end:
            break
        start = end
    return xp


def minutes_to(xp_needed, speed=1.0):
    """speed 1.5 = jogador intenso, 0.5 = casual."""
    lo, hi = 0.0, 10 ** 6
    for _ in range(60):
        mid = (lo + hi) / 2
        if xp_at(mid) * speed >= xp_needed:
            hi = mid
        else:
            lo = mid
    return hi


def level_at(hours, curve, speed=1.0):
    xp = xp_at(hours * 60) * speed
    return max(l for l in range(1, MAX_LEVEL + 1) if total(l, curve) <= xp)


def fmt(m):
    return "%d min" % round(m) if m < 90 else "%.1f h" % (m / 60)


OLD = (50.0, 1.5, 50)
NEW = (4.0, 2.2, 50)
CANDIDATES = {"antiga": OLD, "4n^2.2+50 (escolhida)": NEW, "8n^2+40": (8.0, 2.0, 40), "1.5n^2.45+50": (1.5, 2.45, 50)}

if __name__ == "__main__":
    print("XP nos primeiros 30 min (mediano): %d" % FIRST_30)
    for name, c in CANDIDATES.items():
        print("\n==", name, "total 50 =", total(50, c))
        print("nivel em 30min/2h/10h/50h:", [level_at(h, c) for h in (0.5, 2, 10, 50)])
        print("minutos aos niveis 5,10,20,30,40,50:", [fmt(minutes_to(total(l, c))) for l in (5, 10, 20, 30, 40, 50)])
    print("\n| Nível | XP antigo / novo | Total antigo / novo | Tempo antigo | Tempo novo (casual / intenso) |")
    for l in (1, 2, 3, 5, 8, 10, 12, 15, 18, 20, 30, 40, 49, 50):
        print("| %d | %s / %s | %d / %d | %s | %s (%s / %s) |" % (
            l, xp_to_next(l, *OLD) if l < 50 else "-", xp_to_next(l, *NEW) if l < 50 else "-",
            total(l, OLD), total(l, NEW), fmt(minutes_to(total(l, OLD))), fmt(minutes_to(total(l, NEW))),
            fmt(minutes_to(total(l, NEW), 0.5)), fmt(minutes_to(total(l, NEW), 1.5))))
    # nivel novo que leva o mesmo tempo que os bloqueios de receita de hoje
    print("\nbloqueios: nivel novo com o mesmo tempo de hoje")
    for gate in (8, 10, 12, 15, 18):
        t = total(gate, OLD)
        print(gate, "->", max(l for l in range(1, 51) if total(l, NEW) <= t))
