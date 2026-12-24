// Pochi suoni sintetizzati per i telefoni (sul tavolo suona Godot).
// Si spengono con «Suoni: no» (jam_suoni = 'no').
let ctx = null;
let uscita = null;
let attivi = true;
try { attivi = localStorage.getItem('jam_suoni') !== 'no'; } catch (e) { /* ok */ }

export function sbloccaAudio() {
  try {
    if (!ctx) {
      ctx = new (window.AudioContext || window.webkitAudioContext)();
      // un compressore leggero: tanti suoni insieme non saturano
      const comp = ctx.createDynamicsCompressor();
      comp.threshold.value = -18; comp.ratio.value = 4;
      uscita = ctx.createGain();
      uscita.gain.value = attivi ? 0.9 : 0;
      uscita.connect(comp).connect(ctx.destination);
    }
    if (ctx.state === 'suspended') ctx.resume();
  } catch (e) { /* ok */ }
}

// Il browser fa partire l'audio solo dopo un gesto: ogni tocco o tasto lo sblocca (o lo riprende se il
// sistema l'ha sospeso, come fa iPad quando si cambia app). Sta qui, nello stesso modulo che suona.
for (const ev of ['pointerdown', 'touchend', 'click', 'keydown']) {
  document.addEventListener(ev, sbloccaAudio, { capture: true, passive: true });
}
let suonati = 0;
export function statoAudio() { return `${ctx ? ctx.state : 'spento'}, suoni fatti ${suonati}`; }

export function attivaSuoni(si) {
  attivi = !!si;
  try { localStorage.setItem('jam_suoni', attivi ? 'si' : 'no'); } catch (e) { /* ok */ }
  if (uscita) uscita.gain.setTargetAtTime(attivi ? 0.9 : 0, ctx.currentTime, 0.05);
}
export function suoniAttivi() { return attivi; }

// ---------------------------------------------------------------- mattoni

function inviluppo(g, t, attacco, tenuta, rilascio, vol) {
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(vol, t + attacco);
  g.gain.setValueAtTime(vol, t + attacco + tenuta);
  g.gain.exponentialRampToValueAtTime(0.0001, t + attacco + tenuta + rilascio);
}

function nota(freq, dur, tipo = 'sine', vol = 0.15, quando = 0, fine = null) {
  const t = ctx.currentTime + quando;
  const o = ctx.createOscillator();
  const g = ctx.createGain();
  o.type = tipo;
  o.frequency.setValueAtTime(freq, t);
  if (fine) o.frequency.exponentialRampToValueAtTime(fine, t + dur);
  inviluppo(g, t, 0.005, 0, dur, vol);
  o.connect(g).connect(uscita);
  o.start(t);
  o.stop(t + dur + 0.05);
}

let bufRumore = null;
function sorgenteRumore(t, dur) {
  if (!bufRumore) {
    const n = ctx.sampleRate * 2;
    bufRumore = ctx.createBuffer(1, n, ctx.sampleRate);
    const d = bufRumore.getChannelData(0);
    for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  }
  const s = ctx.createBufferSource();
  s.buffer = bufRumore;
  s.loop = true;
  s.start(t, Math.random() * 1.5);
  s.stop(t + dur + 0.1);
  return s;
}

// rumore filtrato: tipo del filtro, frequenza (o [da, a] per farla scorrere), Q, inviluppo
function rumore(dur, vol, quando = 0, filtro = 'lowpass', freq = 1200, q = 0.7, attacco = 0.005) {
  const t = ctx.currentTime + quando;
  const s = sorgenteRumore(t, dur);
  const f = ctx.createBiquadFilter();
  f.type = filtro;
  f.Q.value = q;
  if (Array.isArray(freq)) {
    f.frequency.setValueAtTime(freq[0], t);
    f.frequency.exponentialRampToValueAtTime(freq[1], t + dur);
  } else f.frequency.value = freq;
  const g = ctx.createGain();
  inviluppo(g, t, attacco, 0, dur, vol);
  s.connect(f).connect(g).connect(uscita);
  return f;
}

export function suona(n, o = {}) {
  if (!ctx || !attivi) return;
  suonati++;
  try {
    switch (n) {
      case 'dado': for (let i = 0; i < 5; i++) rumore(0.04, 0.7, i * 0.08 + Math.random() * 0.02, 'bandpass', 2500 + Math.random() * 1500, 2); break;
      case 'carta': rumore(0.12, 0.35, 0, 'highpass', 2500, 0.7, 0.01); break;
      case 'cannone': rumore(0.7, 0.9, 0, 'lowpass', 500, 0.7, 0.003); nota(80, 0.5, 'sine', 0.5, 0, 35); break;
      case 'tocca': nota(660, 0.15, 'triangle', 0.18); nota(880, 0.25, 'triangle', 0.18, 0.16); break;
      default: nota(440, 0.1);
    }
  } catch (e) { console.warn('suono', e); }
}

export async function registra() { return []; }
