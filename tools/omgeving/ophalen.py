"""Eén bestand ophalen naar de cache, met opnieuw proberen."""
import os, time, urllib.request


def haal(url, pad, probeer=5):
    if os.path.exists(pad) and os.path.getsize(pad) > 0:
        return pad
    os.makedirs(os.path.dirname(pad), exist_ok=True)
    for n in range(probeer):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'omgeving-pipeline/1.0'}), timeout=180) as r:
                d = r.read()
            with open(pad + '.deel', 'wb') as f:
                f.write(d)
            os.replace(pad + '.deel', pad)
            return pad
        except Exception as e:
            if n == probeer - 1:
                raise RuntimeError('%s: %s' % (url[:160], e))
            time.sleep(2 ** n)
