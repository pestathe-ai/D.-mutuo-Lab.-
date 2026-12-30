"""Genera assets/icon/*.png dal modello Marchio dom (serve Playwright)."""
from playwright.sync_api import sync_playwright
CASA = '''<path d="M31 40 L54 24 L77 40 L77 82 Q77 85 74 85 L34 85 Q31 85 31 82 Z" fill="#FFF8F0"/>
<path d="M54 24 L77 40 L60 40 Q54 40 54 34 Z" fill="#F28C38"/>
<g fill="none" stroke="#1D3A8A" stroke-width="4" stroke-linecap="round">
<path d="M60 51 L43.5 75"/><circle cx="45" cy="54" r="4.2"/><circle cx="58.5" cy="72" r="4.2"/></g>
<circle cx="70" cy="73" r="3.6" fill="#F28C38"/>'''
def svg(bg, s=1024):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="{s}" height="{s}">{bg}{CASA}</svg>'
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={'width':1024,'height':1024})
    for nome, bg in [('icon','<rect width="108" height="108" fill="#1D3A8A"/>'),('foreground','')]:
        pg.set_content(f'<body style="margin:0;background:transparent">{svg(bg)}</body>')
        pg.locator('svg').screenshot(path=f'assets/icon/{nome}.png', omit_background=True)
    b.close()
