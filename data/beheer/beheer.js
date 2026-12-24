"use strict";
// Beheerpagina van de losse server. Vraagt elke twee seconden de stand (/api/stand) en stuurt opdrachten (/api/doe).
// Namen van spelers komen alleen met textContent op de pagina, nooit als HTML.

const RICHTING = [["Noord", 0], ["Noordoost", 45], ["Oost", 90], ["Zuidoost", 135], ["Zuid", 180], ["Zuidwest", 225], ["West", 270], ["Noordwest", 315]];
const FASE = ["Klaarliggen", "Aftellen", "Race bezig", "Uitslag"];
const $ = (id) => document.getElementById(id);
let S = null;              // laatste stand
let klok = 0;
const vorig = {};          // per blok: waaruit het getekend is

function el(soort, eig = {}, ...kinderen) {
  const e = document.createElement(soort);
  for (const [k, v] of Object.entries(eig)) {
    if (k in e) e[k] = v; else e.setAttribute(k, v);
  }
  e.append(...kinderen.filter((x) => x !== null && x !== undefined && x !== false));
  return e;
}
const knop = (tekst, onclick, className = "") => el("button", { type: "button", onclick, className }, tekst);

async function vraag(pad, lijf) {
  const kop = { "X-Lelievlet": "beheer" };
  if (lijf) kop["Content-Type"] = "application/json";
  const r = await fetch(pad, { method: lijf ? "POST" : "GET", headers: kop, body: lijf ? JSON.stringify(lijf) : undefined });
  const d = await r.json();
  if (r.status === 401) toonInlog();
  if (!r.ok) throw new Error(d.fout || "Dat lukte niet.");
  return d;
}

let meldKlok = 0;
function meld(tekst) {
  $("melding").textContent = tekst;
  clearTimeout(meldKlok);
  meldKlok = setTimeout(() => { $("melding").textContent = ""; }, 5000);
}

async function doe(opdracht, klaar = "Gedaan") {
  try {
    await vraag("/api/doe", opdracht);
    meld(klaar);
    setTimeout(ververs, opdracht.doe === "server" ? 1200 : 50);      // de server leest zijn instellingen eens per seconde
    return true;
  } catch (f) {
    meld(f.message);
    return false;
  }
}

// Venster met een vraag. velden: elementen met een name; geeft hun waarden, of null bij annuleren.
function venster(titel, uitleg, velden, ja, gevaar = false) {
  const d = $("vraag"), f = d.querySelector("form");
  f.replaceChildren(el("h2", {}, titel), ...(uitleg ? [el("p", { className: "zacht" }, uitleg)] : []), ...velden,
    el("div", { className: "rij" }, knop("Annuleren", () => d.close("")), el("button", { value: "ja", className: gevaar ? "gevaar" : "hoofd" }, ja)));
  d.returnValue = "";
  d.showModal();
  const eerste = f.querySelector("input, select");
  if (eerste) { eerste.focus(); if (eerste.select) eerste.select(); }
  return new Promise((ok) => {
    d.onclose = () => ok(d.returnValue === "ja" ? Object.fromEntries(new FormData(f)) : null);
  });
}

function veld(label, invoer) {
  return el("label", { className: "veld" }, label, invoer);
}
function keuze(name, opties, nu) {
  return el("select", { name }, ...opties.map(([t, v]) => el("option", { value: v, selected: String(v) === String(nu) }, t)));
}
function vink(name, tekst, nu) {
  return el("label", { className: "vink" }, el("input", { type: "checkbox", name, checked: nu }), tekst);
}
const windkeuze = (nu) => keuze("wind", S.keuzes.wind.map((t, i) => [t, i]), nu);
const richtkeuze = (nu) => keuze("wind_van", RICHTING, (Math.round(nu / 45) % 8) * 45);
const afstandkeuze = (nu) => keuze("afstand", S.keuzes.afstand.map((n) => [n + " m", n]), nu);
const aftelkeuze = (nu) => keuze("aftellen", S.keuzes.aftellen.map((n) => [n < 60 ? n + " s" : n / 60 + " min", n]), nu);
const maxkeuze = (nu) => keuze("max", Array.from({ length: S.keuzes.max }, (_, i) => [String(i + 1), i + 1]), nu);
const tijd = (s) => Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0");

// Alleen opnieuw tekenen als er iets veranderde, en nooit terwijl je er iets in aan het invullen bent.
function teken(id, bron, maak) {
  const doos = $(id), nu = JSON.stringify(bron);
  if (vorig[id] === nu || doos.contains(document.activeElement) && document.activeElement.matches("input, select")) return;
  const had = doos.contains(document.activeElement) ? document.activeElement.dataset.sleutel : null;
  vorig[id] = nu;
  doos.replaceChildren(...maak());
  if (had) doos.querySelector(`[data-sleutel="${CSS.escape(had)}"]`)?.focus();
}

// ------------------------------------------------------------------ spellen en spelers
function speler(s, p) {
  const bij = { spel: s.poort, speler: p.id };
  const sl = (b, n) => { b.dataset.sleutel = `${s.poort}-${p.id}-${n}`; return b; };
  const regels = [el("p", { className: "zacht" }, `${p.waar}, ${p.boot}, ${p.minuten} min in het spel`)];
  if (p.vlet) {
    const t = `Eigen vlet: ${p.vlet.naam} (${p.vlet.nummer})` + (p.vlet.verborgen ? ". Naam verborgen voor anderen" : "")
      + (p.vlet.gemeld ? `. ${p.vlet.gemeld} keer gemeld` : "");
    regels.push(el("p", { className: p.vlet.gemeld && !p.vlet.verborgen ? "let" : "zacht" }, t));
  }
  const knoppen = [
    sl(knop("Naam", async () => {
      const v = await venster(`${p.naam} een andere naam geven`, "Iedereen ziet de nieuwe naam meteen. Komt de speler terug met de oude naam, dan wordt het weer deze, tot de server herstart.",
        [veld("Nieuwe naam", el("input", { name: "naam", value: p.naam, maxLength: S.keuzes.naam_max, required: true }))], "Opslaan");
      if (v) doe({ doe: "hernoem", ...bij, naam: v.naam }, "Naam veranderd");
    }), "naam"),
    p.vlet && sl(knop("Bootnaam", async () => {
      const v = await venster(`Vlet van ${p.naam}`, "Kies zelf een naam, of haal de naam weg. Dan moet de speler een andere kiezen.",
        [veld("Wat doen", keuze("wat", [["Nieuwe naam geven", "bootnaam"], ["Naam weghalen", "bootnaam_af"]], "bootnaam")),
          veld("Nieuwe naam", el("input", { name: "naam", value: p.vlet.naam, maxLength: S.keuzes.bootnaam_max }))], "Opslaan");
      if (v) doe({ doe: v.wat, ...bij, naam: v.naam }, "Bootnaam veranderd");
    }), "boot"),
    sl(knop("Bericht", () => bericht(p.naam, bij)), "bericht"),
    sl(knop(s.race ? "Naar startvak" : "Naar steiger", () => doe({ doe: "haven", ...bij }, `De boot van ${p.naam} is verplaatst`)), "haven"),
    p.rib && sl(knop("RIB weg", () => doe({ doe: "rib_weg", ...bij }, "RIB opgeruimd")), "rib"),
    sl(knop("Wegsturen", async () => {
      const v = await venster(`${p.naam} wegsturen`, "De speler gaat uit het spel. Een blokkade geldt voor het apparaat, op alle spellen van deze server, tot de tijd om is of de server herstart.",
        [veld("Mag terugkomen", keuze("minuten", [["Meteen", 0], ["Na 10 minuten", 10], ["Na een uur", 60], ["Na een dag", 1440]], 10))], "Wegsturen", true);
      if (v) doe({ doe: "weg", ...bij, minuten: Number(v.minuten) }, `${p.naam} is weggestuurd`);
    }, "gevaar"), "weg"),
  ];
  return el("div", { className: "speler" }, el("div", {}, el("strong", {}, p.naam), p.host && el("span", { className: "zacht" }, "  host van dit spel"), ...regels),
    el("div", { className: "knoppen" }, ...knoppen.filter(Boolean)));
}

async function bericht(aan, bij) {
  const v = await venster(`Bericht aan ${aan}`, "Het bericht komt kort in beeld in het spel.", [veld("Bericht", el("input", { name: "tekst", maxLength: 200, required: true }))], "Versturen");
  if (v) doe({ doe: "bericht", ...bij, tekst: v.tekst }, "Bericht verstuurd");
}

function racedeel(s) {
  const r = s.race, bij = { doe: "race", spel: s.poort };
  let t = FASE[r.fase];
  if (r.fase === 0 && r.zelf_start) t += ", wacht op Start";
  if (r.fase === 1) t += `, start over ${tijd(Math.max(0, -r.klok))}`;
  if (r.fase === 2) t += `, ${tijd(r.klok)}`;
  if (!r.baan) t = "Bij deze wind past er geen baan op de plas";
  const uitslag = r.uitslag.map((u, i) => (u.tijd < 0 ? `${u.naam}: niet binnen` : `${i + 1}. ${u.naam} ${tijd(u.tijd)}`)).join(", ");
  return [el("p", {}, t, uitslag && el("span", { className: "zacht" }, "  " + uitslag)),
    el("div", { className: "rij" },
      r.fase === 0 && r.baan && s.spelers.length > 0 && knop("Race starten", () => doe({ ...bij, start: true }, "Het aftellen begint"), "hoofd"),
      r.fase > 0 && knop("Race opnieuw", async () => {
        if (await venster("Race opnieuw beginnen?", "Iedereen gaat terug naar het startvak en de tijden vervallen.", [], "Opnieuw", true)) doe({ ...bij, opnieuw: true }, "Iedereen ligt weer in het startvak");
      }))];
}

async function spelAanpassen(s) {
  const r = s.race;
  const v = await venster(`${s.naam} aanpassen`, r && r.fase === 2 ? "Er is een race bezig. Een andere baan geldt vanaf de volgende race." : "", [
    veld("Naam in de lijst", el("input", { name: "naam", value: s.naam, maxLength: S.keuzes.naam_max, required: true })),
    veld("Wind", windkeuze(s.wind)), veld("Wind uit het", richtkeuze(s.wind_van)), veld("Hoeveel zeilers", maxkeuze(s.max)),
    ...(r ? [veld("Afstand tot de boei", afstandkeuze(r.afstand)), veld("Aftellen", aftelkeuze(r.aftellen)), vink("zelf_start", "Wachten tot iemand op Start drukt", r.zelf_start)] : []),
    ...(s.hoofd ? [] : [vink("blijft", "Blijft open als er niemand is", s.blijft)]),
  ], "Opslaan");
  if (!v) return;
  const spel = { doe: "spel", spel: s.poort, naam: v.naam, wind: Number(v.wind), max: Number(v.max) };
  if (Number(v.wind_van) !== (Math.round(s.wind_van / 45) % 8) * 45) spel.wind_van = Number(v.wind_van);
  if (!s.hoofd) spel.blijft = v.blijft === "on";
  if (await doe(spel, "Opgeslagen") && r) {
    await doe({ doe: "race", spel: s.poort, afstand: Number(v.afstand), aftellen: Number(v.aftellen), zelf_start: v.zelf_start === "on" }, "Opgeslagen");
  }
}

function spelkaart(s) {
  const wind = `${S.keuzes.wind[s.wind]} uit het ${RICHTING[Math.round(s.wind_van / 45) % 8][0].toLowerCase()}`;
  const soort = s.hoofd ? "Hoofdspel" : s.race ? "Race" : "Vrij zeilen";
  return el("article", { className: "spel" },
    el("div", { className: "kop" }, el("h2", {}, s.naam), el("span", { className: "zacht" }, `${soort}, ${s.spelers.length} van ${s.max} zeilers, ${wind}`)),
    ...(s.race ? racedeel(s) : []),
    el("div", {}, ...(s.spelers.length ? s.spelers.map((p) => speler(s, p)) : [el("p", { className: "zacht" }, "Er vaart hier nu niemand.")])),
    el("div", { className: "rij" },
      knop("Spel aanpassen", () => spelAanpassen(s)),
      s.spelers.length > 0 && knop("Bericht", () => bericht(`iedereen in ${s.naam}`, { spel: s.poort })),
      s.thor_weg && knop("Thor terug in de haven", () => doe({ doe: "thor", spel: s.poort }, "De Thor ligt weer in de haven")),
      s.avontuur_weg && knop("Avontuur terug in de haven", () => doe({ doe: "avontuur", spel: s.poort }, "De Avontuur ligt weer in de haven")),
      ...(s.motorboten_weg || []).map((b) => { const naam = b[0].toUpperCase() + b.slice(1); return knop(`${naam} terug in de haven`, () => doe({ doe: b, spel: s.poort }, `De ${naam} ligt weer in de haven`)); }),
      !s.hoofd && knop("Spel sluiten", async () => {
        if (await venster(`${s.naam} sluiten?`, s.spelers.length ? `De ${s.spelers.length} zeilers in dit spel gaan eruit.` : "", [], "Sluiten", true)) doe({ doe: "sluit", spel: s.poort }, "Spel gesloten");
      }, "gevaar")));
}

// ------------------------------------------------------------------ zijkant
function nieuwSpel() {
  const f = el("form", { className: "rij" });
  const race = el("div", { className: "rij", hidden: true }, veld("Afstand tot de boei", afstandkeuze(120)), veld("Aftellen", aftelkeuze(60)), vink("zelf_start", "Wachten tot iemand op Start drukt", true));
  const soort = keuze("soort", [["Vrij zeilen", "vrij"], ["Race", "race"]], "vrij");
  soort.onchange = () => { race.hidden = soort.value !== "race"; };
  f.append(veld("Soort", soort), veld("Naam", el("input", { name: "naam", maxLength: S.keuzes.naam_max, size: 16 })), veld("Wind", windkeuze(2)), veld("Wind uit het", richtkeuze(225)),
    race, vink("blijft", "Blijft open als er niemand is", true), el("button", { className: "hoofd", disabled: S.vol }, "Spel openen"));
  f.onsubmit = async (e) => {
    e.preventDefault();
    const v = Object.fromEntries(new FormData(f));
    document.activeElement.blur();
    const d = { doe: "nieuw_spel", soort: v.soort, naam: v.naam, wind: Number(v.wind), wind_van: Number(v.wind_van), blijft: v.blijft === "on",
      race: { afstand: Number(v.afstand), aftellen: Number(v.aftellen), zelf_start: v.zelf_start === "on" } };
    if (await doe(d, "Het spel staat open")) f.elements.naam.value = "";
  };
  return [el("h2", {}, "Nieuw spel openen"), S.vol && el("p", { className: "let" }, "Er zijn al 8 spellen open. Sluit er eerst een."), f].filter(Boolean);
}

function serverdeel() {
  const n = S.server;
  const zet = (k) => (e) => { const wil = e.target.checked; e.target.blur(); doe({ doe: "server", [k]: wil }, "Opgeslagen"); };
  const eigen = vink("eigen", "Spelers mogen zelf spellen openen", n.eigen_spellen);
  eigen.firstChild.onchange = zet("eigen_spellen");
  const zicht = vink("zicht", "Server staat in de lijst op de wifi", n.vindbaar);
  zicht.firstChild.onchange = async (e) => {
    const wil = e.target.checked;
    e.target.blur();
    if (await venster("Server opnieuw starten?", "Hiervoor start de server even opnieuw. Iedereen die nu vaart, gaat eruit.", [], "Opnieuw starten", true)) doe({ doe: "server", vindbaar: wil }, "Opgeslagen");
    else { vorig.server = ""; ververs(); }
  };
  return [el("h2", {}, "Server"), eigen, zicht,
    n.aan ? knop("Server uitzetten", async () => {
      if (await venster("Server uitzetten?", "Alle spellen stoppen en iedereen gaat eruit. Op deze pagina zet je hem weer aan.", [], "Uitzetten", true)) doe({ doe: "server", aan: false }, "De server gaat uit");
    }, "gevaar") : knop("Server aanzetten", () => doe({ doe: "server", aan: true }, "De server gaat aan"), "hoofd")];
}

function lijst(titel, uitleg, dingen) {
  return [el("h2", {}, titel), dingen.length ? el("ul", {}, ...dingen) : el("p", { className: "zacht" }, uitleg)];
}

function woorddeel() {
  const f = el("form", { className: "rij" }, veld("Woord", el("input", { name: "woord", maxLength: S.keuzes.bootnaam_max, minLength: 3, required: true, size: 16 })), el("button", {}, "Verbieden"));
  f.onsubmit = async (e) => {
    e.preventDefault();
    const woord = f.elements.woord.value;
    document.activeElement.blur();
    if (await doe({ doe: "woord_erbij", woord }, "Dat woord mag niet meer")) f.elements.woord.value = "";
  };
  return [...lijst("Verboden woorden", "Naast het gewone naamfilter kun je hier zelf woorden verbieden, voor namen van spelers en boten.",
    S.woorden.map((w) => el("li", {}, w, knop("Weer toestaan", () => doe({ doe: "woord_weg", woord: w }, "Dat woord mag weer"))))), f];
}

function toegang() {
  return [el("h2", {}, "Toegang"), el("p", { className: "zacht" }, "Heeft iemand de code gezien die er niet bij mag? Maak dan een nieuwe. Alle andere apparaten zijn dan uitgelogd."),
    knop("Nieuwe code maken", async () => {
      if (!await venster("Nieuwe code maken?", "De oude code werkt dan niet meer.", [], "Nieuwe code")) return;
      try {
        const d = await vraag("/api/code", {});
        await venster("Dit is de nieuwe code", "Hij staat ook in het venster \"Lelievlet Server\".", [el("input", { value: d.code, readOnly: true, "aria-label": "Nieuwe code" })], "Klaar");
      } catch (f) { meld(f.message); }
    })];
}

function toon() {
  $("titel").textContent = S.server.naam;
  const n = S.spellen.reduce((a, s) => a + s.spelers.length, 0);
  $("staat").textContent = S.aan ? `Staat aan, ${n} ${n === 1 ? "zeiler" : "zeilers"}. Versie ${S.versie}` : `Staat uit. Versie ${S.versie}`;
  $("allen").hidden = n === 0;
  teken("spellen", [S.spellen, S.aan], () => S.aan ? S.spellen.map(spelkaart) : [el("p", {}, "De server staat uit. Niemand kan nu meedoen.")]);
  $("nieuw").hidden = !S.aan;
  teken("nieuw", [S.vol], nieuwSpel);
  teken("server", S.server, serverdeel);
  teken("blok", S.blok, () => lijst("Geblokkeerd", "Er is niemand geblokkeerd.",
    S.blok.map((b) => el("li", {}, `${b.naam}, nog ${b.minuten} min`, knop("Weer toelaten", () => doe({ doe: "toelaten", ip: b.ip }, `${b.naam} mag weer meedoen`))))));
  teken("woorden", S.woorden, woorddeel);
  teken("log", S.log, () => lijst("Wat er gebeurde", "Nog niets sinds de server startte.", S.log.map(([t, spel, wat]) => el("li", {}, el("time", {}, t), el("span", {}, `${wat} (${spel})`)))));
  teken("toegang", 1, toegang);
}

// ------------------------------------------------------------------ in- en uitloggen
function toonInlog() {
  clearTimeout(klok);
  S = null;
  $("beheer").hidden = true;
  $("inloggen").hidden = false;
  $("code").focus();
}

async function ververs() {
  clearTimeout(klok);
  try {
    S = await vraag("/api/stand");
    $("inloggen").hidden = true;
    $("beheer").hidden = false;
    toon();
  } catch (f) {
    if (!$("inloggen").hidden) return;
    $("beheer").hidden = false;
    $("staat").textContent = "Geen verbinding met de server. Hij wordt vanzelf weer gezocht.";
  }
  klok = setTimeout(ververs, 2000);
}

async function logIn(code) {
  $("inlogfout").textContent = "";
  try {
    await vraag("/api/in", { code });
    $("code").value = "";
    $("inloggen").hidden = true;
    ververs();
  } catch (f) {
    toonInlog();
    $("inlogfout").textContent = f.message;
  }
}

$("inlog").onsubmit = (e) => { e.preventDefault(); logIn($("code").value); };
$("allen").onclick = () => bericht("iedereen op de server", {});
$("uitloggen").onclick = async () => { try { await vraag("/api/uit", {}); } catch (f) { /* al uitgelogd */ } toonInlog(); };

// De knop in het venster "Lelievlet Server" zet de code achter het hekje: dat stukje gaat nooit over het netwerk.
const mee = new URLSearchParams(location.hash.slice(1)).get("code");
if (mee) { history.replaceState(null, "", "/"); logIn(mee); } else ververs();
