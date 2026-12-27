"""Pleister voor root_cause_analyzer.gd: alleen de oorzaken zelf gaan mee, de lange teksten niet (die staan in data/leerlijn/oorzaken.json)."""
import re


def eind(s, i):
    """Plek van het haakje dat bij het haakje op i hoort."""
    diep, tekst = 0, False
    while True:
        c = s[i]
        if c == '"' and s[i - 1] != "\\":
            tekst = not tekst
        elif not tekst:
            diep += (c in "([{") - (c in ")]}")
            if diep == 0:
                return i
        i += 1


def zonder_teksten(s):
    uit, i = "", 0
    for m in re.finditer(r'_item\(("[\w-]+"), ([^,]+), ("\w+"),', s):
        if m.start() < i:
            continue
        uit += s[i:m.start()] + "_item(%s, %s, %s)" % m.groups()
        i = eind(s, m.start() + 5) + 1
    return uit + s[i:]


TEKST = "err_txt|early_detail|pt_why|pt_fix|jib_cause|side_lbl|why_brk|miss_p1|detail|dw_txt|pt_m_why|kmh|deg_show|avg_pct"


def oorzaak(s):
    s = zonder_teksten(s)
    s = re.sub(r"(?m)^\t+var (%s)\b.*\n" % TEKST, "", s)
    s = re.sub(r"(?m)^\t+if [^\n]*: miss_p1\.append.*\n", "", s)
    s = re.sub(r"(?m)^(\t+)(%s) = .*" % TEKST, r"\1pass", s)
    s = re.sub(r"(?m)^(?:[ \t]*#[^\n]*\n)+(?=\t+(?:elif|else)\b)", "", s)
    s = s.replace("items.slice(0, 3)", "_eerste(items, 3)")
    s = re.sub(r"items\.sort_custom\(_sort_by_impact\)", "_sorteer(items)", s)
    a = s.index("static func _item(")
    return s[:a] + '''static func _item(id: String, impact: int, cause_type: String) -> Dictionary:
	return {"id": id, "impact": impact, "cause_type": cause_type}


## Zwaarste oorzaak eerst; gelijke blijven op volgorde.
static func _sorteer(items: Array) -> void:
	for i in range(1, items.size()):
		var j := i
		while j > 0 and int(items[j]["impact"]) > int(items[j - 1]["impact"]):
			var ruil: Dictionary = items[j]
			items[j] = items[j - 1]
			items[j - 1] = ruil
			j -= 1


static func _eerste(items: Array, n: int) -> Array:
	var uit: Array = []
	for i in mini(n, items.size()):
		uit.append(items[i])
	return uit
'''
