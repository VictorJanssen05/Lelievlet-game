"""Geeft de schoenen van het lichte model (Laag) een eigen materiaal, zodat ze niet met de huidskleur meekleuren.
Draaien na 3_export.py:  python3 -I tools/personen/4_schoenen.py assets/personen/joe/joe.gltf"""
import json, os, struct, sys

pad = sys.argv[1]
j = json.load(open(pad))
bin_pad = os.path.join(os.path.dirname(pad), j["buffers"][0]["uri"])
data = bytearray(open(bin_pad, "rb").read())
namen = [m["name"] for m in j["materials"]]
if "LaagSchoen" in namen:
    sys.exit("al gedaan")


def begin(acc):
    v = j["bufferViews"][acc["bufferView"]]
    return v.get("byteOffset", 0) + acc.get("byteOffset", 0), v.get("byteStride")


mesh = next(m for m in j["meshes"] if m["name"] == "Laag")
prim = next(p for p in mesh["primitives"] if namen[p["material"]] == "LaagHuid")
ia, pa = j["accessors"][prim["indices"]], j["accessors"][prim["attributes"]["POSITION"]]
soort = {5123: "H", 5125: "I"}[ia["componentType"]]
idx = struct.unpack_from("<%d%s" % (ia["count"], soort), data, begin(ia)[0])
o, stap = begin(pa)
y = [struct.unpack_from("<3f", data, o + i * (stap or 12))[1] for i in range(pa["count"])]
schoen, huid = [], []
for t in range(0, len(idx), 3):
    d = idx[t:t + 3]
    (schoen if max(y[i] for i in d) < 0.098 else huid).extend(d)


def nieuw(lijst):
    while len(data) % 4:
        data.append(0)
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(lijst) * struct.calcsize(soort), "target": 34963})
    data.extend(struct.pack("<%d%s" % (len(lijst), soort), *lijst))
    j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": ia["componentType"], "count": len(lijst), "type": "SCALAR"})
    return len(j["accessors"]) - 1


m = dict(j["materials"][prim["material"]], name="LaagSchoen")
j["materials"].append(m)
prim["indices"] = nieuw(huid)
mesh["primitives"].append(dict(prim, indices=nieuw(schoen), material=len(j["materials"]) - 1))
j["buffers"][0]["byteLength"] = len(data)
open(bin_pad, "wb").write(data)
json.dump(j, open(pad, "w"), separators=(",", ":"))
print("schoenen: %d driehoeken, huid: %d" % (len(schoen) / 3, len(huid) / 3))
