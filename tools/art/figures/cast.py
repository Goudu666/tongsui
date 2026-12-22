"""谁穿什么、什么头发。改长相、换衣服都在这里。"""
import numpy as np

import face as F
import folds as D
import head as H
import locks as L
import wear as W
from body import Body
from fig import Fig
from sdf import V, blob, smax, step

CAST = {}


def who(name):
    def deco(f):
        CAST[name] = f
        return f
    return deco



QH = dict(hair="#2F3E68", hair_dark="#141629", shine="#7FA6D6")
MH = dict(hair="#6A2838", hair_dark="#260F1A", shine="#E08A98")
QG = dict(hair="#A9ABB4", hair_dark="#5C5E6C", shine="#E4E6EA")


def open_front(b, w, spread=1.0):
    """敞开的前襟。w 是胸口那儿半宽（米）。"""
    return W.opening(b, [[-0.9, -w * 1.9 * spread, w * 2.1 * spread], [-0.3, -w * 1.35 * spread, w * 1.45 * spread], [0.1, -w, w * 1.08], [0.55, -w * .95, w], [0.8, -w * 1.2, w * 1.25], [1.0, -w * 1.5, w * 1.5], [1.2, -w * 1.7, w * 1.7]])


def shirt_collar(g, slot="inner", open_=0.16, tip=0.028):
    W.ring_collar(g, slot, [[-0.008, 1.10, 0.0], [0.026, 1.06, 0.0], [0.030, 1.16, 0.0], [0.000, 1.38, 0.004, 1.0]], "spine_neck", open_=open_, tip=tip)


def tie(g, slot="accent", low=0.44):
    b = g.b
    y = b.y
    inn = b.torso(lambda v: 0.008)
    g.panel(inn, [[-0.010, y(1.00)], [0.010, y(1.00)], [0.014, y(0.93)], [0.022, y(low + .08)], [0.002, y(low)], [-0.018, y(low + .08)], [-0.010, y(0.93)]], slot, "torso", 0.004, 0.004)
    g.panel(inn, [[-0.017, y(1.035)], [0.017, y(1.035)], [0.010, y(0.965)], [-0.010, y(0.965)]], slot, "torso", 0.007, 0.006)


def pockets(g, solid, slot, pts, w, h, flap=True, kind="top"):
    for x, y in pts:
        g.panel(solid, [[x - w, y - h], [x + w, y - h], [x + w, y + h], [x - w, y + h]], slot, kind, 0.001, 0.003)
        if flap:
            g.panel(solid, [[x - w * 1.06, y + h * .35], [x, y + h * .15], [x + w * 1.06, y + h * .35], [x + w * 1.06, y + h * 1.08], [x - w * 1.06, y + h * 1.08]], slot, kind, 0.004, 0.003)


def arm_stripe(g, solid, slot, x, w, a, c):
    b = g.b
    for n in "lr":
        g.seam(solid, [[x, a * b.upper], [x, b.upper], [x, b.upper + c * b.fore]], w, slot, "arm_" + n, 0.0015, W.side_frame(b, n))


def leg_stripe(g, f, slot, x, w, a=0.06, c=0.86):
    b = g.b
    for n in "lr":
        g.seam(f, [[x, a * b.thigh], [x, b.thigh], [x, b.thigh + c * b.shin]], w, slot, "bottom", 0.0015, W.side_frame(b, n, "leg"))


# ================================================================ 小满
@who("qing_childhood")
def qing_childhood():
    """横条短袖，短裤，斜挎一只军绿书包，白球鞋。"""
    b = Body(1.12, 0.127, kid=True, legs=0.445)
    g = Fig(b)
    W.skin(g, arms=True, legs=True)
    solid = W.jacket_solid(b, lambda v: 0.013 + 0.006 * step(0.4, -0.1, v), 0.0, W.SHORT)
    pitch = 0.058
    W.top(g, solid, None, hem=0.0, slot="stripe", tris=2200, res=0.0048, pat=lambda v: v[:, 1] / pitch, scoop=0.24)
    D.jacket(g, solid, "stripe", hem=0.0, keep=None, waist=0.7, k=0.8)
    D.sleeve(g, solid, "stripe", k=0.8, long=False)
    D.armscye(g, solid)
    D.band(g, "accent", 0.006, 0.003, base=-0.016, drop=0.24, flare=0.004, ribs=40, under=b.coat)
    f = W.trousers(g, W.SHORTS, top_=0.16, tris=1300)
    D.trousers(g, f, short=True)
    leg_stripe(g, f, "paper", 0.0, 0.010, 0.1, -0.28)
    W.socks(g, 1.62)
    W.shoes(g, "sneaker")
    # 书包带从左肩斜到右胯
    front = [[0.058, b.y(0.98)], [0.020, b.y(0.66)], [-0.050, b.y(0.22)], [-0.082, b.y(0.0)]]
    g.seam(solid, front, 0.017, "extra", "torso", 0.004)
    back = (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))
    g.seam(solid, front, 0.017, "extra", "torso", 0.004, back)
    o = V(-b.hips - 0.030, b.y(-0.10), -0.012)
    bag = lambda P: np.linalg.norm(np.maximum(np.abs(P - o) - V(0.016, 0.050, 0.060), 0), axis=1) - 0.012
    g.add(bag, o - 0.10, o + 0.10, "extra", "torso", 260, 0.006)
    fr = (V(0, 0, 0), V(0, 0, 1), V(0, 1, 0), V(1, 0, 0))
    g.panel(bag, [[o[2] - .062, o[1] - .005], [o[2] + .062, o[1] - .005], [o[2] + .062, o[1] + .055], [o[2] - .062, o[1] + .055]], "extra2", "torso", 0.002, 0.004, fr)
    h = H.Hair(5)
    H.boy_kid(h)
    return g, F.face("kid", False), h, {}, dict(weave=dict(bottom="denim"), pal=dict(QH, top="#F6F1E6", stripe="#F6F1E6", accent="#0FA594", bottom="#2E3450", shoes="#2E3450", sole="#F6F1E6", extra="#5E6B45", extra2="#4C5838", socks="#F6F1E6"))


@who("qing_teen")
def qing_teen():
    """校服敞着穿：藏青运动服，肩上一片白，青边；领子立着，裤脚收口。"""
    b = Body(1.52, 0.1165, legs=0.515)
    g = Fig(b)
    W.skin(g)
    inn = W.inner(g, "inner")
    D.pullover(g, inn, "inner")
    solid = W.jacket_solid(b, lambda v: 0.020 + 0.010 * step(0.35, 0.0, v), -0.10, W.LOOSE)
    hole = open_front(b, 0.036)
    W.top(g, solid, hole, hem=-0.10, tris=3600)
    D.jacket(g, solid, "top", hem=-0.10, keep=hole, waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    y = b.y
    for sg in (1, -1):
        p = [[0.058, 1.00], [0.120, .93], [0.128, .74], [0.050, .66], [0.044, .80]]
        g.panel(solid, [[sg * a, y(c)] for a, c in p], "paper", "top", 0.001, 0.0025, line=0.25)
        g.seam(solid, [[sg * 0.128, y(.735)], [sg * 0.046, y(.650)]], 0.010, "accent", "top", 0.003)
        # 拉链
        g.seam(solid, [[sg * 0.040, y(0.62)], [sg * 0.040, y(0.10)], [sg * 0.044, y(-0.08)]], 0.006, "metal" if sg > 0 else "ink", "top", 0.001)
        pocket = [[sg * 0.072, y(0.05)], [sg * 0.098, y(0.24)]]
        g.seam(solid, pocket, 0.008, "accent", "top", 0.001)
    back = (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))
    g.panel(solid, [[-.118, y(.94)], [.118, y(.94)], [.124, y(.72)], [0, y(.60)], [-.124, y(.72)]], "paper", "top", 0.001, 0.0025, back, line=0.25)
    g.seam(solid, [[-.124, y(.715)], [0, y(.595)], [.124, y(.715)]], 0.010, "accent", "top", 0.003, back)
    arm_stripe(g, solid, "paper", 0.004, 0.017, 0.16, 0.80)
    arm_stripe(g, solid, "accent", -0.015, 0.006, 0.16, 0.80)
    W.cuffs(g, "trim", 1.93, 1.16, 0.10)
    D.collar(g, solid, "top", stand=0.040, fall=0.030, gap=0.012, open_=0.62, front=0.75, sag=0.20, spread=0.006, edge="accent")
    D.band(g, "inner", 0.006, 0.003, base=-0.014, drop=0.24, flare=0.004, under=inn)
    f = W.trousers(g, W.BAGGY)
    D.trousers(g, f)
    leg_stripe(g, f, "paper", 0.004, 0.015)
    leg_stripe(g, f, "accent", -0.013, 0.006)
    W.shoes(g, "sneaker")
    h = H.Hair(7)
    h.cap(H.hairline(46, 32, -10, -36), k=1.045)
    L.boy(L.Cut(h), "boy_long")
    return g, F.face("man", False, 0.90), h, {}, dict(pal=dict(QH, top="#333A57", trim="#242840", inner="#F6F1E6", accent="#0FA594", bottom="#333A57", shoes="#F6F1E6", sole="#0FA594"))


@who("qing_young")
def qing_young():
    """二十来岁：藏青呢子短大衣敞着，青毛衣露一圈白 T，水洗牛仔裤，帆布鞋。日常衣服，靠剪裁好看。"""
    b = Body(1.72, 0.1135, legs=0.525)
    g = Fig(b)
    W.skin(g)
    inn = W.inner(g, "accent", 0.010, pat=W.knit())
    D.pullover(g, inn, "accent")
    keys = b.torso_keys()
    p = b.hips
    hem = -0.44
    keys = [[b.y(hem - .1), p * 1.34, p * 1.18, p * 1.20, 0, -0.005, 2.2], [b.y(-0.2), p * 1.23, p * 1.07, p * 1.09, 0, -0.004, 2.2], [b.y(0.02), p * 1.10, p * 0.82, p * 0.98, 0, -0.004, 2.3]] + keys[3:]
    solid = W.jacket_solid(b, lambda v: 0.020, hem, W.SLIM, keys, shoulder=0.6)
    hole = open_front(b, 0.046)
    W.top(g, solid, hole, hem=hem, tris=6000)
    D.jacket(g, solid, hem=hem, keep=hole)
    D.sleeve(g, solid)
    D.armscye(g, solid)
    D.hem_stitch(g, solid, hem + .035, keep=hole)
    y = b.y
    W.lapel(g, solid, [[0.050, y(0.40)], [0.056, y(0.74)], [0.064, y(1.00)], [0.104, y(0.985)], [0.128, y(0.88)], [0.100, y(0.845)], [0.116, y(0.79)]], "trim", edge="paper")
    # 胸口一个插袋，领子上一枚小别针，袖口一道翻边、一粒扣
    g.panel(solid, [[-0.128, y(0.70)], [-0.088, y(0.72)], [-0.088, y(0.685)], [-0.128, y(0.665)]], "trim", "top", 0.002, 0.003, edge="paper")
    W.buttons(g, solid, [(0.086, y(0.93))], 0.0065, "metal")
    W.cuffs(g, "trim", 1.88, 1.16, 0.13)
    D.collar(g, solid, "trim", open_=0.78, edge="paper")
    D.band(g, "inner", 0.012, 0.002, drop=0.24, flare=0.004)
    D.band(g, "accent", 0.004, 0.004, base=-0.014, drop=0.24, flare=0.004, ribs=52, under=inn)
    W.buttons(g, solid, [(0.060, y(0.28)), (0.062, y(0.08)), (0.066, y(-0.12))], 0.0085, "trim")
    for sg in (1, -1):
        g.panel(solid, [[sg * 0.080, y(0.03)], [sg * 0.140, y(0.06)], [sg * 0.140, y(-0.02)], [sg * 0.080, y(-0.05)]], "trim", "top", 0.002, 0.003, edge="paper")
    back = (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))
    g.seam(solid, [[0, y(0.02)], [0.002, y(hem + .02)]], 0.006, "ink", "top", 0.001, back)
    D.trousers(g, W.trousers(g, W.TAPER))
    W.shoes(g, "sneaker")
    h = H.Hair(3)
    h.cap(H.hairline(46, 32, -10, -36), k=1.045)
    L.boy(L.Cut(h))
    return g, F.face("man", False, 0.96), h, {}, dict(weave=dict(top="wool", trim="wool", accent="knit", bottom="denim"), pal=dict(QH, top="#333850", trim="#454C69", inner="#F6F1E6", accent="#12917F", bottom="#5F7595", shoes="#E9E3D6", sole="#F6F1E6", paper="#6E7896"))


@who("qing_middle")
def qing_middle():
    """中年：旧皮夹克，青毛衣，衬衫领翻在外头，直筒裤。肩宽了，肚子起来一点。"""
    b = Body(1.70, 0.1155, build=1.10, belly=0.010, legs=0.505, shoulder=1.04)
    g = Fig(b)
    W.skin(g)
    inn = W.inner(g, "accent", 0.012, pat=W.knit())
    D.pullover(g, inn, "accent")
    solid = W.jacket_solid(b, lambda v: 0.022 + 0.008 * step(0.4, 0.15, v), 0.04, W.LOOSE, shoulder=0.4)
    W.top(g, solid, open_front(b, 0.050, 0.9), hem=0.04, slot="leather", tris=3600)
    D.jacket(g, solid, "leather", hem=0.04, keep=open_front(b, 0.050, 0.9), waist=1.0, k=1.0)
    D.sleeve(g, solid, "leather", k=1.0)
    D.armscye(g, solid)
    y = b.y
    t2 = b.torso(lambda v: 0.032)
    hole = open_front(b, 0.050, 0.9)
    band = W.cut(lambda P: np.maximum(np.maximum(t2(P), P[:, 1] - y(0.12)), y(0.02) - P[:, 1]), hole)
    g.add(band, V(-.24, y(0.0), -.2), V(.24, y(0.15), .24), "trim", "torso", 500, 0.0055)
    W.lapel(g, solid, [[0.054, y(0.62)], [0.066, y(1.00)], [0.112, y(0.965)], [0.134, y(0.82)]], "leather")
    D.collar(g, solid, "leather", fall=0.052, open_=0.80, edge="trim")
    D.collar(g, inn, "paper", stand=0.014, fall=0.030, gap=0.004, open_=0.30, tip=-0.55, point=1.30, sag=0.30, edge="shade")
    for sg in (1, -1):
        g.seam(solid, [[sg * 0.052, y(0.6)], [sg * 0.052, y(0.12)]], 0.006, "metal", "top", 0.001)
        g.seam(solid, [[sg * 0.088, y(0.22)], [sg * 0.128, y(0.42)]], 0.008, "metal", "top", 0.001)
    W.cuffs(g, "trim", 1.93, 1.18, 0.10)
    W.belt(g, "trim", 0.10, 0.018)
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "leather")
    h = H.Hair(9)
    h.cap(H.hairline(47, 34, -8, -34), k=1.045)
    L.boy(L.Cut(h, True, .24), "boy_short")
    return g, F.face("man", False, 1.0), h, {}, dict(weave=dict(leather="leather", accent="knit", bottom="cord"), pal=dict(QH, hair="#34343F", leather="#6B4636", trim="#3A2A2A", accent="#0C8577", bottom="#4A4852", shoes="#3A2620"))


@who("qing_old")
def qing_old():
    """老了：四个兜的中山装，前进帽，青围巾，布鞋。背弯了，肩塌了。"""
    b = Body(1.60, 0.1165, build=1.04, belly=0.014, hunch=0.030, legs=0.485, shoulder=0.94)
    g = Fig(b)
    W.skin(g)
    solid = W.jacket_solid(b, lambda v: 0.022 + 0.014 * step(0.4, -0.2, v), -0.24, W.LOOSE, shoulder=0.0)
    W.top(g, solid, None, hem=-0.24, tris=3600)
    D.jacket(g, solid, "top", hem=-0.24, keep=None, waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    y = b.y
    g.seam(solid, [[0.010, y(0.97)], [0.010, y(-0.23)]], 0.004, "ink", "top", 0.0015)
    W.buttons(g, solid, [(-0.004, y(v)) for v in (0.82, 0.60, 0.38, 0.16, -0.06)], 0.0075, "trim")
    pockets(g, solid, "top", [(0.074, y(0.66)), (-0.074, y(0.66))], 0.031, 0.030)
    pockets(g, solid, "top", [(0.082, y(0.10)), (-0.082, y(0.10))], 0.040, 0.044)
    D.collar(g, solid, "top", stand=0.024, fall=0.036, gap=0.006, open_=0.12, tip=-0.35, point=1.15, sag=0.12, edge="shade")
    W.scarf(g, "accent", 1.0, True, solid)
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "cloth", sole="paper")
    W.flat_cap(g, "trim")
    h = H.Hair(11)
    H.bald_sides(h)
    return g, F.face("old", False), h, {}, dict(weave=dict(top="wool", accent="knit", trim="wool"), pal=dict(QG, top="#4C5468", trim="#33384A", accent="#0FA594", bottom="#3B3A42", shoes="#1E1C24", paper="#E9E2D2", skin="#E9C2A6"))


# ================================================================ 阿蘅
@who("mei_childhood")
def mei_childhood():
    """白衬衫，梅红背带裙，两个羊角辫扎蝴蝶结。"""
    b = Body(1.06, 0.122, girl=True, kid=True, legs=0.445)
    g = Fig(b)
    W.skin(g, arms=True, legs=True)
    puff = [[-0.06, 1.1], [0.08, 1.85, 1.10], [0.30, 2.15, 1.10], [0.46, 1.95, 1.10], [0.54, 1.40, 1.05]]
    solid = W.jacket_solid(b, lambda v: 0.009, 0.15, puff)
    W.top(g, solid, None, hem=0.15, slot="inner", tris=1900, res=0.0046, scoop=0.16)
    D.jacket(g, solid, "inner", hem=0.15, keep=None, waist=0, k=0.7)
    D.sleeve(g, solid, "inner", k=0.7, long=False)
    D.armscye(g, solid, "inner")
    D.collar(g, solid, "inner", stand=0.008, fall=0.048, gap=0.003, open_=0.10, tip=-0.25, sag=0.16, edge="accent")
    y = b.y
    bib = b.torso(lambda v: 0.013)
    fb = lambda P: np.maximum(np.maximum(bib(P), P[:, 1] - y(0.66) + 0.25 * np.abs(P[:, 0]) * (P[:, 2] < 0)), y(0.20) - P[:, 1])
    g.add(fb, V(-.13, y(.18), -.13), V(.13, y(.70), .14), "top", "torso", 700, 0.005)
    for sg in (1, -1):
        for fr in (None, (V(0, 0, 0), V(1, 0, 0), V(0, 1, 0), V(0, 0, 1))):
            g.seam(solid, [[sg * 0.044, y(0.60)], [sg * 0.050, y(0.98)]], 0.020, "top", "torso", 0.004, fr)
    W.buttons(g, bib, [(0.042, y(0.58)), (-0.042, y(0.58))], 0.0065, "metal", "torso")
    f = W.skirt(g, 0.19, 1.62, "top", 12, 0.014, 0.30, tris=1900)
    D.pleats(g, f, "top", 12, 0.10, -0.19 / b.T, 15)
    W.belt(g, "accent", 0.25, 0.019, 0.022, None)
    W.socks(g, 1.55)
    W.shoes(g, "mary")
    h = H.Hair(21)
    H.girl_front(h, -36, kid=True)
    H.twin(h)
    tails = {}
    for sg, k in ((1, "tail_l"), (-1, "tail_r")):
        t = H.Hair(22 + sg)
        o = H.at(sg * 118, 26, 1.10)
        H.tail(t, o, [V(0, 0, 0), V(sg * .26, .16, -.10), V(sg * .50, -.14, -.12), V(sg * .52, -.62, -.04)], .20, 7, .15)
        tails[k] = (t, o)
        W.bow(g, tuple(o + V(sg * .05, .03, .03)), .22, "accent", sg * 0.5)
    return g, F.face("kid", True), h, tails, dict(weave=dict(top="cord"), pal=dict(MH, inner="#F6F1E6", top="#D42A48", accent="#E5264A", bottom="#D42A48", shoes="#8E1C32", sole="#2A1A20", socks="#F6F1E6"))


@who("mei_teen")
def mei_teen():
    """白短袖衬衫，藏青毛背心，梅红领结，百褶裙，长袜，高马尾。"""
    b = Body(1.46, 0.1135, girl=True, legs=0.525)
    g = Fig(b)
    W.skin(g, arms=True, legs=True, start=0.50)
    solid = W.jacket_solid(b, lambda v: 0.009, 0.10, [[-0.06, 1.05], [0.10, 1.72, 1.12], [0.45, 1.95, 1.12], [0.58, 2.05, 1.14]])
    W.top(g, solid, None, hem=0.10, slot="inner", tris=2000, res=0.0048, scoop=0.28)
    D.jacket(g, solid, "inner", hem=0.10, keep=None, waist=0, k=0.8)
    D.sleeve(g, solid, "inner", k=0.8, long=False)
    D.armscye(g, solid, "inner")
    y = b.y
    vest = b.torso(lambda v: 0.014)
    vv = W.opening(b, [[0.60, 0.0, 0.0], [0.62, -0.003, 0.003], [1.02, -0.052, 0.052], [1.2, -0.06, 0.06]])
    arms = [b.arm(n, [[-0.3, 2.2], [0.30, 2.4]]) for n in "lr"]

    def fv(P):
        d = np.maximum(vest(P), y(0.12) - P[:, 1])
        d = smx(d, -vv(P))
        for a in arms:
            d = smx(d, -a(P))
        return np.maximum(d, P[:, 1] - y(1.02))
    smx = lambda a, c: np.maximum(a, c)
    g.add(fv, V(-.17, y(.10), -.15), V(.17, y(1.06), .16), "top", "torso", 1500, 0.005)
    for sg in (1, -1):
        g.seam(vest, [[sg * 0.056, y(1.0)], [sg * 0.006, y(0.60)]], 0.006, "accent", "torso", 0.0025)
    g.seam(vest, [[-.13, y(.17)], [.13, y(.17)]], 0.006, "accent", "torso", 0.0025)
    D.collar(g, solid, "inner", stand=0.020, fall=0.040, gap=0.004, open_=0.20, tip=-0.55, point=1.30, sag=0.30, edge="shade")
    w = D.around(b)
    D.both(g, vest, w, [([(58, .62), (44, .52), (30, .47)], 18, "root", False), ([(74, .36), (56, .29), (38, .30)], 16, "root", True), ([(112, .62), (132, .50), (152, .46)], 20, "root", True)], "top", "torso", b.H / 1.7)
    # 领结
    c = V(0, y(0.955), 0.0)
    inn = b.torso(lambda v: 0.012)
    for sg in (1, -1):
        g.panel(inn, [[0, y(.955)], [sg * .040, y(1.0)], [sg * .046, y(.92)]], "accent", "torso", 0.006, 0.007)
        g.panel(inn, [[sg * .002, y(.95)], [sg * .020, y(.76)], [sg * .006, y(.78)]], "accent", "torso", 0.005, 0.004)
    g.panel(inn, [[-.008, y(.93)], [.008, y(.93)], [.008, y(.98)], [-.008, y(.98)]], "accent", "torso", 0.010, 0.006)
    f = W.skirt(g, 0.27, 1.42, "bottom", 18, 0.013, 0.24, tris=2600)
    D.pleats(g, f, "bottom", 18, 0.06, -0.27 / b.T, 15)
    W.socks(g, 1.14, "socks", 1.08)
    W.shoes(g, "mary")
    h = H.Hair(31)
    h.cap(H.hairline(46, 36, 6, -30), k=.985)
    o = H.at(180, 42, 1.08)
    c = L.Cut(h)
    L.girl(c, "ponytail")
    L.tied(c, .84)
    t = H.Hair(32)
    L.ponytail(L.Cut(t), o)
    W.bow(g, tuple(o + V(0, .06, -.06)), .26)
    W.clip(g)
    return g, F.face("girl", True, 0.94), h, {"tail_c": (t, o)}, dict(weave=dict(top="knit"), pal=dict(MH, inner="#F6F1E6", top="#333A57", accent="#E5264A", bottom="#2B304A", shoes="#3A2028", sole="#14121A", socks="#23253A"))


@who("mei_young")
def mei_young():
    """梅红短外套，米白高领，高腰阔腿裤，长发带弯。"""
    b = Body(1.66, 0.1100, girl=True, legs=0.535)
    g = Fig(b)
    W.skin(g)
    inn = W.inner(g, "inner", 0.007, pat=W.knit())
    D.pullover(g, inn, "inner", low=0.36)
    D.band(g, "inner", 0.046, 0.004, base=-0.016, drop=0.20, flare=0.006, ribs=44, roll=0.026, under=inn)
    solid = W.jacket_solid(b, lambda v: 0.018 + 0.010 * step(0.6, 0.35, v), 0.34, W.SLIM[:-1] + [[1.93, 1.10]], shoulder=0.7)
    W.top(g, solid, open_front(b, 0.044), hem=0.34, tris=3200)
    D.jacket(g, solid, "top", hem=0.34, keep=open_front(b, 0.044), waist=0, k=0.9)
    D.sleeve(g, solid, "top", k=0.9)
    D.armscye(g, solid)
    y = b.y
    W.lapel(g, solid, [[0.046, y(0.50)], [0.056, y(0.98)], [0.092, y(0.975)], [0.122, y(0.84)], [0.092, y(0.81)], [0.106, y(0.755)]], "trim", edge="inner")
    # 米白滚边：下摆一圈、口袋盖、前襟；左胸一朵小别针
    for sg in (1, -1):
        g.panel(solid, [[sg * 0.070, y(0.585)], [sg * 0.112, y(0.60)], [sg * 0.112, y(0.55)], [sg * 0.070, y(0.535)]], "trim", "top", 0.002, 0.003, edge="inner")
        g.seam(solid, [[sg * 0.047, y(0.50)], [sg * 0.047, y(0.36)]], 0.0035, "inner", "top", 0.001)
    W.buttons(g, solid, [(0.078, y(0.90))], 0.009, "metal")
    D.collar(g, solid, "trim", stand=0.022, fall=0.040, gap=0.012, open_=0.80, edge="inner")
    W.buttons(g, solid, [(0.060, y(0.44)), (-0.060, y(0.44)), (0.092, y(0.565)), (-0.092, y(0.565))], 0.0065)
    W.cuffs(g, "trim", 1.90, 1.12, 0.09)
    W.belt(g, "leather", 0.36, 0.011, 0.034)
    D.trousers(g, W.trousers(g, W.WIDE, top_=0.36, tris=2800), wide=True)
    W.shoes(g, "heel")
    h = H.Hair(41)
    h.cap(H.hairline(46, 32, -10, -44), k=1.045)
    c = L.Cut(h)
    L.girl(c, "long")
    L.mantle(c, .80)
    W.clip(g)
    c, r = b.head_c, b.hr
    for sg in (1, -1):
        W.tube(g, c + np.array([[sg * .90, -.40, -.06], [sg * .93, -.52, -.04], [sg * .92, -.66, -.04]]) * r, .035 * r, "metal", "head", line=0.3)
    return g, F.face("girl", True, 0.92), h, {}, dict(weave=dict(top="wool", trim="wool", inner="knit"), pal=dict(MH, top="#D8274A", trim="#A91A3A", inner="#F6F1E6", accent="#E5264A", bottom="#302D40", shoes="#2A1620", sole="#14121A", leather="#1E1A24"))


@who("mei_middle")
def mei_middle():
    """中年：驼色长风衣束着腰，梅红高领，头发盘低。"""
    b = Body(1.64, 0.1125, girl=True, build=1.08, legs=0.515, hip=1.04)
    g = Fig(b)
    W.skin(g, legs=True)
    inn = W.inner(g, "accent", 0.007)
    keys = b.torso_keys()
    p = b.hips
    keys = [[b.y(-1.02), p * 1.62, p * 1.30, p * 1.42, 0, -0.004, 2.1], [b.y(-0.5), p * 1.38, p * 1.10, p * 1.22, 0, -0.004, 2.1], [b.y(-0.1), p * 1.16, p * 0.90, p * 1.04, 0, -0.004, 2.2], [b.y(0.05), p * 1.08, p * 0.80, p * 0.94, 0, -0.004, 2.2]] + keys[3:]
    solid = W.jacket_solid(b, lambda v: 0.018, -1.02, W.SLIM, keys, shoulder=0.55)
    hole = W.opening(b, [[-1.1, 0.006, 0.030], [-0.4, 0.004, 0.016], [0.30, -0.002, 0.004], [0.42, -0.002, 0.004], [0.75, -0.030, 0.034], [1.0, -0.058, 0.058], [1.2, -0.07, 0.07]])
    W.top(g, solid, hole, hem=-1.02, tris=4300)
    D.jacket(g, solid, "top", hem=-1.02, keep=hole, waist=1.2, k=0.95)
    D.sleeve(g, solid, "top", k=0.95)
    D.armscye(g, solid)
    y = b.y
    W.lapel(g, solid, [[0.006, y(0.44)], [0.036, y(0.76)], [0.060, y(0.99)], [0.098, y(0.97)], [0.126, y(0.84)], [0.094, y(0.81)], [0.108, y(0.75)]], "trim")
    D.collar(g, solid, "top", stand=0.024, fall=0.046, gap=0.012, open_=0.80, edge="trim")
    D.band(g, "accent", 0.046, 0.004, base=-0.016, drop=0.20, flare=0.006, ribs=44, roll=0.026, under=inn)
    co = b.coat
    bf = lambda P: np.maximum(np.maximum(co(P) - 0.004, P[:, 1] - y(0.40)), y(0.31) - P[:, 1])
    g.add(bf, V(-.16, y(.28), -.16), V(.16, y(.43), .17), "trim", "torso", 500, 0.005)
    g.panel(co, [[-.024, y(.30)], [.014, y(.30)], [.014, y(.41)], [-.024, y(.41)]], "metal", "torso", 0.005, 0.005)
    g.panel(co, [[-.006, y(.33)], [-.030, y(.08)], [-.052, y(.10)], [-.020, y(.34)]], "trim", "skirt", 0.005, 0.004)
    W.buttons(g, solid, [(0.050, y(0.58)), (0.044, y(0.20)), (0.046, y(-0.06)), (-0.044, y(0.20)), (-0.046, y(-0.06))], 0.0078, "ink")
    W.cuffs(g, "trim", 1.88, 1.20, 0.09)
    W.socks(g, 1.05, "socks", 1.04)
    W.shoes(g, "heel")
    h = H.Hair(51)
    h.cap(H.hairline(46, 36, 6, -30), k=.985)
    c = L.Cut(h, True, .24)
    L.girl(c, "bun")
    L.tied(c, 1.62)
    H.bun(h, H.at(180, -8, 1.22), .34)
    W.clip(g)
    return g, F.face("girl", True, 0.96), h, {}, dict(weave=dict(top="wool", trim="wool", accent="knit"), pal=dict(MH, top="#C9A67A", trim="#A98456", accent="#D8274A", shoes="#4A2430", sole="#14121A", socks="#2A2632", bottom="#302D40"))


@who("mei_old")
def mei_old():
    """老了：梅红斜襟棉袄，墨边盘扣，银发髻，圆框眼镜，布鞋。"""
    b = Body(1.54, 0.1140, girl=True, build=1.16, belly=0.008, hunch=0.026, legs=0.485, shoulder=1.0)
    g = Fig(b)
    W.skin(g)
    solid = W.jacket_solid(b, lambda v: 0.027 + 0.014 * step(0.4, -0.2, v), -0.20, [[-0.06, 1.2], [0.10, 1.95, 1.12], [0.5, 2.0, 1.12], [0.95, 1.95, 1.10], [1.4, 2.0, 1.1], [1.90, 2.05]])
    W.top(g, solid, None, hem=-0.20, tris=3600)
    D.jacket(g, solid, "top", hem=-0.20, keep=None, waist=1.0, k=1.1)
    D.sleeve(g, solid, "top", k=1.1)
    D.armscye(g, solid)
    y = b.y
    edge = [[0.0, y(1.0)], [-0.030, y(0.90)], [-0.085, y(0.78)], [-0.118, y(0.62)], [-0.126, y(0.20)], [-0.138, y(-0.18)]]
    g.seam(solid, edge, 0.013, "ink", "top", 0.002)
    for i, (x, v) in enumerate([(-0.030, .90), (-0.088, .77), (-0.120, .50), (-0.128, .16)]):
        g.seam(solid, [[x - 0.018, y(v) + 0.006], [x + 0.034, y(v) - 0.006]], 0.008, "metal", "top", 0.004)
        W.buttons(g, solid, [(x - 0.014, y(v) + 0.005)], 0.0075, "metal")
    # 绗缝
    for k in range(1, 5):
        v = 0.78 - k * 0.19
        g.seam(solid, [[-0.10, y(v)], [0, y(v - .015)], [0.15, y(v)]], 0.0035, "trim", "top", 0.001)
    D.band(g, "top", 0.042, 0.005, base=-0.016, drop=0.16, flare=0.006, under=b.coat, edge="ink")

    W.cuffs(g, "ink", 1.93, 1.98, 0.04)
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "cloth", sole="paper")
    W.glasses(g, "metal", .245, .215, round_=2.0)
    h = H.Hair(61)
    H.pulled(h, (180, 24), front=True)
    H.bun(h, H.at(180, 26, 1.26), .32)
    W.clip(g, 66, 26)
    return g, F.face("old", True, 0.94), h, {}, dict(weave=dict(top="quilt"), pal=dict(hair="#B9B4BC", hair_dark="#6A6472", shine="#EFEAEE", top="#C6254A", trim="#96173A", accent="#E5264A", metal="#E0B455", bottom="#35323E", shoes="#1E1C24", paper="#E9E2D2", skin="#EAC5AC"))


# ================================================================ 街坊
# 街坊一律收着颜色：灰蓝、土褐、旧绿，青和梅只留给两位主角。衣服的颜色游戏里按人再换（stage3d._folk_look）。
FH = dict(hair="#2C2A34", hair_dark="#15141B", shine="#5D6470")


@who("folk_man")
def folk_man():
    """夹克、直筒裤的过路男人。"""
    b = Body(1.70, 0.115, build=1.04, belly=0.006, legs=0.51)
    g = Fig(b, 0.72)
    W.skin(g)
    inn = W.inner(g, "inner")
    D.pullover(g, inn, "inner")
    solid = W.jacket_solid(b, lambda v: 0.021, -0.02, W.LOOSE, shoulder=0.3)
    W.top(g, solid, open_front(b, 0.034, .8), hem=-0.02)
    D.jacket(g, solid, "top", hem=-0.02, keep=open_front(b, 0.034, .8), waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    y = b.y
    D.collar(g, solid, "top", fall=0.044, open_=0.66, sag=0.24, edge="trim")
    D.band(g, "inner", 0.006, 0.003, base=-0.014, drop=0.24, flare=0.004, under=inn)
    pockets(g, solid, "trim", [(0.086, y(0.22)), (-0.086, y(0.22))], 0.032, 0.026)
    W.cuffs(g, "trim", 1.93, 1.18, 0.09)
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "leather")
    h = H.Hair(71)
    h.cap(H.hairline(47, 34, -8, -34), k=1.05)
    L.boy(L.Cut(h, True, .24, lod=.5), "boy_short")
    return g, F.face("man", False, 1.0), h, {}, dict(weave=dict(bottom="denim"), pal=dict(FH, top="#5A6478", trim="#424A5C", inner="#D9D2C4", bottom="#3B3C46", shoes="#2A2428"))


@who("folk_worker")
def folk_worker():
    """工装：四个兜的蓝工作服，前进帽，解放鞋。"""
    b = Body(1.70, 0.115, build=1.06, legs=0.505)
    g = Fig(b, 0.72)
    W.skin(g)
    solid = W.jacket_solid(b, lambda v: 0.023 + 0.008 * step(0.3, -0.1, v), -0.16, W.LOOSE, shoulder=0.2)
    W.top(g, solid, None, hem=-0.16, scoop=0.28)
    D.jacket(g, solid, "top", hem=-0.16, keep=None, waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    y = b.y
    g.seam(solid, [[0.008, y(0.97)], [0.008, y(-0.15)]], 0.004, "ink", "top", 0.0015)
    W.buttons(g, solid, [(-0.004, y(v)) for v in (0.80, 0.56, 0.32, 0.08)], 0.0075, "trim")
    pockets(g, solid, "top", [(0.074, y(0.64)), (-0.074, y(0.64))], 0.032, 0.032)
    D.collar(g, solid, "top", stand=0.018, fall=0.046, gap=0.006, open_=0.26, tip=-0.55, point=1.30, sag=0.30, edge="shade")
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "sneaker")
    W.flat_cap(g, "top")
    h = H.Hair(73)
    H.bald_sides(h)
    return g, F.face("man", False, 1.04), h, {}, dict(weave=dict(top="denim"), pal=dict(FH, top="#3F5876", trim="#2C3F58", bottom="#38465C", shoes="#5C6448", sole="#C9C2B0"))


@who("folk_uncle")
def folk_uncle():
    """夏天的大爷：白背心、大裤衩、拖鞋，肚子腆着。"""
    b = Body(1.66, 0.118, build=1.14, belly=0.022, legs=0.49)
    g = Fig(b, 0.72)
    W.skin(g, legs=True)
    y = b.y
    bare = W.jacket_solid(b, lambda v: 0.0, 0.10, [[-0.06, 1.0], [0.12, 1.28, 1.08], [0.45, 1.10, 1.1], [0.9, 0.88], [1.0, 0.86], [1.25, 0.94, 0.95], [1.6, 0.76, 0.9], [1.95, 0.56, 0.75], [2.04, 0.54, 0.75]])
    W.top(g, bare, None, hem=0.10, slot="skin", tris=2400, line=0.8)
    fit = b.torso(lambda v: 0.008 + 0.006 * step(0.3, 0.0, v))
    neck = blob(V(0, y(1.10), 0.03), V(.068, y(1.10) - y(.80), .16))
    arms = [b.arm(n, [[-0.4, 1.9], [0.40, 1.9]]) for n in "lr"]

    def f(P):
        d = np.maximum(np.minimum(fit(P), np.maximum(bare(P) - 0.006, y(.8) - P[:, 1])), y(0.02) - P[:, 1])
        for q in [neck] + arms:
            d = smax(d, -q(P), 0.006)
        return d
    g.add(f, V(-.24, y(-.02), -.22), V(.24, y(1.12), .24), "top", "torso", 1500, 0.0055)
    fs = W.trousers(g, W.SHORTS, top_=0.05, tris=1300)
    D.trousers(g, fs, short=True)
    w = D.around(b)
    D.both(g, fit, w, [([(62, .62), (44, .52), (28, .50)], 18, "root", False), ([(74, .20), (52, .11), (34, .13)], 20, "root", True), ([(118, .55), (138, .42), (158, .38)], 20, "root", True)], "top", "torso")
    W.shoes(g, "cloth", sole="paper")
    h = H.Hair(75)
    H.bald_sides(h)
    return g, F.face("old", False, 1.04), h, {}, dict(pal=dict(FH, hair="#77747C", hair_dark="#3E3C46", shine="#B9B6BE", top="#EFE9DC", bottom="#4F5B52", shoes="#4A3A30", skin="#DDAE8C"))


@who("folk_woman")
def folk_woman():
    """衬衫、半身裙、齐耳短发。"""
    b = Body(1.60, 0.112, girl=True, legs=0.52)
    g = Fig(b, 0.72)
    W.skin(g, legs=True)
    solid = W.jacket_solid(b, lambda v: 0.012, 0.16, W.LOOSE)
    W.top(g, solid, None, hem=0.16, scoop=0.28)
    D.jacket(g, solid, "top", hem=0.16, keep=None, waist=1.0, k=0.9)
    D.sleeve(g, solid, "top", k=0.9)
    D.armscye(g, solid)
    y = b.y
    g.seam(solid, [[0.006, y(0.96)], [0.006, y(0.2)]], 0.004, "trim", "top", 0.0015)
    W.buttons(g, solid, [(-0.003, y(v)) for v in (0.84, 0.66, 0.48)], 0.006, "trim")
    D.collar(g, solid, "top", stand=0.018, fall=0.042, gap=0.004, open_=0.24, tip=-0.55, point=1.35, sag=0.30, edge="shade")
    f = W.skirt(g, 0.44, 1.30, "bottom", 0, 0.0, 0.32)
    D.drape(g, f, "bottom", 0.10, -0.44 / b.T, [18, 47, 82, 118, 150, 197, 232, 268, 305, 338], 26)
    W.belt(g, "leather", 0.30, 0.016, 0.026)
    W.shoes(g, "heel")
    h = H.Hair(77)
    h.cap(H.hairline(46, 32, -10, -38), k=1.05)
    L.girl(L.Cut(h, lod=.5), "bob")
    H.bob(h)
    return g, F.face("girl", True, 0.96), h, {}, dict(weave=dict(top="check"), pal=dict(FH, hair="#3A2C30", hair_dark="#1B1318", shine="#806A70", top="#B9A78C", trim="#8F7C64", bottom="#4A4356", shoes="#3A2C2C"))


@who("folk_aunt")
def folk_aunt():
    """摆摊的大姨：烫头、套袖、围裙。"""
    b = Body(1.58, 0.1145, girl=True, build=1.18, belly=0.012, legs=0.495)
    g = Fig(b, 0.72)
    W.skin(g)
    solid = W.jacket_solid(b, lambda v: 0.018 + 0.006 * step(0.3, -0.1, v), -0.10, W.LOOSE)
    W.top(g, solid, None, hem=-0.10, scoop=0.24)
    D.jacket(g, solid, "top", hem=-0.10, keep=None, waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    y = b.y
    D.collar(g, solid, "top", stand=0.014, fall=0.040, gap=0.005, open_=0.20, tip=-0.35, point=1.15, sag=0.26, edge="shade")
    keys = [[b.y(-0.80), b.hips * 1.34, b.hips * 1.22, b.hips, 0, 0, 2.1], [b.y(-0.3), b.hips * 1.22, b.hips * 1.06, b.hips, 0, 0, 2.1], [b.y(0.02), b.hips * 1.08, b.hips * .84 + b.belly * .5, b.hips * .9, 0, -0.004, 2.2]] + b.torso_keys()[3:]
    ap = b.torso(lambda v: 0.032, keys)
    b.coat = ap
    fa = lambda P: np.maximum(np.maximum(np.maximum(ap(P), y(-0.66) - P[:, 1]), P[:, 1] - y(0.74) - 0.15 * np.maximum(np.abs(P[:, 0]) - .05, 0) * -6), np.maximum(-P[:, 2] - 0.0, np.abs(P[:, 0]) - .135))
    g.add(fa, V(-.18, y(-.7), -.02), V(.18, y(.8), .26), "extra", "skirt", 900, 0.006)
    g.panel(ap, [[-.055, y(-.06)], [.055, y(-.06)], [.055, y(.14)], [-.055, y(.14)]], "extra2", "skirt", 0.002, 0.003)
    for sg in (1, -1):
        g.seam(solid, [[sg * .05, y(.70)], [sg * .052, y(.99)]], 0.014, "extra", "torso", 0.004)
    D.drape(g, ap, "extra", 0.16, -0.62, [-30, -9, 14, 36], 22)
    for n in "lr":
        o, a = b.arm_axis(n)
        c = b.arm(n, [[1.12, 1.62], [1.20, 1.86], [1.55, 1.82], [1.86, 1.66], [1.92, 1.30]])
        p, q = o + a * (b.upper + b.fore * .1), o + a * (b.upper + b.fore * .95)
        g.add(c, np.minimum(p, q) - .07, np.maximum(p, q) + .07, "extra2", "fore_" + n, 260, 0.005)
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "cloth", sole="paper")
    h = H.Hair(79)
    H.perm(h)
    return g, F.face("old", True, 1.0), h, {}, dict(weave=dict(top="floral", extra2="check"), pal=dict(FH, hair="#3B3036", hair_dark="#1A1418", shine="#7A6A70", top="#7C6A84", extra="#D8CDB6", extra2="#6C7A66", bottom="#3E3B48", shoes="#26222A", skin="#EEC4A6"))


@who("folk_granny")
def folk_granny():
    """老太太：棉坎肩，灰发髻。"""
    b = Body(1.50, 0.113, girl=True, build=1.14, belly=0.008, hunch=0.034, legs=0.48)
    g = Fig(b, 0.72)
    W.skin(g)
    under = W.jacket_solid(b, lambda v: 0.012, 0.0, W.LOOSE)
    W.top(g, under, None, hem=0.0, slot="inner")
    D.sleeve(g, under, "inner")
    vest = b.torso(lambda v: 0.026 + 0.010 * step(0.3, -0.1, v), [[b.y(-0.2), b.hips * 1.04, b.hips * .84, b.hips * .94, 0, -0.004, 2.3]] + b.torso_keys()[2:])
    y = b.y
    arms = [b.arm(n, [[-0.4, 2.1], [0.30, 2.2]]) for n in "lr"]
    vv = W.opening(b, [[0.60, 0.0, 0.0], [0.66, -0.006, 0.006], [1.0, -0.040, 0.040], [1.2, -0.05, 0.05]])

    def f(P):
        d = np.maximum(vest(P), y(-0.14) - P[:, 1])
        for q in arms:
            d = smax(d, -q(P), 0.008)
        return np.maximum(smax(d, -vv(P), 0.006), P[:, 1] - y(1.03))
    g.add(f, V(-.24, y(-.17), -.22), V(.24, y(1.06), .24), "top", "torso", 1500, 0.0055)
    w = D.around(b)
    D.both(g, vest, w, [([(60, .60), (44, .50), (30, .48)], 20, "root", False), ([(76, .26), (54, .17), (36, .19)], 20, "root", True), ([(116, .60), (136, .48), (156, .44)], 22, "root", True)], "top", "torso")
    D.band(g, "inner", 0.020, 0.004, base=-0.016, drop=0.16, flare=0.006, under=under)
    g.seam(vest, [[0.0, y(0.62)], [0.0, y(-0.13)]], 0.005, "ink", "torso", 0.002)
    W.buttons(g, vest, [(0.012, y(v)) for v in (.54, .34, .14)], 0.007, "metal", "torso")
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "cloth", sole="paper")
    h = H.Hair(81)
    H.pulled(h, (180, 10), front=True)
    H.bun(h, H.at(180, 10, 1.22), .28)
    return g, F.face("old", True, 0.98), h, {}, dict(weave=dict(top="quilt", inner="floral"), pal=dict(FH, hair="#A7A4AB", hair_dark="#5D5A64", shine="#E2DFE4", top="#5E4C5E", inner="#8C95A0", bottom="#34323C", shoes="#1E1C24", paper="#E9E2D2", skin="#E9C2A6"))


@who("folk_grandpa")
def folk_grandpa():
    """遛弯的老头：开衫毛衣，白头发。"""
    b = Body(1.60, 0.116, build=1.02, belly=0.012, hunch=0.034, legs=0.485, shoulder=0.95)
    g = Fig(b, 0.72)
    W.skin(g)
    inn = W.inner(g, "inner", 0.008)
    solid = W.jacket_solid(b, lambda v: 0.019 + 0.010 * step(0.3, -0.1, v), -0.10, W.LOOSE)
    y = b.y
    hole = W.opening(b, [[0.40, 0, 0], [0.44, -0.004, 0.004], [1.0, -0.052, 0.052], [1.2, -0.06, 0.06]])
    W.top(g, solid, hole, hem=-0.10)
    D.jacket(g, solid, "top", hem=-0.10, keep=hole, waist=1.0, k=1.0)
    D.sleeve(g, solid, "top", k=1.0)
    D.armscye(g, solid)
    g.seam(solid, [[0.0, y(0.42)], [0.0, y(-0.09)]], 0.005, "ink", "top", 0.0015)
    W.buttons(g, solid, [(0.012, y(v)) for v in (.34, .18, .02)], 0.007, "trim")
    D.collar(g, inn, "inner", stand=0.018, fall=0.038, gap=0.004, open_=0.18, tip=-0.55, point=1.30, sag=0.30, edge="shade")
    D.trousers(g, W.trousers(g, W.STRAIGHT))
    W.shoes(g, "cloth", sole="paper")
    h = H.Hair(83)
    h.cap(H.hairline(50, 36, -6, -32), k=1.05)
    L.boy(L.Cut(h, True, .43, lod=.5), "boy_old")
    return g, F.face("old", False), h, {}, dict(weave=dict(top="knit", bottom="cord"), pal=dict(FH, hair="#C9C7CC", hair_dark="#7A7882", shine="#F1EFF2", top="#75684F", trim="#4F4636", inner="#D9D2C4", bottom="#3C3D46", shoes="#1E1C24", paper="#E9E2D2", skin="#E6BE9F"))


@who("folk_boy")
def folk_boy():
    b = Body(1.15, 0.127, kid=True, legs=0.45)
    g = Fig(b, 0.72)
    W.skin(g, arms=True, legs=True)
    solid = W.jacket_solid(b, lambda v: 0.013, 0.03, W.SHORT)
    W.top(g, solid, None, hem=0.03, scoop=0.24)
    D.jacket(g, solid, "top", hem=0.03, keep=None, waist=0.7, k=0.8)
    D.sleeve(g, solid, "top", k=0.8, long=False)
    D.armscye(g, solid)
    D.band(g, "trim", 0.006, 0.003, base=-0.016, drop=0.24, flare=0.004, ribs=40, under=b.coat)
    D.trousers(g, W.trousers(g, W.SHORTS, top_=0.16, tris=1300), short=True)
    W.socks(g, 1.75)
    W.shoes(g, "sneaker")
    h = H.Hair(85)
    H.boy_kid(h)
    return g, F.face("kid", False), h, {}, dict(weave=dict(top="check"), pal=dict(FH, top="#C9A15A", trim="#8E6E38", bottom="#4B5666", shoes="#6A5A50", sole="#E9E2D2", socks="#E9E2D2"))


@who("folk_girl")
def folk_girl():
    b = Body(1.12, 0.125, girl=True, kid=True, legs=0.45)
    g = Fig(b, 0.72)
    W.skin(g, arms=True, legs=True)
    solid = W.jacket_solid(b, lambda v: 0.011, 0.12, W.SHORT)
    W.top(g, solid, None, hem=0.12, scoop=0.16)
    D.jacket(g, solid, "top", hem=0.12, keep=None, waist=0, k=0.7)
    D.sleeve(g, solid, "top", k=0.7, long=False)
    D.armscye(g, solid)
    D.collar(g, solid, "trim", stand=0.008, fall=0.044, gap=0.003, open_=0.10, tip=-0.25, sag=0.16, edge="shade")
    f = W.skirt(g, 0.20, 1.55, "bottom", 10, 0.012, 0.32, tris=1700)
    D.pleats(g, f, "bottom", 10, 0.10, -0.20 / b.T, 16)
    W.socks(g, 1.57)
    W.shoes(g, "mary")
    h = H.Hair(87)
    H.girl_front(h, -36, kid=True)
    H.bob(h, -36)
    return g, F.face("kid", True), h, {}, dict(weave=dict(bottom="floral"), pal=dict(FH, hair="#3A2C30", hair_dark="#1B1318", shine="#806A70", top="#D8CDB6", trim="#F1ECE2", bottom="#6E7F8E", shoes="#4A3436", socks="#E9E2D2"))
