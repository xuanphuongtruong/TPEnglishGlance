"""Cắt icon cho iOS, Android, cửa hàng từ store/TPEnglishGlance.png.

    python tool/build_icons.py        (cần Pillow, numpy)
"""
import glob
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
SRC = Image.open(ROOT / 'store/TPEnglishGlance.png').convert('RGB')

# Tâm và bán kính của hình vẽ trong ảnh gốc (đo tay). Đổi ảnh thì đo lại.
CX, CY, RADIUS = 702, 609, 577


def extended(pad):
    """Nối nền ra ngoài mép ảnh: khớp một mặt màu trơn theo nền ở viền ảnh, hòa dần vào ảnh gốc."""
    a = np.asarray(SRC).astype(float)
    h, w, _ = a.shape

    def basis(x, y):
        # Kẹp tọa độ để màu không vọt đi khi ra xa ảnh.
        x, y = (np.clip(v, -.12, 1.12) * 2 - 1 for v in (x / w, y / h))
        return np.stack([x**i * y**j for i in range(5) for j in range(5 - i)], -1)

    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum.reduce([xx, yy, w - 1 - xx, h - 1 - yy])
    ring = (edge < 26) & ((xx + yy) % 7 == 0)
    coef, *_ = np.linalg.lstsq(basis(xx[ring], yy[ring]), a[ring], rcond=None)

    size = w + 2 * pad
    out = np.zeros((size, size, 3))
    for r in range(0, size, 200):  # từng dải cho đỡ tốn bộ nhớ
        gy, gx = np.mgrid[r:min(r + 200, size), 0:size]
        out[r:r + 200] = basis(gx - pad, gy - pad) @ coef
    # Mép ảnh lệch bao nhiêu so với mặt màu thì cộng phần lệch đó ra ngoài rồi giảm dần: không còn vệt.
    diff = np.pad(a - out[pad:pad + h, pad:pad + w], ((pad, pad), (pad, pad), (0, 0)), mode='edge')
    g = np.arange(size)
    d1 = np.maximum(np.maximum(pad - g, g - (pad + w - 1)), 0)
    dist = np.hypot(d1[:, None], d1[None, :])
    out += diff * np.exp(-dist / 90)[..., None]
    return Image.fromarray(np.clip(out + .5, 0, 255).astype('uint8'))


PAD = 520
BIG = extended(PAD)


def square(half):
    """Ô vuông có tâm là tâm hình vẽ."""
    x, y = CX + PAD, CY + PAD
    return BIG.crop((x - half, y - half, x + half, y + half))


def save(img, size, path):
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


icon = square(640)
for f in glob.glob(str(ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png')):
    pt, scale = re.search(r'-([\d.]+)x[\d.]+@(\d)x', f).groups()
    save(icon, round(float(pt) * int(scale)), f)
for d, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    save(icon, px, RES / f'mipmap-{d}/ic_launcher.png')
save(icon, 512, ROOT / 'store/icon_512.png')

# Icon thích ứng Android: nền 108dp, máy cắt còn hình tròn 72dp. Hình vẽ nằm gọn trong 64dp.
save(square(round(RADIUS * 54 / 32)), 432, RES / 'drawable/ic_launcher_fg.png')
