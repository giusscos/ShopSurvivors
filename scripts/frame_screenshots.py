#!/usr/bin/env python3
"""Frame raw simulator captures with a localized caption for the App Store.

    python3 scripts/frame_screenshots.py <raw folder> metadata/1.1

Raw files are <raw>/<language>/<iphone|duo|ipad>_<1-6>.png, taken on an iPhone 18 Pro Max (2868x1320),
an open iPhone Duo (2853x2007) and an iPad Pro 13-inch (2752x2064). Start the scenes with the -demoShot launch arguments (see DemoMode.swift).
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

F = "/System/Library/Fonts/"
LATIN = (F + "SFNSRounded.ttf", 0)
FONTS = {"ja": (F + "ヒラギノ角ゴシック W8.ttc", 0), "ko": (F + "AppleSDGothicNeo.ttc", 14),
         "zh-Hans": (F + "Hiragino Sans GB.ttc", 2), "zh-Hant": (F + "STHeiti Medium.ttc", 0)}
FOLDERS = {"en": ["en-US"], "es": ["es-ES", "es-MX"], "fr": ["fr-FR"], "de": ["de-DE"]}
SIZE = {"iphone": (2868, 1320), "duo": (2853, 2007), "ipad": (2752, 2064)}
# App Store Connect scales the "Face ID (large display)" set to every other iPhone size.
EXPORT = {"iphone": (2778, 1284)}
COLORS = ["#0E7C7B", "#D9572B", "#6B3FA0", "#1F6FB2", "#3A1F78", "#2E8B4F"]
CAPTIONS = {
    "en": ["Save your friend's wallet!", "Four stores. Zero mercy.", "Level up. Fight back.", "Drop a LURE. Slip away.", "Survive the Midnight Mall", "Make it to closing time"],
    "es": ["¡Salva la cartera de tu amiga!", "Cuatro tiendas. Cero piedad.", "Sube de nivel y contraataca", "Suelta un CEBO y escapa", "Sobrevive al Mall de Medianoche", "Aguanta hasta el cierre"],
    "fr": ["Sauve le portefeuille de ton amie !", "Quatre magasins. Zéro pitié.", "Monte de niveau et riposte", "Pose un LEURRE et file", "Survis au Mall de Minuit", "Tiens jusqu'à la fermeture"],
    "de": ["Rette den Geldbeutel deiner Freundin!", "Vier Läden. Keine Gnade.", "Steig auf und wehr dich", "KÖDER legen und entwischen", "Überlebe die Mitternachts-Mall", "Halte durch bis Ladenschluss"],
    "it": ["Salva il portafoglio della tua amica!", "Quattro negozi. Zero pietà.", "Sali di livello e reagisci", "Lancia un'ESCA e scappa", "Sopravvivi al Mall di Mezzanotte", "Resisti fino alla chiusura"],
    "pt-BR": ["Salve a carteira da sua amiga!", "Quatro lojas. Zero piedade.", "Suba de nível e reaja", "Solte uma ISCA e escape", "Sobreviva ao Shopping da Meia-Noite", "Aguente até a loja fechar"],
    "ja": ["友だちの財布を守れ！", "4つの店、容赦なし", "レベルアップで反撃", "おとりを置いて逃げろ", "真夜中のモールを生き残れ", "閉店まで耐えきれ"],
    "ko": ["친구의 지갑을 지켜라!", "네 개의 매장, 자비는 없다", "레벨 업하고 반격하라", "미끼를 놓고 빠져나가라", "한밤의 쇼핑몰에서 살아남아라", "문 닫을 때까지 버텨라"],
    "zh-Hans": ["守住朋友的钱包！", "四家店，毫不留情", "升级强化，奋起反击", "放下诱饵，趁机脱身", "在午夜商场活下去", "坚持到打烊"],
    "zh-Hant": ["守住朋友的錢包！", "四家店，毫不留情", "升級強化，奮起反擊", "放下誘餌，趁機脫身", "在午夜商場活下去", "撐到打烊"],
}


def font(lang, size):
    path, index = FONTS.get(lang, LATIN)
    f = ImageFont.truetype(path, size, index=index)
    if lang not in FONTS:
        f.set_variation_by_axes([900 if a["name"] in (b"Weight", "Weight") else a["default"] for a in f.get_variation_axes()])
    return f


def frame(raw, lang, kind, n):
    W, H = SIZE[kind]
    shot = Image.open(raw / lang / f"{kind}_{n}.png").convert("RGB")
    if shot.height > shot.width:
        shot = shot.rotate(90, expand=True)
    assert shot.size == (W, H), shot.size
    out = Image.new("RGB", (W, H), COLORS[n - 1])
    d = ImageDraw.Draw(out)
    stripe = tuple(min(255, c + 14) for c in out.getpixel((0, 0)))
    for x in range(-H, W, 240):  # awning stripes
        d.polygon([(x, H), (x + 120, H), (x + 120 + H, 0), (x + H, 0)], fill=stripe)
    band = int(H * 0.17)
    w = int(W * (H - band) / H) - 40
    h = int(w * H / W)
    shot = shot.resize((w, h), Image.LANCZOS)
    x, y, r = (W - w) // 2, band, 56
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, h + r), r, fill=255)
    d.rounded_rectangle((x - 14, y - 14, x + w + 14, H + r), r + 14, fill="#121C26")
    out.paste(shot, (x, y), mask)
    text, size = CAPTIONS[lang][n - 1], int(band * 0.62)
    while d.textlength(text, font=font(lang, size)) > W * 0.92:
        size -= 4
    d.text((W // 2, (band - 14) // 2), text, font=font(lang, size), anchor="mm", fill="white", stroke_width=max(6, size // 14), stroke_fill="#121C26")
    return ImageOps.fit(out, EXPORT.get(kind, (W, H)), Image.LANCZOS)


if __name__ == "__main__":
    raw, dest = Path(sys.argv[1]), Path(sys.argv[2])
    for lang in (sys.argv[3:] or CAPTIONS):
        for kind in SIZE:
            for n in range(1, 7):
                image = frame(raw, lang, kind, n)
                for folder in FOLDERS.get(lang, [lang]):
                    path = dest / folder / "screenshots" / f"{kind}_{n}.png"
                    path.parent.mkdir(parents=True, exist_ok=True)
                    image.quantize(256, dither=Image.Dither.NONE).convert("RGB").save(path, optimize=True)
        print(lang, "done")
