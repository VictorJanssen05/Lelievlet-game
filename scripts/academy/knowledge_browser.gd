class_name KnowledgeBrowser
extends VBoxContainer
## Interactieve in-app weergave van de 6-DOF Zeilkennisbank (hoofdstuk "Zeilsimulaties" onder Leren).
## Leest rechtstreeks uit `res://data/knowledge/sailing_knowledge.json` via SailingKnowledge.

const SK := preload("res://scripts/academy/sailing_knowledge.gd")

const COL_CARD := Color(0.08, 0.13, 0.21, 0.94)
const COL_SUB := Color(0.11, 0.18, 0.28, 0.92)
const COL_ACCENT := Color("#e9a95b")
const COL_GOOD := Color(0.45, 0.92, 0.58)
const COL_WARN := Color(1.0, 0.62, 0.34)
const COL_INFO := Color(0.62, 0.85, 1.0)
const COL_TEXT := Color("#eef3f7")
const COL_DIM := Color("#a8c0cf")
const COL_BTN := Color("#163142")
const COL_BTN_ACT := Color("#b93e30")

const TABS: Array = [
	["tips", "Algemene Tips"],
	["overstag", "Overstag"],
	["gijp", "Gijp"],
	["hogerwal", "Hogerwal"],
	["lagerwal", "Lagerwal"],
	["mob", "MOB"],
	["basismodules", "Basismodules"],
	["vlagen", "Windvlagen"],
	["oorzaken", "Causale Fouten"],
]

const CATEGORIES: Array = ["alle", "roer", "zeildruk", "gewicht_loef_lij", "gewicht_voor_achter", "verlijeren", "vlagen"]
const CAT_LABELS: Dictionary = {
	"alle": "Alle",
	"roer": "Roer",
	"zeildruk": "Zeildruk",
	"gewicht_loef_lij": "Loef/Lij",
	"gewicht_voor_achter": "Voor/Achter",
	"verlijeren": "Verlijeren",
	"vlagen": "Windvlagen",
}

const WIND_FILTERS: Array = [
	["alle", "Alle wind"],
	["2_bft", "2 Bft (3 m/s)"],
	["3_bft", "3 Bft (5 m/s)"],
	["4_5_bft", "4–5 Bft (7,5 m/s)"],
]

var _active_tab: String = "tips"
var _active_cat: String = "alle"
var _active_wind: String = "alle"
var _tab_btns: Dictionary = {}
var _cat_btns: Dictionary = {}
var _wind_btns: Dictionary = {}
var _filter_box: VBoxContainer
var _content: VBoxContainer
var _open_lesson_cb: Callable = Callable()


func _init(open_lesson_cb: Callable = Callable()) -> void:
	_open_lesson_cb = open_lesson_cb
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build()


func _build() -> void:
	var meta := SK.get_db_meta()
	var total_runs := int(meta.get("total_runs", 0))
	var intro := _lbl(
		"Gebaseerd op %d echte 6-DOF simulaties (JONSWAP-golven, 2 / 3 / 4–5 Bft, windvlagen en random variaties in startpositie, snelheid en gewicht)." % total_runs,
		14, COL_DIM
	)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(intro)

	# Hoofdtabs
	var tab_flow := HFlowContainer.new()
	tab_flow.add_theme_constant_override("h_separation", 6)
	tab_flow.add_theme_constant_override("v_separation", 6)
	add_child(tab_flow)
	for td in TABS:
		var tid: String = td[0]
		var b := _pill(str(td[1]))
		b.pressed.connect(func() -> void:
			_active_tab = tid
			_refresh()
		)
		tab_flow.add_child(b)
		_tab_btns[tid] = b

	# Filter-balk (zichtbaar op Algemene Tips)
	_filter_box = VBoxContainer.new()
	_filter_box.add_theme_constant_override("separation", 6)
	add_child(_filter_box)

	var cat_row := HFlowContainer.new()
	cat_row.add_theme_constant_override("h_separation", 6)
	cat_row.add_theme_constant_override("v_separation", 4)
	_filter_box.add_child(cat_row)
	cat_row.add_child(_lbl("Onderwerp:", 13, COL_ACCENT))
	for c in CATEGORIES:
		var ck: String = c
		var b := _pill(str(CAT_LABELS.get(ck, ck)), 12)
		b.pressed.connect(func() -> void:
			_active_cat = ck
			_refresh()
		)
		cat_row.add_child(b)
		_cat_btns[ck] = b

	var w_row := HFlowContainer.new()
	w_row.add_theme_constant_override("h_separation", 6)
	w_row.add_theme_constant_override("v_separation", 4)
	_filter_box.add_child(w_row)
	w_row.add_child(_lbl("Windkracht:", 13, COL_ACCENT))
	for wd in WIND_FILTERS:
		var wk: String = wd[0]
		var b := _pill(str(wd[1]), 12)
		b.pressed.connect(func() -> void:
			_active_wind = wk
			_refresh()
		)
		w_row.add_child(b)
		_wind_btns[wk] = b

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	add_child(_content)

	_refresh()


func _refresh() -> void:
	for k in _tab_btns.keys():
		_style_pill(_tab_btns[k], k == _active_tab)
	for k in _cat_btns.keys():
		_style_pill(_cat_btns[k], k == _active_cat)
	for k in _wind_btns.keys():
		_style_pill(_wind_btns[k], k == _active_wind)
	_filter_box.visible = (_active_tab == "tips")

	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()

	match _active_tab:
		"tips":
			_render_general_tips()
		"vlagen":
			_render_gust_playbook()
		"basismodules":
			_render_basismodules()
		"oorzaken":
			_render_causal_chains()
		_:
			_render_manoeuvre(_active_tab)


func _render_general_tips() -> void:
	var tips := SK.get_general_tips(_active_cat, _active_wind)
	if tips.is_empty():
		_content.add_child(_lbl("Geen tips voor dit filter.", 15, COL_DIM))
		return
	for t in tips:
		var card := _card(COL_CARD)
		var vb: VBoxContainer = card.get_child(0)
		var cat_lbl := str(CAT_LABELS.get(str(t.get("categorie", "")), str(t.get("categorie", ""))))
		var wlist: Array = t.get("wind_bereik", ["alle"])
		var w_txt := ", ".join(PackedStringArray(wlist.map(func(x): return str(x).replace("_", " ").to_upper())))
		vb.add_child(_lbl("[%s · %s]  %s" % [cat_lbl, w_txt, str(t.get("titel", ""))], 16, COL_ACCENT))
		var kort := _lbl(str(t.get("regel", "")), 14, COL_TEXT)
		kort.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(kort)
		var fys := _lbl("Fysica & 6-DOF bewijs: " + str(t.get("bewijs", "")), 13, COL_INFO)
		fys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(fys)
		if str(t.get("valkuil", "")) != "":
			var vk := _lbl("Veelgemaakte fout: " + str(t.get("valkuil", "")), 13, COL_WARN)
			vk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(vk)
		_content.add_child(card)


func _render_gust_playbook() -> void:
	var items := SK.get_gust_playbook()
	_content.add_child(_lbl("Omgaan met windvlagen (getest met +45% vlagen & ±12° winddraaiing)", 18, COL_ACCENT))
	for item in items:
		var card := _card(COL_CARD)
		var vb: VBoxContainer = card.get_child(0)
		vb.add_child(_lbl(str(item.get("situatie", "")), 16, COL_ACCENT))
		var act := _lbl("Wat te doen: " + str(item.get("actie", "")), 14, COL_GOOD)
		act.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(act)
		var bew := _lbl("Simulatie-resultaat: " + str(item.get("bewijs", "")), 13, COL_INFO)
		bew.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(bew)
		var vermijd := _lbl("Vermijd: " + str(item.get("vermijd", "")), 13, COL_WARN)
		vermijd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(vermijd)
		_content.add_child(card)


func _render_manoeuvre(key: String) -> void:
	var m := SK.get_manoeuvre(key)
	if m.is_empty():
		_content.add_child(_lbl("Geen simulatiedata gevonden voor " + key, 15, COL_DIM))
		return

	# Kopkaart met doel & optionele knop naar leermodule
	var head_card := _card(COL_CARD)
	var hvb: VBoxContainer = head_card.get_child(0)
	var top_row := HBoxContainer.new()
	hvb.add_child(top_row)
	var title := _lbl("%s (%d simulaties)" % [str(m.get("titel", key)), int(m.get("runs", 0))], 19, COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title)
	var les_id := str(m.get("manoeuvre_id", ""))
	if les_id != "" and _open_lesson_cb.is_valid():
		var open_b := _pill("Oefen %s in Manoeuvre-Lab >" % les_id, 13)
		_style_pill(open_b, true)
		open_b.pressed.connect(func() -> void: _open_lesson_cb.call(les_id))
		top_row.add_child(open_b)

	var doel := _lbl("Optimalisatiedoel: " + str(m.get("doel", "")), 14, COL_GOOD)
	doel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(doel)
	var samenv := _lbl(str(m.get("samenvatting", "")), 14, COL_TEXT)
	samenv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(samenv)
	_content.add_child(head_card)

	# Windprofielen (2 / 3 / 4-5 Bft)
	var wprof: Dictionary = m.get("wind_profielen", {})
	if not wprof.is_empty():
		_content.add_child(_lbl("Optimale techniek per windkracht", 16, COL_ACCENT))
		for bk in ["2_bft", "3_bft", "4_5_bft"]:
			if not wprof.has(bk):
				continue
			var wp: Dictionary = wprof[bk]
			var wc := _card(COL_SUB)
			var wvb: VBoxContainer = wc.get_child(0)
			wvb.add_child(_lbl(str(wp.get("label", bk)), 15, COL_INFO))
			var adv := _lbl(str(wp.get("advies", "")), 13, COL_TEXT)
			adv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wvb.add_child(adv)
			if str(wp.get("kerncijfers", "")) != "":
				var kc := _lbl("Gemeten: " + str(wp.get("kerncijfers", "")), 12, COL_GOOD)
				kc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				wvb.add_child(kc)
			_content.add_child(wc)

	# Getoetste hypothesen (o.a. lij zitten vs verlijeren!)
	var hyps: Array = m.get("hypothesen", [])
	if not hyps.is_empty():
		_content.add_child(_lbl("Getoetste zeiltheorieën & 6-DOF bewijs", 16, COL_ACCENT))
		for h in hyps:
			var hc := _card(COL_CARD)
			var hv: VBoxContainer = hc.get_child(0)
			var verdict := str(h.get("oordeel", ""))
			var vcol := COL_GOOD if verdict.to_lower().begins_with("bevestigd") else (COL_WARN if verdict.to_lower().begins_with("weerlegd") else COL_INFO)
			hv.add_child(_lbl("%s  —  [%s]" % [str(h.get("stelling", "")), verdict], 15, vcol))
			var res := _lbl(str(h.get("conclusie", "")), 13, COL_TEXT)
			res.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hv.add_child(res)
			var cijf := _lbl("Cijfers: " + str(h.get("cijfers", "")), 12, COL_INFO)
			cijf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hv.add_child(cijf)
			_content.add_child(hc)

	# Monte Carlo + concrete tips
	var mc_txt := str(m.get("monte_carlo_inzicht", ""))
	if mc_txt != "":
		var mc_card := _card(COL_SUB)
		var mvb: VBoxContainer = mc_card.get_child(0)
		mvb.add_child(_lbl("Random variatie-analyse (Monte Carlo)", 15, COL_ACCENT))
		var ml := _lbl(mc_txt, 13, COL_TEXT)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mvb.add_child(ml)
		_content.add_child(mc_card)

	var rules: Array = m.get("feedback_rules", [])
	if not rules.is_empty():
		_content.add_child(_lbl("Concrete feedback- & coachingregels", 16, COL_ACCENT))
		for r in rules:
			var rc := _card(COL_SUB)
			var rv: VBoxContainer = rc.get_child(0)
			rv.add_child(_lbl("[%s] %s" % [str(r.get("fase", "algemeen")), str(r.get("kort", ""))], 14, COL_WARN if str(r.get("ernst", "")) == "fout" else COL_GOOD))
			var rl := _lbl(str(r.get("uitleg", "")) + "  →  " + str(r.get("herstel", "")), 13, COL_DIM)
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rv.add_child(rl)
			_content.add_child(rc)


func _render_causal_chains() -> void:
	var cm: Dictionary = SK.load_db().get("causal_impact_matrix", {})
	var tr: Dictionary = cm.get("triage_regels", {})
	var intro_card := _card(COL_SUB)
	var ivb: VBoxContainer = intro_card.get_child(0)
	ivb.add_child(_lbl("Scenario-triage & impact-sortering (max 3 punten per manoeuvre)", 16, COL_ACCENT))
	if not tr.is_empty():
		var t1 := _lbl("Snelheidsregel: " + str(tr.get("speed_only_drempel", "")), 13, COL_WARN)
		t1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ivb.add_child(t1)
		var t2 := _lbl("Onderdrukking: " + str(tr.get("onderdrukking", "")), 13, COL_INFO)
		t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ivb.add_child(t2)
	_content.add_child(intro_card)
	var wsa_list: Array = SK.load_db().get("wsa_diploma_niveaus", [])
	if not wsa_list.is_empty():
		var wcard := _card(COL_SUB)
		var wvb: VBoxContainer = wcard.get_child(0)
		wvb.add_child(_lbl("WSA Diploma-niveaus (incl. EV-B ≈ CWO IV & EV-C ≈ CWO V)", 15, COL_ACCENT))
		for wn in wsa_list:
			var wl := _lbl("%s (%s · %s): mikpunt %s · %s" % [
				str(wn.get("code", "")), str(wn.get("oud_cwo", "")), str(wn.get("wind_bft", "")),
				str(wn.get("hogerwal_mikpunt", "")), str(wn.get("snelheid_eis", ""))
			], 12, COL_TEXT)
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wvb.add_child(wl)
		_content.add_child(wcard)
	var chains: Array = cm.get("causal_chains", [])
	for ch in chains:
		var card := _card(COL_CARD)
		var vb: VBoxContainer = card.get_child(0)
		vb.add_child(_lbl("[%s · impact %d]  %s" % [str(ch.get("manoeuvre", "")).to_upper(), int(ch.get("impact_pts", 0)), str(ch.get("symptoom", ""))], 15, COL_ACCENT))
		var r1 := _lbl("Echte oorzaak: " + str(ch.get("echte_oorzaak", "")), 13, COL_WARN)
		r1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(r1)
		var r2 := _lbl("6-DOF bewijs (counterfactual): " + str(ch.get("counterfactual", "")), 13, COL_GOOD)
		r2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(r2)
		_content.add_child(card)


func _render_basismodules() -> void:
	_content.add_child(_lbl("Basismodules — Rondje om een boei, 3-boeien driehoek & Achtje varen", 18, COL_ACCENT))
	for bk in SK.list_basismodule_keys():
		var bm := SK.get_manoeuvre(str(bk))
		var card := _card(COL_CARD)
		var vb: VBoxContainer = card.get_child(0)
		vb.add_child(_lbl("%s (%d simulaties)" % [str(bm.get("titel", bk)), int(bm.get("runs", 0))], 16, COL_ACCENT))
		var s := _lbl(str(bm.get("samenvatting", "")), 14, COL_TEXT)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(s)
		for tip in bm.get("kernlessen", []):
			var tl := _lbl("• " + str(tip), 13, COL_INFO)
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(tl)
		_content.add_child(card)


static func _card(bg: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.32, 0.45, 0.62, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	pc.add_child(vb)
	return pc


static func _pill(t: String, sz: int = 14) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", sz)
	_style_pill(b, false)
	return b


static func _style_pill(b: Button, active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BTN_ACT if active else COL_BTN
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	b.add_theme_stylebox_override("normal", sb)
	var sh := sb.duplicate() as StyleBoxFlat
	sh.bg_color = sb.bg_color.lightened(0.14)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_color_override("font_color", COL_TEXT)


static func _lbl(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l
