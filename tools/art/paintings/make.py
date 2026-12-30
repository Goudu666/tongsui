"""画架上高手画的那几张：拿游戏自己的场景截图（tools/shots/scene3d.gd）改成油画。
先按各向异性的 Kuwahara 把细碎的抹成一块一块的笔触，再顺着明暗的走向压一层鬃毛印子。
  PYTHONPATH=<装 opencv 的地方> python3 tools/art/paintings/make.py 截图.png x,y,宽 出图.jpg
"""
import sys
import cv2
import numpy as np

W, H = 512, 388          # 画纸 0.250 × 0.190（gear3d.gd 的 PAPER）


def flow(gray, s=3.0):
    gx = cv2.Sobel(gray, cv2.CV_32F, 1, 0, ksize=3)
    gy = cv2.Sobel(gray, cv2.CV_32F, 0, 1, ksize=3)
    e, f, g = (cv2.GaussianBlur(q, (0, 0), s) for q in (gx * gx, gx * gy, gy * gy))
    return 0.5 * np.arctan2(2 * f, e - g) + np.pi / 2      # 顺着边走的方向


def kuwahara(im, r):
    """八个扇面里挑最平的那几个加权：边留着，里头抹平"""
    h, w = im.shape[:2]
    y, x = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    a, d = np.arctan2(y, x), np.hypot(x, y)
    num, den = np.zeros_like(im), np.zeros((h, w, 1), np.float32)
    for i in range(8):
        off = np.angle(np.exp(1j * (a - i * np.pi / 4)))
        k = np.exp(-(off / 0.45) ** 2) * np.exp(-(d / (0.6 * r)) ** 2) * (d <= r)
        k = (k / k.sum()).astype(np.float32)
        m = cv2.filter2D(im, -1, k, borderType=cv2.BORDER_REFLECT)
        v = (cv2.filter2D(im * im, -1, k, borderType=cv2.BORDER_REFLECT) - m * m).clip(0).sum(2, keepdims=True)
        q = 1.0 / (1e-5 + v) ** 3.0
        num += m * q
        den += q
    return num / den


def main(src, box, out):
    x, y, w = (int(v) for v in box.split(","))
    im = cv2.imread(src)[y:y + round(w * H / W), x:x + w]
    im = cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    for r in (5, 4):
        im = kuwahara(im, r)
    gray = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY)
    th = flow(gray)
    rng = np.random.default_rng(7)
    hair = rng.normal(0, 1, (H, W)).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    acc = np.zeros_like(hair)
    for s in range(-9, 10):      # 顺着走向把噪点拉成鬃毛
        acc += cv2.remap(hair, xx + np.cos(th).astype(np.float32) * s, yy + np.sin(th).astype(np.float32) * s, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
    acc = acc / acc.std()
    ridge = cv2.Sobel(acc, cv2.CV_32F, 1, 1, ksize=3)
    im *= (1 + 0.045 * acc + 0.02 * ridge / ridge.std())[..., None]
    hsv = cv2.cvtColor(im.clip(0, 1), cv2.COLOR_BGR2HSV)
    hsv[..., 1] = (hsv[..., 1] * 1.10).clip(0, 1)
    im = cv2.cvtColor(hsv, cv2.COLOR_HSV2BGR)
    cv2.imwrite(out, (im * 255).clip(0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 88])


if __name__ == "__main__":
    main(*sys.argv[1:4])
