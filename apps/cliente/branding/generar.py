"""Genera el icono provisional y la imagen de la pantalla de inicio.

Dibujo propio (un cuaderno con cinta de marcapáginas) con los colores de la
app. Para usar otro icono, sustituye los PNG de esta carpeta y ejecuta
`dart run flutter_launcher_icons` y `dart run flutter_native_splash:create`
en apps/cliente.

Uso: python3 branding/generar.py   (desde apps/cliente; necesita Pillow)
"""

from pathlib import Path

from PIL import Image, ImageDraw

INK = (0x21, 0x1B, 0x17)
PAPER = (0xF7, 0xF4, 0xEE)
ORANGE = (0xFF, 0x4C, 0x13)
LINE = (0xC9, 0xBE, 0xB1)

S = 4  # sobremuestreo para bordes suaves
OUT = Path(__file__).parent


def notebook(size: int, scale: float) -> Image.Image:
    """Cuaderno centrado en un lienzo transparente; `scale` = alto relativo."""
    n = size * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    h = n * scale
    w = h * 0.78
    x0, y0 = (n - w) / 2, (n - h) / 2
    r = w * 0.09
    # Página
    d.rounded_rectangle([x0, y0, x0 + w, y0 + h], radius=r, fill=PAPER)
    # Lomo
    d.rectangle([x0 + w * 0.17, y0, x0 + w * 0.17 + w * 0.035, y0 + h], fill=LINE)
    # Renglones: series anotadas
    lx = x0 + w * 0.32
    for i, frac in enumerate([0.52, 0.52, 0.28]):
        y = y0 + h * (0.42 + i * 0.15)
        t = h * 0.045
        d.rounded_rectangle([lx, y, lx + w * frac, y + t], radius=t / 2, fill=INK)
    # Marca de serie hecha
    cx, cy, k = x0 + w * 0.74, y0 + h * 0.735, h * 0.065
    d.line(
        [(cx - k, cy), (cx - k * 0.3, cy + k * 0.7), (cx + k, cy - k * 0.8)],
        fill=ORANGE, width=int(h * 0.05), joint="curve",
    )
    # Cinta del marcapáginas
    bx, bw = x0 + w * 0.66, w * 0.16
    by = y0 + h * 0.27
    d.polygon(
        [(bx, y0 - h * 0.02), (bx + bw, y0 - h * 0.02), (bx + bw, by),
         (bx + bw / 2, by - bw * 0.45), (bx, by)],
        fill=ORANGE,
    )
    return img.resize((size, size), Image.LANCZOS)


def flat(fg: Image.Image, bg) -> Image.Image:
    base = Image.new("RGB", fg.size, bg)
    base.paste(fg, mask=fg)
    return base


# Icono completo (iOS no admite transparencia)
flat(notebook(1024, 0.62), INK).save(OUT / "icono.png")
# Primer plano del icono adaptable de Android. flutter_launcher_icons ya lo
# reduce al 68 % (margen del 16 %), que coincide con la zona segura.
notebook(1024, 0.60).save(OUT / "icono_primer_plano.png")
# Pantalla de inicio: el icono con esquinas redondeadas sobre el papel
icon = flat(notebook(1024, 0.62), INK).resize((512, 512), Image.LANCZOS)
mask = Image.new("L", (512 * S, 512 * S), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 512 * S, 512 * S], radius=115 * S, fill=255)
splash = Image.new("RGBA", (768, 768), (0, 0, 0, 0))
splash.paste(icon, (128, 128), mask.resize((512, 512), Image.LANCZOS))
splash.save(OUT / "inicio.png")
# Android 12+: el sistema recorta un círculo de 2/3 del lado sobre el
# color icon_background_color
notebook(1024, 0.44).save(OUT / "inicio_android12.png")
