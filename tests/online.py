"""Prova dell'online: due giochi interi, chi apre e chi entra (rete locale fra schede). Uso: python3 tests/online.py <cartella foto> <fase>"""
import sys, time, threading, http.server, functools, os
from playwright.sync_api import sync_playwright
OUT = sys.argv[1]; R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'web')
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8766), functools.partial(H, directory=R)); threading.Thread(target=srv.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--disable-renderer-backgrounding', '--disable-background-timer-throttling', '--disable-backgrounding-occluded-windows'])
    c = b.new_context(viewport={'width': 960, 'height': 540}); err = []; G = []
    for n in 'AO':
        g = c.new_page(); g.on('console', lambda m, n=n: err.append(n + m.text) if m.type == 'error' or 'ERROR' in m.text else None); g.on('pageerror', lambda e, n=n: err.append(n + str(e)))
        g.goto('http://127.0.0.1:8766/?rete=locale'); g.wait_for_selector('#avvio', state='detached', timeout=180000); time.sleep(5); G.append(g)
    A, O = G
    def clic(g, x, y, d=4): g.bring_to_front(); time.sleep(.5); g.mouse.move(x / 2, y / 2); g.mouse.down(); time.sleep(.4); g.mouse.up(); time.sleep(d)
    def foto(g, n): g.bring_to_front(); time.sleep(1.5); g.screenshot(path=f'{OUT}/on_{n}.png')
    clic(A, 390, 545); cod = None
    for i in range(30):
        cod = A.evaluate('FR.codice()')
        if cod: break
        time.sleep(1)
    print('stanza', cod); foto(A, 'apre')
    clic(O, 390, 625); foto(O, 'entra')
    for passo in sys.argv[2:]:   # es. O:960,540  O:=TESTO  F:A,nome  W:10
        k, v = passo.split(':', 1)
        if k == 'W': time.sleep(float(v))
        elif k == 'F': foto(A if v[0] == 'A' else O, v[2:])
        elif v[0] == '=': (A if k == 'A' else O).keyboard.type(v[1:].replace('COD', cod), delay=120); time.sleep(1)
        else: clic(A if k == 'A' else O, *[float(x) for x in v.split(',')])
    print('errori', len(err), err[:6]); b.close()
