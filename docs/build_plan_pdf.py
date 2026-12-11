"""Genera docs/Plan_desarrollo_app.pdf a partir de docs/PLAN.md.

Uso: python docs/build_plan_pdf.py   (requiere `pip install markdown` y Playwright con Chromium)
"""
import pathlib
import subprocess
import sys

import markdown

DOCS = pathlib.Path(__file__).resolve().parent
SRC = DOCS / "PLAN.md"
OUT_HTML = DOCS / "plan.html"
OUT_PDF = DOCS / "Plan_desarrollo_app.pdf"

CSS = """
@import url('https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,400;9..40,600;9..40,700&family=Playfair+Display:wght@700&display=swap');
@page { size: A4; margin: 30mm 18mm 22mm 18mm; }
:root { --green:#1d6b52; --ink:#1f2a2a; --soft:#eef5f1; --muted:#5d6b68; }
body { font-family:'DM Sans',sans-serif; color:var(--ink); font-size:9.8pt; line-height:1.45; margin:0; }
h1, h2 { font-family:'Playfair Display',serif; font-weight:700; letter-spacing:-0.01em; line-height:1.08; margin:0 0 10pt; }
h1 { font-size:33pt; }
h2 { font-size:28pt; break-before:page; }
h2 + p, h1 + p { font-size:11.6pt; color:#3c4746; margin-bottom:16pt; }
h3 { font-size:11.5pt; margin:13pt 0 3pt; }
p { margin:0 0 7pt; }
table { width:100%; border-collapse:collapse; margin:6pt 0 12pt; font-size:9pt; break-inside:avoid; }
th { background:var(--green); color:#fff; text-align:left; padding:8pt 10pt; font-weight:600; }
td { padding:6pt 9pt; vertical-align:top; border-bottom:1px solid #dfe7e3; }
tr:nth-child(even) td { background:#f3f8f5; }
td:first-child { width:24%; }
blockquote { background:#e5f1ea; border-radius:10pt; margin:12pt 0; padding:12pt 16pt; break-inside:avoid; }
blockquote p { margin:0; }
blockquote strong:first-child { display:block; font-size:11.5pt; margin-bottom:3pt; }
em { color:var(--muted); font-style:normal; font-size:8.8pt; display:block; }
"""

HEADER = ('<div style="width:100%;font-family:DM Sans,sans-serif;font-size:7.5pt;font-weight:700;'
          'color:#1d6b52;padding:0 18mm;letter-spacing:.04em">APP DE ENTRENAMIENTO'
          '<div style="border-bottom:1px solid #dfe7e3;margin-top:6pt"></div></div>')
FOOTER = ('<div style="width:100%;font-family:DM Sans,sans-serif;font-size:7.5pt;color:#5d6b68;padding:0 18mm">'
          '<div style="border-top:1px solid #dfe7e3;padding-top:6pt;display:flex;justify-content:space-between">'
          '<span>Plan comercial y de desarrollo</span>'
          '<span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div></div>')


def main() -> None:
    md = SRC.read_text(encoding="utf-8")
    body = markdown.markdown(md, extensions=["tables"])
    html = f'<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><style>{CSS}</style></head><body>{body}</body></html>'
    OUT_HTML.write_text(html, encoding="utf-8")
    script = f"""
const {{ chromium }} = require('playwright');
(async () => {{
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.goto('file://{OUT_HTML}', {{ waitUntil: 'networkidle' }});
  await p.pdf({{ path: '{OUT_PDF}', format: 'A4', printBackground: true, displayHeaderFooter: true,
    headerTemplate: {HEADER!r}, footerTemplate: {FOOTER!r},
    margin: {{ top: '30mm', bottom: '22mm', left: '18mm', right: '18mm' }} }});
  await b.close();
}})();
"""
    subprocess.run(["node", "-e", script], check=True)
    OUT_HTML.unlink()
    print(f"PDF generado: {OUT_PDF}")


if __name__ == "__main__":
    sys.exit(main())
