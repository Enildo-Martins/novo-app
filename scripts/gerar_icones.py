"""Gera os ícones do app Android a partir da imagem do usuário.

Uso: python scripts/gerar_icones.py src/mobile/assets/icone/icone.png src/mobile  (precisa do Pillow)
- mipmap-*/ic_launcher.png (ícone legado, cantos arredondados)
- mipmap-*/ic_launcher_foreground.png + mipmap-anydpi-v26/ic_launcher.xml (ícone adaptativo)
- drawable-*/ic_notificacao.png (silhueta branca, fundo transparente, exigida pelo Android)
- assets/icone/icone.png (cópia em PNG)
"""
import os
import sys

from PIL import Image, ImageDraw

origem, raiz = sys.argv[1], sys.argv[2]
res = os.path.join(raiz, "android", "app", "src", "main", "res")
img = Image.open(origem).convert("RGB")
w, h = img.size

# Cor de fundo = canto da imagem.
fundo = img.getpixel((5, 5))

# Recorte do desenho (pixels claros/saturados) para centralizar.
def eh_traco(p):
    r, g, b = p
    return max(r, g, b) - min(r, g, b) > 60 and max(r, g, b) > 120

px = img.load()
xs, ys = [], []
for y in range(0, h, 2):
    for x in range(0, w, 2):
        if eh_traco(px[x, y]):
            xs.append(x)
            ys.append(y)
caixa = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)
desenho = img.crop(caixa)

# Máscara do traço (para a notificação).
mascara = Image.new("L", desenho.size, 0)
dm, mp = desenho.load(), mascara.load()
for y in range(desenho.size[1]):
    for x in range(desenho.size[0]):
        r, g, b = dm[x, y]
        sat = max(r, g, b) - min(r, g, b)
        mp[x, y] = max(0, min(255, int((sat - 30) * 255 / 90)))


def quadrado_com(desenho_img, lado, ocupacao, cor_fundo):
    base = Image.new("RGBA", (lado, lado), cor_fundo)
    dw, dh = desenho_img.size
    escala = ocupacao * lado / max(dw, dh)
    nd = desenho_img.resize((max(1, round(dw * escala)), max(1, round(dh * escala))), Image.LANCZOS)
    base.paste(nd, ((lado - nd.size[0]) // 2, (lado - nd.size[1]) // 2), nd if nd.mode == "RGBA" else None)
    return base


desenho_rgba = desenho.convert("RGBA")
desenho_rgba.putalpha(mascara)

densidades = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
for nome, f in densidades.items():
    # Legado: 48dp, desenho em ~62% num quadrado arredondado.
    lado = round(48 * f)
    leg = quadrado_com(desenho_rgba, lado * 4, 0.62, fundo + (255,))
    m = Image.new("L", leg.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, leg.size[0] - 1, leg.size[1] - 1), radius=leg.size[0] // 5, fill=255)
    leg.putalpha(m)
    leg = leg.resize((lado, lado), Image.LANCZOS)
    pasta = os.path.join(res, f"mipmap-{nome}")
    os.makedirs(pasta, exist_ok=True)
    leg.save(os.path.join(pasta, "ic_launcher.png"))

    # Adaptativo: 108dp, desenho dentro da zona segura (~44% do lado).
    lado_a = round(108 * f)
    fg = quadrado_com(desenho_rgba, lado_a, 0.46, (0, 0, 0, 0))
    fg.save(os.path.join(pasta, "ic_launcher_foreground.png"))

    # Notificação: 24dp, silhueta branca.
    lado_n = round(24 * f)
    branco = Image.new("RGBA", desenho.size, (255, 255, 255, 0))
    branco.putalpha(mascara)
    noti = quadrado_com(branco, lado_n * 4, 0.92, (0, 0, 0, 0)).resize((lado_n, lado_n), Image.LANCZOS)
    pasta_d = os.path.join(res, f"drawable-{nome}")
    os.makedirs(pasta_d, exist_ok=True)
    noti.save(os.path.join(pasta_d, "ic_notificacao.png"))

anydpi = os.path.join(res, "mipmap-anydpi-v26")
os.makedirs(anydpi, exist_ok=True)
with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8") as arq:
    arq.write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n'
    )
values = os.path.join(res, "values")
with open(os.path.join(values, "cores_icone.xml"), "w", encoding="utf-8") as arq:
    arq.write(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">#{fundo[0]:02X}{fundo[1]:02X}{fundo[2]:02X}</color>\n'
        '    <color name="cor_notificacao">#2EC4B6</color>\n'
        '</resources>\n'
    )

assets = os.path.join(raiz, "assets", "icone")
os.makedirs(assets, exist_ok=True)
img.save(os.path.join(assets, "icone.png"))
print("fundo", fundo, "caixa", caixa)
