"""Rekent uit hoe lang een gevecht duurt met de beginwaarden uit GEVECHT.md.

    python3 tools/reken_gevecht.py

"Klikken" is iemand die alleen lichte slagen geeft en elke aanval incasseert. "Kijken" is iemand die elke aanval pareert
en een zware slag geeft zodra de vijand wankelt. Kijken hoort te winnen. Verander je hier een getal, verander het dan ook
in GEVECHT.md, en andersom.
"""
# schade licht/zwaar, balans licht/zwaar, uithouding licht/zwaar, duur licht/zwaar in seconden
WAPENS = {
    'Houten zwaard':  (10, 20, 6, 20, 10, 22, 0.55, 1.1),
    'IJzeren zwaard': (18, 36, 8, 24, 10, 22, 0.55, 1.1),
    'Bijl':           (26, 52, 14, 36, 16, 32, 0.80, 1.4),
    'Speer':          (16, 30, 5, 16, 10, 22, 0.60, 1.1),
    'Pikhaak':        (14, 26, 8, 24, 12, 24, 0.75, 1.2),
}
# leven, balans, deel van de schade dat hij opvangt zolang hij stevig staat, seconden tussen twee aanvallen
VIJANDEN = {
    'Slijker':     (50, 30, 0.0, 3.0),
    'Verdronkene': (110, 60, 0.4, 2.5),
    'Bullebak':    (420, 140, 0.6, 2.5),
}
PAREREN_BALANS = 40     # balans die een parade kost
WANKELT = 2.5           # seconden
DUBBEL = 2.0            # schade op een vijand die wankelt
DERDE_SLAG = 1.5        # derde lichte slag van een reeks
HERSTEL = 25.0          # uithouding per seconde
HERSTEL_WACHT = 0.8     # seconden rust voordat uithouding terugkomt


def gevecht(wapen, vijand, kijken):
    licht, zwaar, b_licht, b_zwaar, u_licht, u_zwaar, t_licht, t_zwaar = WAPENS[wapen]
    leven, balans, afweer, elke = VIJANDEN[vijand]
    t, uit, druk, reeks, tot, aanval, geraakt = 0.0, 100.0, 0, 0, -9.0, 1.5, 0
    while leven > 0:
        wankelt = tot > t
        if t >= aanval and not wankelt:
            aanval = t + elke
            reeks = 0
            if kijken:
                t += 0.5
                druk += PAREREN_BALANS
                uit = min(100.0, uit + 10)
            else:
                t += 0.4
                geraakt += 1
        else:
            zware = wankelt and tot - t > 0.5
            kost = u_zwaar if zware else u_licht
            if uit < kost:
                rust = (40 + kost - uit) / HERSTEL
                t += HERSTEL_WACHT + rust
                uit += rust * HERSTEL
                reeks = 0
                continue
            uit -= kost
            t += t_zwaar if zware else t_licht
            schade = zwaar if zware else licht * (DERDE_SLAG if reeks % 3 == 2 else 1)
            reeks = 0 if zware else reeks + 1
            if wankelt:
                schade *= DUBBEL
            else:
                schade *= 1 - afweer
                druk += b_zwaar if zware else b_licht
            leven -= schade
        if druk >= balans:
            tot, druk = t + WANKELT, 0
            aanval = tot + 1
    return t, geraakt


for v in VIJANDEN:
    for w in WAPENS:
        t, n = gevecht(w, v, False)
        k, _ = gevecht(w, v, True)
        print('%-12s %-15s klikken %5.1f s en %2d keer geraakt   kijken %5.1f s' % (v, w, t, n, k))
