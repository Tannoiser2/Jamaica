// La nave sul telefono: si entra con il QR code e da qui si gioca (dadi del Capitano, carta, rotta, carico,
// pagamenti, battaglie). Il tabellone resta sulla TV.
import { creaRete, RADICE, unisci } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const quanti = (n, r) => (r === 'oro' && +n === 1 ? '1 Doblone' : `${n} ${RIS[r]}`);
const RIS = { oro: 'Dobloni', cibo: 'Cibo', polvere: 'Polvere da sparo' };
const POTERI = ['mappa', 'sciabola', 'beth', 'stiva6'];
const VAL = { p3a: 3, p3b: 3, p5: 5, p7a: 7, p7b: 7, m2: -2, m3: -3, m4: -4 };
const logo = '<img class="logo" src="img/logo.png" alt="Jamaica">';
let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('jam_nome') || ''; } catch (e) { /* ok */ }
let stato = null;
let errore = '';
let inviata = '';      // richiesta a cui ho già risposto
let vista = '';        // richiesta per cui ho già fatto il suono
let scelta = -1;
let scambio = false;
let polvere = 0;
let tolti = {};

const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const imgT = (t) => 'img/tesoro_' + (/^[pm]\d/.test(t) ? t.slice(0, 2) : t) + '.jpg';

// ------------------------------------------------------------------ ingresso
function ingresso() {
  app.innerHTML = `${logo}<p class="sotto">La tua nave: il tabellone resta sulla TV</p>
    <div class="box">
      <label for="cod">Codice della stanza</label>
      <input id="cod" class="codice" maxlength="4" autocomplete="off" autocapitalize="characters" value="${esc(codice)}">
      <label for="nom" style="margin-top:10px">Il tuo nome da pirata</label>
      <input id="nom" maxlength="14" autocomplete="off" value="${esc(nome)}">
      <div class="errore">${esc(errore)}</div>
      <button id="entra">Sali a bordo</button>
    </div>`;
  document.getElementById('entra').onclick = entra;
}

async function entra() {
  sbloccaAudio();
  const ec = document.getElementById('cod');
  if (ec) {
    codice = ec.value.trim().toUpperCase();
    nome = document.getElementById('nom').value.trim().slice(0, 14);
  }
  if (codice.length !== 4) { errore = 'Il codice ha 4 lettere'; ingresso(); return; }
  if (!nome) { errore = 'Scrivi il tuo nome'; ingresso(); return; }
  try { localStorage.setItem('jam_nome', nome); } catch (e) { /* ok */ }
  app.innerHTML = `${logo}<p class="sotto">Salgo a bordo...</p>`;
  try {
    if (!rete) { const r = creaRete(); uid = await r.init(); rete = r; }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = `La stanza ${codice} non esiste`; ingresso(); return; }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome });
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      try { stato = JSON.parse(j); } catch (e) { return; }
      if (stato.modo === 'online') {
        app.innerHTML = `${logo}<div class="box"><h2>Partita online ${esc(codice)}</h2><p>Questa partita si gioca con il gioco completo.</p>
          <button onclick="location.href='./?s=${esc(codice)}'">Apri il gioco</button></div>`;
        return;
      }
      disegna();
    });
    try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ }
    if (!stato) aspetta();
  } catch (e) {
    console.error(e);
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
    ingresso();
  }
}
function aspetta() {
  const g = mio();
  const p = g >= 0 ? stato.posti[g] : null;
  app.innerHTML = `${logo}${p ? `<div class="testa" style="background-image:url(img/dorso_${p.pir}.jpg);height:150px"></div>` : ''}
    <div class="box"><h2>Stanza ${esc(codice)}</h2><p>${stato && g < 0 ? 'Le navi per i telefoni sono già tutte prese: guarda la corsa sulla TV.' : `Sei a bordo, ${esc(nome)}. Aspetta il via sulla TV.`}</p></div>`;
}
function mio() { return stato ? (stato.posti || []).findIndex((p) => p.uid === uid) : -1; }

function manda(r) {
  r.g = mio();
  r.ch = stato.ch;
  inviata = stato.ch;
  suona('carta');
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k: 'r', v: JSON.stringify(r) });
  disegna();
}

// ------------------------------------------------------------------ disegno
function stiva(p, scegli = []) {
  return `<div class="stiva">${p.stive.map((s, i) => {
    const n = s.n - (tolti[i] || 0);
    const d = `${n > 0 ? `<img src="img/${s.r}.png" alt="${RIS[s.r]}"><b>${n}</b>` : ''}${tolti[i] ? `<i>-${tolti[i]}</i>` : ''}`;
    return scegli.includes(i) ? `<button data-s="${i}">${d}</button>` : `<div>${d}</div>`;
  }).join('')}</div>`;
}

function disegna() {
  const g = mio();
  if (!stato || stato.attesa || !stato.st || g < 0) { aspetta(); return; }
  const s = stato.st;
  const p = s.gi[g];
  const r = s.richiesta || {};
  const tocca = !s.finita && stato.pronto && (r.chi || []).includes(g) && inviata !== stato.ch;
  if (tocca && vista !== stato.ch) {
    vista = stato.ch; scelta = -1; scambio = false; polvere = 0; tolti = {};
    suona('tocca');
    try { navigator.vibrate?.(120); } catch (e) { /* ok */ }
  }
  if (!tocca) tolti = {};
  const oro = p.stive.reduce((t, x) => t + (x.r === 'oro' ? x.n : 0), 0);
  let h = `<div class="testa" style="background-image:url(img/dorso_${p.pir}.jpg)"><span>${esc(p.nome)}, round ${s.round}${s.cap === g ? ', Capitano' : ''}</span></div>`;
  let scegli = [];
  if (tocca && r.tipo === 'carica') scegli = r.opz;
  if (tocca && r.tipo === 'paga') scegli = p.stive.map((x, i) => (x.r === r.r && x.n > (tolti[i] || 0) ? i : -1)).filter((i) => i >= 0);
  if (s.finita) h += classifica(s);
  else if (tocca) h += `<div class="box tocca">${domanda(r, s, p, g)}</div>`;
  else h += `<div class="box"><p>${attesa(s, r, g)}</p></div>`;
  h += stiva(p, scegli);
  if (p.tes.length) h += `<div class="tesori">${p.tes.map((t) => `<img src="${imgT(t)}" alt="">`).join('')}</div>`;
  if (!(tocca && ['carta', 'dadi'].includes(r.tipo))) {
    if (!s.finita && !tocca && p.mano.length) h += p.mano.map((c) => carta(c, s.mn, '', '')).join('');
    h += `<div class="box cronaca">Dobloni a bordo: ${oro}.${(s.cronaca || []).slice(-2).map((x) => `<div>${esc(x.t)}</div>`).join('')}</div>`;
  }
  app.innerHTML = h;
  collega(r, s, p);
}

function carta(c, mn, attr, sotto, cls = '') {
  const d = (mn || []).length === 2 ? `<img class="d m" src="img/dado_${mn[0]}.png" alt="${mn[0]}"><img class="d n" src="img/dado_${mn[1]}.png" alt="${mn[1]}">` : '';
  return `<${attr ? 'button' : 'div'} class="carta ${cls}" ${attr} style="background-image:url(img/carta_${c}.jpg)">${d}${sotto ? `<p>${esc(sotto)}</p>` : ''}</${attr ? 'button' : 'div'}>`;
}
function duedadi(mn, mezzo = '') {
  return `<div class="dadi"><img class="astro" src="img/sole.png" alt="mattina"><img src="img/dado_${mn[0]}.png" alt="${mn[0]}">${mezzo}<img class="astro" src="img/luna.png" alt="notte"><img src="img/dado_${mn[1]}.png" alt="${mn[1]}"></div>`;
}
const nomeG = (s, i) => (s.gi[i].fantasma ? 'Vascello Fantasma' : s.gi[i].nome);

function domanda(r, s, p, g) {
  switch (r.tipo) {
    case 'dadi': {
      const mn = scambio ? [r.dadi[1], r.dadi[0]] : r.dadi;
      return `<h2>Capitano, a te la bussola</h2>${duedadi(mn, '<button id="scambia">Scambia</button>')}<button id="ok">Così va bene</button>
        <div class="basse">${p.mano.map((c) => carta(c, mn, '', '')).join('')}</div>`;
    }
    case 'carta': {
      const a = stato.aiuti?.carte || {};
      return `<h2>Scegli una carta</h2>${p.mano.map((c) => carta(c, s.mn, `data-c="${c}"`, scelta === c ? `${a[`${g}_${c}`] || ''} Tocca di nuovo per giocarla.` : '', scelta === c ? 'scelta' : '')).join('')}`;
    }
    case 'rotta': {
      const f = s.gi[r.p].fantasma ? 'il Vascello Fantasma' : 'la tua nave';
      return `<h2>${r.motivo === 'deriva' ? 'Alla deriva' : 'Un bivio'}</h2><p>Dove va ${f}?</p>${r.opz.map((o, i) => `<button data-i="${i}">${esc(stato.aiuti?.rotte?.[i] || 'Rotta ' + (i + 1))}</button>`).join('')}`;
    }
    case 'carica':
      return `<h2>${r.svuota ? 'Stive piene' : 'Carico in arrivo'}</h2><p>${r.svuota ? 'Tocca la stiva da svuotare in mare' : 'Tocca la stiva'} per caricare ${quanti(r.n, r.r)}.</p>`;
    case 'paga':
      return `<h2>Paghi ${quanti(r.n, r.r)}</h2><p>${+r.n === 1 ? 'Tocca la stiva da cui prenderlo.' : 'Tocca le stive da cui prenderli, uno per volta.'}</p><button id="auto">Paga il quartiermastro</button>`;
    case 'avversario':
      return `<h2>Chi attacchi?</h2><div class="griglia">${r.opz.map((v) => `<button data-v="${v}"><img src="img/dorso_${s.gi[v].pir}.jpg" alt="">${esc(nomeG(s, v))}</button>`).join('')}</div>`;
    case 'polvere': {
      const a = stato.aiuti || {};
      return `<h2>Ai cannoni!</h2><p>${a.contro >= 0 ? `${esc(a.nemico)} ha fatto ${a.contro}.` : `Contro ${esc(a.nemico)}${a.sua > 0 ? `, che ha ${a.sua} Polvere` : ''}.`}</p>
        <div class="piu"><button id="meno">-</button><div class="numero" id="num">${polvere}</div><button id="piu">+</button></div>
        <p id="pr"></p><button id="fuoco" class="rosso">Fuoco!</button>`;
    }
    case 'sciabola':
      return `<h2>Sciabola di Saran</h2><p>${r.di === g ? 'Hai fatto' : 'Il nemico ha fatto'} ${r.f === 0 ? 'la stella' : r.f}. Si ritira il dado?</p><button id="si" class="rosso">Si ritira!</button><button id="no">Va bene così</button>`;
    case 'bottino':
      return `<h2>${r.p === g ? 'Hai vinto!' : 'Vince il Vascello Fantasma'}</h2><p>Scegli il bottino.</p><div class="griglia">${r.opz.map((o, i) => {
        if (o.k === 'niente') return '';
        const im = o.k === 'stiva' ? `img/${o.r}.png` : (o.t ? imgT(o.t) : 'img/tesoro_dorso.jpg');
        return `<button data-i="${i}"><img src="${im}" alt="">${o.k === 'stiva' ? 'Ruba ' + o.n : (o.k === 'tesoro' ? 'Ruba' : 'Rifila')}</button>`;
      }).join('')}</div><button data-i="${r.opz.length - 1}">Lascialo andare</button>`;
    case 'fantasma':
      return `<h2>Vascello Fantasma</h2><p>Capitano, muovilo di ${r.n}.</p><div class="griglia"><button id="ind">Indietro</button><button id="ava">Avanti</button></div>`;
    default: return '<p>Guarda la TV.</p>';
  }
}

function attesa(s, r, g) {
  const chi = r.chi || [];
  if (!stato.pronto) return 'Guarda la TV: le navi si muovono.';
  if (chi.includes(g)) return 'Scelta inviata: un attimo...';
  if (chi.length) return (chi.length === 1 ? 'Decide ' : 'Scelgono: ') + chi.map((i) => esc(nomeG(s, i))).join(', ') + '.';
  return 'Guarda la TV.';
}
function classifica(s) {
  return `<div class="box"><h2>La corsa è finita</h2><table>${s.classifica.map((c) => `<tr><td>${c.pos}</td><td>${esc(nomeG(s, c.p))}</td><td>${c.tot}</td></tr>`).join('')}</table></div>`;
}

function collega(r, s, p) {
  const $ = (id) => document.getElementById(id);
  const su = (id, f) => { if ($(id)) $(id).onclick = f; };
  const tutti = (a, f) => document.querySelectorAll(`[data-${a}]`).forEach((el) => { el.onclick = () => f(+el.dataset[a]); });
  su('scambia', () => { scambio = !scambio; suona('dado'); disegna(); });
  su('ok', () => manda({ scambia: scambio }));
  tutti('c', (c) => { if (scelta === c) manda({ c }); else { scelta = c; disegna(); } });
  tutti('i', (i) => manda({ i }));
  tutti('v', (v) => manda({ v }));
  tutti('s', (i) => {
    if (r.tipo === 'carica') { manda({ s: i }); return; }
    tolti[i] = (tolti[i] || 0) + 1;
    if (Object.values(tolti).reduce((a, x) => a + x, 0) >= r.n) manda({ q: tolti }); else disegna();
  });
  su('auto', () => manda({ q: {} }));
  if ($('num')) {
    const agg = () => { $('num').textContent = polvere; $('pr').textContent = `Con ${polvere} di Polvere vinci nel ${stato.aiuti?.p?.[polvere] ?? 0}% dei casi.`; };
    su('meno', () => { polvere = Math.max(0, polvere - 1); agg(); });
    su('piu', () => { polvere = Math.min(r.max, polvere + 1); agg(); });
    su('fuoco', () => { suona('cannone'); manda({ n: polvere }); });
    agg();
  }
  su('si', () => manda({ si: true }));
  su('no', () => manda({ si: false }));
  su('ava', () => manda({ verso: 1 }));
  su('ind', () => manda({ verso: -1 }));
}

if (codice && nome) entra(); else ingresso();
