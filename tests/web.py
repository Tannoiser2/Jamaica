"""Prova della versione web: tavolo con due telefoni (rete locale fra schede). Uso: python3 tests/web.py <cartella foto> <secondi>"""
import sys, time, random, threading, http.server, functools, os
from playwright.sync_api import sync_playwright
OUT, SEC = sys.argv[1], int(sys.argv[2]); R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'web')
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8765), functools.partial(H, directory=R)); threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--disable-renderer-backgrounding', '--disable-background-timer-throttling', '--disable-backgrounding-occluded-windows'])
    c = b.new_context(viewport={'width': 960, 'height': 540}); g = c.new_page(); err = []
    g.on('console', lambda m: err.append(m.text) if m.type == 'error' or 'ERROR' in m.text else None); g.on('pageerror', lambda e: err.append(str(e)))
    g.goto('http://127.0.0.1:8765/?rete=locale'); g.wait_for_selector('#avvio', state='detached', timeout=180000); print('avviato'); time.sleep(6)
    g.screenshot(path=OUT + '/web_menu.png')
    def clic(x, y): g.mouse.move(x / 2, y / 2); g.mouse.down(); time.sleep(.25); g.mouse.up(); time.sleep(3)
    ME = [float(x) for x in (os.environ.get('MENU') or '350,455').split(',')]; clic(*ME)
    for i in range(30):
        cod = g.evaluate('FR.codice()')
        if cod: break
        time.sleep(1)
    print('stanza', cod); T = []
    for n in ('Anna', 'Bruno'):
        t = c.new_page(); t.set_viewport_size({'width': 390, 'height': 760}); t.on('pageerror', lambda e: err.append('TEL ' + str(e)))
        t.goto(f'http://127.0.0.1:8765/telefono.html?s={cod}&rete=locale'); t.fill('#nom', n); t.click('#entra'); T.append(t); time.sleep(3); t.evaluate("localStorage.removeItem('jam_nome')")
    T[0].screenshot(path=OUT + '/tel_attesa.png'); time.sleep(2); g.bring_to_front(); g.screenshot(path=OUT + '/web_prep.png')
    V = [float(x) for x in (os.environ.get('VIA') or '1498,880').split(',')]; clic(*V)
    time.sleep(6); clic(1345, 33); clic(1345, 33)
    visti = {}; t0 = time.time(); mosse = 0
    while time.time() - t0 < SEC:
        for i, t in enumerate(T):
            box = t.query_selector('.tocca')
            if not box: continue
            tit = (t.query_selector('.tocca h2') or box).inner_text()
            alto = t.evaluate('document.documentElement.scrollHeight - innerHeight')
            if tit not in visti: visti[tit] = alto; t.screenshot(path=f'{OUT}/tel_{len(visti)}.png')
            k = t.query_selector_all('.stiva button') or t.query_selector_all('.tocca button')
            if not k: continue
            try:
                x = random.choice(k); x.click(timeout=2000); mosse += 1
                s = t.query_selector('.carta.scelta')
                if s: t.wait_for_timeout(200); t.screenshot(path=f'{OUT}/tel_scelta.png'); t.query_selector('.carta.scelta').click(timeout=2000)
            except Exception as e: pass
        time.sleep(.4)
        if int(time.time() - t0) % 60 < 1: g.screenshot(path=OUT + '/web_gioco.png')
    g.screenshot(path=OUT + '/web_gioco.png'); print('mosse', mosse, 'schermate', visti); print('errori', len(err), err[:6]); b.close()
