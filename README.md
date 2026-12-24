# Jamaica

Versione digitale in italiano di **Jamaica** (Bruno Cathala, Malcolm Braff, Sébastien Pauchon; illustrazioni di Mathieu
Leyssenne), realizzata in Godot 4 per la ludoteca di [tannoiser2.github.io](https://tannoiser2.github.io).

## Che cosa c'è

- Regole complete della 2a edizione (dado della deriva, Vascello Fantasma), con la carestia del 2007 come opzione.
- Da 2 a 6 pirati: questo schermo, computer (tre livelli), telefoni con la TV come tavolo, oppure online.
- Tabellone originale in 3D: isole in rilievo, mare in movimento, galeoni, forzieri, dadi, battaglie a cannonate.
- Tutorial guidato, regolamento illustrato senza barre di scorrimento, replay finale continuo.
- Stanze Firebase in `jamaica/rooms`, salvataggi in locale e in `jamaica/salvataggi`.

## Struttura

- `scripts/dati.gd` caselle, carte, Tesori; `scripts/motore.gd` regole; `scripts/ia.gd` pirati del computer.
- `scripts/main.gd` interfaccia e rete; `scripts/mondo3d.gd` il tavolo in 3D; `scripts/tutorial.gd`, `scripts/regolamento.gd`.
- `web/` pagina del gioco, telefoni e collegamento con Firebase.
- `tools/` grafica ricavata dal modulo TTS, modelli 3D (Blender), suoni, controllo dei glifi, versione web.
- `tests/sim.gd` partite automatiche, `tests/torneo.gd` messa a punto dell'IA, `tests/foto.gd` schermate.

## Pubblicazione

`tools/costruisci_web.sh` esporta in `build/web`. Il workflow `pages.yml` pubblica su GitHub Pages a mano o con un commit
che contiene `[pubblica]`; la ludoteca raccoglie la scheda da `ludoteca/`.
