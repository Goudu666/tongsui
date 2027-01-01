"""有名有姓的街坊朋友（docs/FOLK.md）：一人四个岁数，各有各的脸和头发，身子、衣服借街坊那几副。

    python3 tools/art/anime/friends.py [谁 | 谁_岁数 ...] --out /tmp/friends [--size 1024] [--bald]

出 <谁>_<岁数>.glb（脸那几块、头发 hair、眼镜草帽 extra）、.json（借谁的身子、颜色、量好的眼睛位置）、_skin/_mask/_ink/_iris.png。
再由 tools/art/pack_friends.gd 压成 client/art3d/humans/friends/<谁>_<岁数>.res。

认得出是同一个人，靠的是从小到老不改的那几样：眉的走向和粗细、眼裂的斜度、脸的宽窄、嘴的宽窄，外加一个跟一辈子的记号
（眼镜、两撇胡子、一粒痣、雀斑、帽子）。岁数只改该改的：小孩眼大脸短，中年眼窄脸长、有法令，老了眉眼往下带、头发白。
"""
import json
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../human"), os.path.join(HERE, "../figures")]
import cast  # noqa: E402
import make  # noqa: E402

GAME = os.path.join(HERE, "../../../client/art3d/humans")
AGES = ["childhood", "young", "middle", "old"]
BODY = {"m": ["folk_boy", "folk_man", "folk_man", "folk_grandpa"], "f": ["folk_girl", "folk_woman", "folk_aunt", "folk_granny"]}
FROM = {"childhood": "childhood", "young": "young", "middle": "middle", "old": "old"}
# 乘的和加的：写在 face 里的是「比同岁数的平常人」多多少
TIMES = {"cheek", "jaw", "chin_side", "chin", "temple", "eye_w", "eye_h", "eye_low", "iris", "nose_w", "mouth_w", "ear"}
S, Q = cast.SMILE, cast.SQUINT
GREY = dict(base="#77757A", root="#4A484F", tip="#97949A", glow="#A5A0A2", shine="#DCD9DB")
WHITE = dict(base="#BDBABB", root="#807C80", tip="#D8D5D3", glow="#DEDAD5", shine="#FAF8F6")
BLACK = dict(base="#25242C", root="#121118", tip="#3B3A46", glow="#4E4D5E", shine="#A8AEC0")
UMBER = dict(base="#33262A", root="#1A1216", tip="#4A3A3C", glow="#5E4A48", shine="#A0989A")
RUST = dict(base="#5A3024", root="#331A15", tip="#7A4632", glow="#8E523A", shine="#D49A78")


def lean(style, most, sc, **k):
    """一条街上站好几位，头发不能比衣服还费面：最细的飞丝先拿掉，直到不超过 most 面（进游戏还要再减到三分之一）。大束的、脸跟前的都留着，剪影不变。"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    m = style(sc, **k)
    t = np.asarray(m["t"]).reshape(-1, 3)
    n = len(m["v"])
    _, lab = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (n, n)), False)
    own = lab[t[:, 0]]
    v = m["v"]
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
    big, many = np.bincount(own, area, n), np.bincount(own, minlength=n)
    mid = np.stack([np.bincount(lab, v[:, d], n) / np.maximum(np.bincount(lab, minlength=n), 1) for d in range(3)], 1)
    face = (mid[:, 2] > .35) & (mid[:, 1] > -1.3)      # 刘海和贴着脸的都留着，少一束额头就秃一块
    order = [i for i in np.argsort(big) if many[i] and not face[i]]
    left, drop = len(t), set()
    for i in order:
        if left <= most:
            break
        drop.add(i)
        left -= many[i]
    t = t[~np.isin(own, list(drop))]
    keep = np.unique(t)
    to = np.zeros(n, int)
    to[keep] = np.arange(len(keep))
    print("  头发 %d 束拿掉 %d 束细的，%d 面剩 %d" % (len(order), len(drop), len(own), len(t)), flush=True)
    return dict(m, t=to[t], **{q: np.asarray(m[q])[keep] for q in ("v", "n", "uv", "uv2", "col", "tan")})


def tucked(m, w):
    """帽子放在背后的：后脑的头发梢落进帽兜里，兜口往下那一截看不见，剪掉，省得从兜底下扎出来。w 是衣服的点，和头发一样以头半径为一。"""
    v, t = m["v"], np.asarray(m["t"]).reshape(-1, 3)
    turn = lambda q: np.abs(np.degrees(np.arctan2(q[:, 0], q[:, 2])))
    a, side = turn(v), np.sign(v[:, 0])
    rim = np.full(len(v), -9.0)
    wa, ws = turn(w), np.sign(w[:, 0])
    for lo in range(110, 180, 10):
        for sd in (1, -1):
            on = (wa >= lo) & (wa < lo + 10) & (ws == sd)
            if on.any():
                rim[(a >= lo) & (a < lo + 10) & (side == sd)] = w[on, 1].max() - .10
    low = v[:, 1] < rim
    return dict(m, t=t[~low[t].all(1)])


def hairs():
    from functools import partial as P
    import groom as G
    return dict(
        crop=P(G.buzz, seed=3, front=52, top=.13),
        crop_boy=P(G.buzz, seed=5, front=48, top=.10),
        crop_thin=P(G.buzz, seed=8, front=60, top=.07, sides=.05),
        capped=P(G.buzz, seed=23, capped=True),
        ring=P(G.bald, seed=29, over=0),
        slick=P(G.boy_parted, seed=6),
        fox_boy=P(G.boy_parted, seed=9, front=47),
        fox_mid=P(G.swept_side, seed=17, front=48, long=1.0, loose=.25, peak=.30),
        fox_old=P(G.swept_side, seed=18, front=56, long=.80, loose=.20),
        back=P(G.swept_side, seed=21, front=46, long=1.15, loose=.05, puff=.25),
        back_old=P(G.swept_side, seed=22, front=54, long=1.0, loose=.05, puff=.10),
        bob=P(G.bowl, seed=12, tuft_=False),
        lob=P(G.girl_lob, seed=8, air=.25),
        low_bun=P(G.girl_bun, seed=6, low=-.24, size=.40),
        bun_old=P(G.swept_bun, seed=9, size=.36),
        pony=P(G.girl_ponytail, seed=11),
        long=P(G.girl_young, seed=5, long=1.0),
        perm=P(G.perm, seed=12),
        perm_big=P(G.perm, seed=16, big=.33),
        teacher=P(G.low_chignon, seed=5),
        teacher_old=P(G.swept_bun, seed=19, size=.50, low=-.10),
        braids=P(G.girl_twin, seed=21),
        high=P(G.girl_high, seed=11),
        painter=P(G.curtain_tail, seed=15, beard=.42),
        painter_mid=P(G.curtain_tail, seed=16, beard=.55),
        painter_old=P(G.curtain_tail, seed=17, beard=.80),
        curls_boy=P(G.perm, seed=31, big=.24, front=42),
        curls=P(G.perm, seed=33, big=.22, front=46),
        pixie=P(G.boy_young, seed=13, short=1.0),
        pixie_old=P(G.boy_young, seed=14, short=.9),
        # 「现在」的路人：碎盖、烫过的短卷、长直发、齐肩外翘、丸子头
        mop=P(lean, G.boy_tousled, 29000, seed=41, cut=G.trim(1.12, .60, .66), nape=.60, tuft_=.2, spike=.3),
        flax=P(G.boy_tousled, seed=46, cut=G.trim(.92, .62, .70), bend=G.parted(20, 30, .22), nape=.66, rise=-18, tuft_=0, crest=.5),
        veil=P(lean, G.girl_young, 17000, seed=27, long=1.15),
        tea=P(lean, G.girl_lob, 16500, seed=19, air=1.15),
        knot=P(G.top_bun, seed=28, size=.66),
        wave=P(lean, G.girl_lob, 17000, seed=34, air=.8))


# face：和同岁数平常人差多少。brow：眉的走向（ink.py 的格子），一辈子不改，岁数只改粗细和颜色。
WHO = {
    # 田壮：圆。圆脸、蒜头鼻、宽嘴，短粗的眉往上挑着，见谁都乐；一辈子寸头，老了谢了顶
    "tian": dict(sex="m", kin=["folk_boy", "folk_worker", "folk_uncle", "folk_uncle"], hair=["crop_boy", "crop", "crop_thin", "ring"], drop=["cap"],
                 skin="#EFC09C", shade="#BC7458", iris=("#160D0B", "#5E3420", "#CC8650"), nose_red=.5, girth=[.012, .040, .012, .010],
                 face=dict(cheek=1.18, jaw=1.30, chin_side=1.26, chin=1.16, long=-6.5, eye_w=.95, eye_h=1.05, iris=.95, eye_x=1.5, nose_w=1.60, nose_z=1.0, apple=4.0, mouth_w=1.30, tilt=-2),
                 brow=dict(path=[(104, 150), (164, 134), (244, 136), (322, 162)], w=[26, 46, 46, 8], hair=[]), smile=[.95, .80, .85, .90], squint=[0, .10, .45, .75]),
    # 魏来：瘦。尖下巴、吊眼梢、细长鼻子，嘴往一边歪着笑；头发总要抿得油光
    "wei": dict(sex="m", kin=["folk_boy", "folk_man", "folk_man", "folk_man"], hair=["fox_boy", "slick", "fox_mid", "fox_old"], drop=["glasses"],
                skin="#F3D6BE", shade="#C28370", iris=("#141414", "#3E4A34", "#A8B070"), girth=[-.012, -.010, -.008, -.010], mole=(-19, -52),
                face=dict(cheek=.93, jaw=.86, chin_side=.80, chin=.76, long=4.0, temple=1.02, eye_w=1.08, eye_h=.86, eye_low=.90, tilt=7, eye_x=-.5, nose_w=.88, nose_z=3.0, nose_y=-1.0, brow_z=1.0, mouth_w=1.08),
                brow=dict(path=[(74, 206), (150, 182), (250, 150), (340, 136), (424, 158)], w=[9, 20, 22, 18, .3], hair=[]), crook=[(.95, .30), (.85, .05), (.80, .05), (.80, .20)], squint=[0, 0, .10, .25]),
    # 段飞：晒黑了的方下巴，一字浓眉压着，眼睛老实；工作帽不离头
    "duan": dict(sex="m", kin=["folk_boy", "folk_worker", "folk_worker", "folk_worker"], hair=["crop_boy", "capped", "capped", "capped"],
                 skin="#D6A07A", shade="#9C5C44", iris=("#120E0C", "#4A2C1C", "#B07A4A"), stubble=[0, .25, .50, .35],
                 face=dict(cheek=1.02, jaw=1.14, chin_side=1.26, chin=1.30, long=2.0, temple=1.02, eye_w=.98, eye_h=.88, tilt=-3, nose_w=1.20, nose_z=1.5, brow_z=3.0, mouth_w=1.05),
                 brow=dict(path=[(62, 176), (130, 164), (230, 160), (330, 166), (416, 186)], w=[28, 46, 48, 38, 6], hair=[([(52, 166), (78, 152), (122, 148)], [.3, 10, 3])]), smile=[.6, .40, .45, .55], squint=[0, 0, .10, .35]),
    # 丁大爷：河边晒了一辈子，长脸凹腮，寿眉耷拉着，草帽
    "ding": dict(sex="m", only=["old"], kin=[0, 0, 0, "folk_grandpa"], hair=[0, 0, 0, "crop"], drop=["glasses"], hat=True,
                 skin="#CF9A74", shade="#95573F", iris=("#1A1210", "#5A4030", "#A88868"), stubble=[0, 0, 0, .55], beard="#D8D4CE", browhue="#E4E0D8",
                 face=dict(cheek=.94, jaw=.94, chin_side=.96, chin=.98, long=7.0, temple=.98, eye_w=.95, eye_h=.90, tilt=-6, droop=1.5, nose_w=1.35, nose_z=3.0, nose_y=-3.0, brow_z=3.0, mouth_w=1.0, apple=1.5),
                 brow=dict(path=[(66, 170), (140, 158), (240, 158), (344, 184), (424, 234), (440, 262)], w=[28, 48, 50, 40, 22, .3], hair=[([(300, 172), (384, 208), (420, 256)], [6, 16, .3])]), smile=[0, 0, 0, .35], squint=[0, 0, 0, .55]),
    # 贺师傅：体面。椭圆脸、两撇修得齐整的胡子，头发一丝不乱往后背，眉毛像剃出来的
    "he": dict(sex="m", kin=["folk_boy", "folk_man", "folk_man", "folk_grandpa"], hair=["fox_boy", "back", "back", "back_old"], drop=["glasses"], tache=[None, (17.0, 5.2, 1.2), (18.5, 6.4, 2.0), (20.0, 7.4, 3.6)],
               skin="#EFCDB4", shade="#B97C68", iris=("#1A1412", "#54402E", "#B49468"),
               face=dict(cheek=1.0, jaw=1.04, chin_side=1.0, chin=1.02, long=2.0, eye_w=1.0, eye_h=.98, tilt=-3, nose_w=1.15, nose_z=2.0, brow_z=1.0, mouth_w=.92),
               brow=dict(path=[(76, 160), (150, 148), (240, 148), (330, 164), (414, 200)], w=[26, 36, 36, 28, 2], hair=[]), smile=[.5, .45, .50, .65], squint=[0, .05, .18, .45]),
    # 方小雨：眼镜。白净的鹅蛋脸，眉淡而平，嘴抿着；头发齐耳，后来松松绾着
    "fang": dict(sex="f", hair=["bob", "lob", "low_bun", "bun_old"], drop=["bows"], glasses=dict(square=2.1, slot="ink", col="#3A3038"),
                 skin="#FCE8DD", shade="#D49488", iris=("#1A1A2A", "#4A5A80", "#A8C0DC"), lip="#D88A84", blush=.40,
                 face=dict(cheek=.99, jaw=.95, chin_side=.93, chin=.92, long=1.5, eye_w=1.02, eye_h=.96, tilt=1, nose_w=.95, mouth_w=.82),
                 brow=dict(path=[(84, 184), (160, 176), (244, 174), (320, 180), (384, 196)], w=[12, 22, 22, 14, .3], hair=[]), smile=[.20, .22, .28, .55], squint=[0, 0, 0, .40]),
    # 秦燕：亮。宽脸大眼、眼梢飞着，浓眉高挑，大红嘴唇，嘴边一粒痣；头发永远是一大把
    "qin": dict(sex="f", hair=["pony", "long", "perm_big", "perm"], drop=["bows"],
                skin="#F8D8C2", shade="#CE8C78", iris=("#2A1008", "#8E4A1E", "#F0B060"), lip="#CC2A3A", lip_k=1.0, blush=.75, mole=(21, -50),
                face=dict(cheek=1.06, jaw=1.08, chin_side=1.0, chin=.94, long=0, eye_w=1.10, eye_h=1.16, eye_low=1.05, iris=1.06, tilt=5, nose_w=1.05, mouth_w=1.32, apple=2.5),
                brow=dict(path=[(68, 196), (140, 168), (236, 136), (324, 136), (412, 184)], w=[16, 32, 34, 24, .3], hair=[]), smile=[.75, .65, .65, .80], squint=[0, 0, .10, .40], pen=dict(wing=True, tips=True, lash=1.1)),
    # 袁老师：严。窄长脸、高颧骨，细眉往里压，薄嘴唇往下抿；金丝眼镜
    "yuan": dict(sex="f", hair=["bob", "teacher", "teacher", "teacher_old"], drop=["bows"], glasses=dict(square=3.4, slot="metal", tall=.0165, wire=.0011, drop=.0050, col="#B08A40"),
                 skin="#F0D2BC", shade="#BE8270", iris=("#1C1412", "#54382A", "#B08A6A"), lip="#B8645C", blush=.20,
                 face=dict(cheek=.95, jaw=.90, chin_side=.88, chin=.92, long=6.0, eye_w=.99, eye_h=.86, tilt=3, nose_w=1.0, nose_z=2.0, mouth_w=.86, apple=1.0),
                 brow=dict(path=[(72, 204), (140, 180), (232, 158), (318, 154), (400, 182)], w=[8, 18, 18, 13, .3], hair=[]), smile=[.0, .02, .05, .20], squint=[0, 0, 0, .10]),
    # 苗苗：野。小圆脸，一鼻梁雀斑，眉毛短而翘；小时候两根羊角辫，大了剪得短短的
    "miao": dict(sex="f", hair=["braids", "high", "high", "pixie_old"], drop=["bows"], freckles=.55,
                 skin="#F2CDB0", shade="#C6816A", iris=("#10201A", "#3E5A3A", "#A8B878"), lip="#D8766A", blush=.70,
                 face=dict(cheek=1.05, jaw=1.0, chin_side=.92, chin=.88, long=-3.5, eye_w=1.06, eye_h=1.06, iris=1.03, tilt=2, nose_w=.98, nose_y=2.0, nose_z=-1.0, mouth_w=1.12, apple=2.0),
                 brow=dict(path=[(108, 168), (168, 148), (244, 140), (326, 152)], w=[18, 32, 32, 6], hair=[]), smile=[.85, .60, .55, .75], squint=[0, 0, .05, .40]),
    # 白叔：写招牌、画画的。瘦长脸，眼梢往下耷拉，眉淡而长，像没睡醒；头发留长了在脑后一扎，下巴一撮山羊胡
    "bai": dict(sex="m", only=AGES[1:], kin=[0, "folk_man", "folk_man", "folk_grandpa"], hair=[0, "painter", "painter_mid", "painter_old"], drop=["glasses"],
                skin="#F2D4BC", shade="#BE8270", iris=("#161418", "#46424E", "#A09AAC"), girth=[0, -.006, -.004, 0],
                face=dict(cheek=.95, jaw=.92, chin_side=.92, chin=.95, long=7.0, eye_w=1.05, eye_h=.80, tilt=-6, droop=1.0, nose_w=1.0, nose_z=3.5, nose_y=-2.0, brow_z=1.0, mouth_w=.88),
                brow=dict(path=[(70, 160), (150, 150), (244, 158), (344, 184), (430, 222)], w=[14, 24, 24, 18, .3], hair=[]), smile=[0, .22, .28, .45], squint=[0, .05, .12, .35]),
    # 马教练：晒得黑红，方下巴、宽颧骨，眉又直又浓，嗓门大嘴也大；头发短得像刚从水里上来，一条吸汗带
    "ma": dict(sex="f", only=AGES[1:], hair=[0, "pixie", "pixie", "pixie_old"], drop=["bows"], strap=dict(col="#E8E2D6", stripe="#C4564A", r=1.07, y=.046, tall=.022), girth=[0, .010, .012, .008],
               skin="#D9A07A", shade="#A2604A", iris=("#140E0C", "#54301E", "#C08A54"), lip="#B8604E", lip_k=.7, blush=.55,
               face=dict(cheek=1.07, jaw=1.14, chin_side=1.12, chin=1.08, long=2.5, eye_w=1.0, eye_h=.90, tilt=1, nose_w=1.16, nose_z=1.5, mouth_w=1.26, apple=2.0),
               brow=dict(path=[(70, 172), (140, 160), (236, 152), (328, 156), (408, 180)], w=[24, 38, 38, 26, 2], hair=[]), smile=[0, .60, .60, .70], squint=[0, 0, .12, .45]),
    # 冬冬：一头自来卷，圆眼睛大耳朵，眉毛像两个逗号；怕黑，脑门上一直顶着盏头灯
    "dong": dict(sex="m", only=AGES[:2], kin=["folk_boy", "folk_man", 0, 0], hair=["curls_boy", "curls", 0, 0], drop=["glasses"], strap=dict(col="#3C4652", stripe="#E0A64C", r=1.10, y=.054, tall=.017, lamp="#FFE9A8"), girth=[0, -.006, 0, 0],
                 skin="#F6D8C2", shade="#CC8A74", iris=("#1C1008", "#6A4220", "#D8A050"), blush=.60,
                 face=dict(cheek=1.02, jaw=.96, chin_side=.92, chin=.90, long=-2.0, ear=1.28, eye_w=1.02, eye_h=1.22, eye_low=1.15, iris=1.05, tilt=-4, nose_w=1.12, nose_y=1.0, mouth_w=1.12),
                 brow=dict(path=[(120, 146), (180, 134), (250, 144), (312, 176)], w=[40, 44, 30, .3], hair=[]), smile=[.90, .65, 0, 0], squint=[0, 0, 0, 0]),
    # —— 「现在」街上的路人（没名没姓，docs/MOTION.md「街坊」）：名字照头发起，一人只有一个岁数。脸往平常里捏，头发是这几年的
    "mop": dict(sex="m", only=["young"], kin=[0, "folk_man", 0, 0], hair=[0, "mop", 0, 0], drop=["glasses"], girth=[0, -.008, 0, 0],
                skin="#F6DCC8", shade="#C88C78", iris=("#14141A", "#3C3A48", "#9A98B0"), face=dict(cheek=.97, jaw=.94, chin_side=.92, chin=.92, long=1.5, eye_w=1.02, eye_h=1.0, tilt=2, nose_w=.96, mouth_w=.94),
                brow=dict(path=[(82, 172), (154, 158), (244, 150), (326, 158), (404, 186)], w=[14, 28, 30, 20, .3], hair=[]), smile=[0, .18, 0, 0], squint=[0, 0, 0, 0]),
    "flax": dict(sex="m", only=["young"], kin=[0, "folk_man", 0, 0], hair=[0, "flax", 0, 0], drop=["glasses"], girth=[0, 0, 0, 0],
                 skin="#EFCBAE", shade="#BE7E66", iris=("#1A120C", "#5A3E26", "#B88A58"), face=dict(cheek=1.02, jaw=1.04, chin_side=1.02, chin=1.0, long=0, eye_w=.98, eye_h=.94, tilt=4, nose_w=1.06, nose_z=1.0, mouth_w=1.10),
                 brow=dict(path=[(72, 188), (146, 168), (240, 148), (330, 146), (412, 176)], w=[16, 32, 34, 24, .3], hair=[]), smile=[0, .45, 0, 0], squint=[0, .05, 0, 0]),
    "veil": dict(sex="f", only=["young"], hair=[0, "veil", 0, 0], drop=["bows"],
                 skin="#FBE3D6", shade="#D09082", iris=("#1E1410", "#5C4030", "#C09A78"), lip="#CE6A66", blush=.45, face=dict(cheek=.98, jaw=.95, chin_side=.93, chin=.92, long=1.0, eye_w=1.02, eye_h=1.0, tilt=2, nose_w=.96, mouth_w=.96),
                 brow=dict(path=[(82, 182), (154, 170), (242, 164), (324, 168), (396, 186)], w=[10, 22, 22, 14, .3], hair=[]), smile=[0, .25, 0, 0], squint=[0, 0, 0, 0]),
    "tea": dict(sex="f", only=["young"], hair=[0, "tea", 0, 0], drop=["bows"],
                skin="#F8DAC6", shade="#CE8C78", iris=("#1C1A14", "#5E5638", "#BCB080"), lip="#D2605A", blush=.60, face=dict(cheek=1.04, jaw=1.0, chin_side=.95, chin=.90, long=-1.5, eye_w=1.05, eye_h=1.06, iris=1.03, tilt=1, nose_w=1.0, mouth_w=1.06, apple=1.5),
                brow=dict(path=[(92, 172), (160, 158), (244, 152), (326, 162), (392, 182)], w=[14, 26, 26, 14, .3], hair=[]), smile=[0, .45, 0, 0], squint=[0, 0, 0, 0]),
    "knot": dict(sex="f", only=["young"], hair=[0, "knot", 0, 0], drop=["bows"],
                 skin="#F2CDB2", shade="#C27E68", iris=("#16100E", "#4A3226", "#AE8462"), lip="#C85E58", blush=.50, face=dict(cheek=1.0, jaw=1.02, chin_side=1.0, chin=.97, long=2.0, eye_w=1.0, eye_h=.95, tilt=4, nose_w=1.02, mouth_w=1.05),
                 brow=dict(path=[(74, 190), (146, 170), (238, 152), (324, 150), (404, 180)], w=[12, 26, 28, 18, .3], hair=[]), smile=[0, .35, 0, 0], squint=[0, 0, 0, 0]),
    "wave": dict(sex="f", worn="_now", only=["middle"], hair=[0, 0, "wave", 0], drop=["bows"],
                 skin="#F0CDB4", shade="#BE7E68", iris=("#1A1210", "#54382A", "#B08A6A"), lip="#B84A48", lip_k=.8, blush=.40, face=dict(cheek=1.02, jaw=1.03, chin_side=.98, chin=.97, long=1.0, eye_w=1.0, eye_h=.98, tilt=1, nose_w=1.04, mouth_w=1.08),
                 brow=dict(path=[(76, 192), (148, 172), (240, 154), (324, 154), (402, 182)], w=[10, 24, 26, 16, .3], hair=[]), smile=[0, 0, .45, 0], squint=[0, 0, .10, 0]),
    "stub": dict(sex="m", only=["old"], kin=[0, 0, 0, "folk_uncle"], hair=[0, 0, 0, "crop_thin"], drop=[], girth=[0, 0, 0, .004],
                 skin="#E4B492", shade="#AE6E56", iris=("#16100E", "#4E3628", "#A8825E"), stubble=[0, 0, 0, .30], face=dict(cheek=1.06, jaw=1.10, chin_side=1.06, chin=1.04, long=1.0, eye_w=.97, eye_h=.95, tilt=-2, nose_w=1.25, nose_z=1.5, mouth_w=1.08),
                 brow=dict(path=[(74, 166), (146, 154), (240, 150), (332, 164), (412, 196)], w=[24, 38, 40, 28, 2], hair=[]), smile=[0, 0, 0, .55], squint=[0, 0, 0, .40]),
}
SHADES = {"mop": [0, BLACK, 0, 0], "flax": [0, dict(base="#8A6848", root="#3E2C22", tip="#A8845E", glow="#B8946A", shine="#EAD2A8"), 0, 0], "veil": [0, dict(UMBER, base="#3A2824", tip="#55392F", glow="#6E4C3E"), 0, 0],
          "tea": [0, dict(base="#7E5644", root="#3A2620", tip="#9C7058", glow="#AC8066", shine="#E6C6A8"), 0, 0], "knot": [0, BLACK, 0, 0], "wave": [0, 0, dict(base="#5E2E2C", root="#2E1616", tip="#7C423A", glow="#8E5046", shine="#D69C88"), 0], "stub": [0, 0, 0, GREY],
          "bai": [0, BLACK, dict(GREY, base="#4E4C54", root="#29272E"), WHITE], "ma": [0, dict(BLACK, base="#2C2624", root="#161211", glow="#5A4A40"), BLACK, GREY], "dong": [dict(UMBER, base="#4A3226", root="#281912", tip="#6A4A36", glow="#7E5A40")] * 2 + [0, 0],
          "tian": [BLACK, BLACK, BLACK, WHITE], "wei": [BLACK, BLACK, BLACK, GREY], "duan": [BLACK, BLACK, BLACK, GREY], "ding": [0, 0, 0, WHITE], "he": [BLACK, BLACK, dict(GREY, base="#55535A", root="#2E2C33"), WHITE],
          "fang": [UMBER, UMBER, UMBER, WHITE], "qin": [UMBER, UMBER, RUST, dict(WHITE, base="#B9A8B4", root="#7C6A78", tip="#D6C8D0", glow="#DCCFD6")], "yuan": [UMBER, UMBER, dict(UMBER, base="#4E464A", tip="#7A7276", glow="#857C80"), WHITE], "miao": [UMBER, UMBER, UMBER, GREY]}


def recipe(who, age):
    """这个人这个岁数的捏脸单子（cast.CAST 那种）。底子是同岁数的主角那份比例，脖子以下照借来的那副身子。"""
    p, i = WHO[who], AGES.index(age)
    kin = p.get("kin", BODY[p["sex"]])[i]
    k, lead = cast.CAST[kin], "mei" if p["sex"] == "f" else "qing"
    c = json.loads(json.dumps({q: v for q, v in cast.CAST["%s_%s" % (lead, age)].items()}))
    c.update({q: k[q] for q in ("body", "tall", "heads", "figure", "slope", "neck_z", "nape") if q in k})
    c.pop("mole", None)
    face = dict(c["face"])
    if age == "young":                                # 青年那份是主角自己的脸，往平常人那边拉一半
        face.update(eye_h=face["eye_h"] * .92, long=face["long"] * .5)
    for q, v in p["face"].items():
        if i == 0 and q in TIMES:                     # 小时候都是娃娃脸，差别收一点
            v = 1 + (v - 1) * .72
        face[q] = face.get(q, 1) * v if q in TIMES else face.get(q, 0) + v * (.55 if i == 0 else 1)
    c["face"] = face
    for q in "skin", "shade", "iris", "lip", "lip_k", "blush", "mole", "freckles", "nose_red", "beard":
        if q in p:
            c[q] = p[q]
    c["blush"] = p.get("blush", c.get("blush", .3)) * [1.25, 1, .7, .6][i]
    if i == 0 and p["sex"] == "f" and who == "qin":
        c["lip"], c["lip_k"] = "#DE6A64", .9
    if p.get("stubble"):
        c["stubble"] = p["stubble"][i]
    if p.get("tache") and p["tache"][i]:
        c["tache"] = p["tache"][i] + ([None, "#26242A", "#4A474C", "#D2CEC8"][i],)
    a, b = p["crook"][i] if "crook" in p else (p["smile"][i],) * 2
    c["rest"] = dict(mouthSmileLeft=a, mouthSmileRight=b, **(Q(p["squint"][i]) if p["squint"][i] else {}))
    c["form"] = [.3, .45, .9, 1.1][i]
    c["lines"] = [dict(), dict(), dict(laugh=.34, laugh_long=.7, bag=.24, crow=.20, frown=0), dict(laugh=.58, laugh_long=.9, bag=.42, crow=.52, fore=.34, jowl=.24, frown=0)][i]
    shade = SHADES[who][i]
    c["hair"] = shade["root"] if i < 3 else shade["base"]
    c["brow"] = p.get("browhue") or ["#4A3A3A", "#33292B", "#3A3234", "#A8A29E"][i]
    a = cast.STAGES.get(age, dict(pen=dict(thick=.92, lash=.9, brow=1, wing=True), him=dict(wing=None, thick=.86, lash=0), calm=(0, 0)))
    ink = cast.pen(cast.CAST[lead + "_young"]["ink"], **{**a["pen"], **(a["him"] if p["sex"] == "m" else {}), **({} if i == 0 else p.get("pen", {}))})
    ink["brow"] = dict(p["brow"], w=[x * [.82, 1, 1.02, .95][i] for x in p["brow"]["w"]])
    c["ink"] = ink
    return kin, c


def straw(M):
    """草帽：帽身圆顶，帽檐一圈往下耷拉，边上毛着。照头的大小裁。"""
    v = M["head"]["v"]
    eye = M["white"]["v"][:, 1].mean()
    q = v[v[:, 1] > eye + .03]
    half, c = np.array([np.abs(q[:, 0]).max(), np.ptp(q[:, 2]) / 2]), np.array([0, eye + .066, (q[:, 2].max() + q[:, 2].min()) / 2])
    high = v[:, 1].max() - c[1]
    az = np.linspace(0, 2 * np.pi, 49)
    rows = []
    for r, y in ((2.02, -.30), (1.99, -.28), (1.75, -.20), (1.45, -.10), (1.22, -.02), (1.15, .06), (1.13, .30), (1.08, .74), (.92, 1.04), (.60, 1.20), (.25, 1.24), (.0, 1.25)):
        droop = 1 + .03 * np.cos(az * 3 + 1) * (r > 1.3)
        y_ = y * high + .34 * high * np.cos(az * 2) * max(r - 1.2, 0)
        rows.append(np.stack([np.sin(az) * half[0] * r * droop, y_, np.cos(az) * half[1] * (r - .05 * (r > 1.2)) * droop], 1) + c)
    X = np.array(rows)
    under = X[:5][::-1] - [0, .007, 0]
    return [("straw", X), ("straw", under)], [("band", X[5:7] * [1.012, 1, 1] + (X[5:7] - c) * [0, 0, .012])]


def strap(M, r, y, tall, col, stripe, lamp=None):
    """额头上一圈带子（吸汗带、头灯）。r 比头大多少，y 在眼睛上头多高，tall 多宽。返回 [(颜色, 格子点)]。"""
    v = M["head"]["v"]
    eye = M["white"]["v"][:, 1].mean()
    q = v[np.abs(v[:, 1] - eye - y) < .014]           # 就照这一圈头围：每个方向量到头皮有多远
    c = np.array([0, eye + y, (q[:, 2].max() + q[:, 2].min()) / 2])
    az = np.linspace(0, 2 * np.pi, 41)
    a_, far = np.arctan2(q[:, 0], q[:, 2] - c[2]), np.hypot(q[:, 0], q[:, 2] - c[2])
    rad = np.array([far[np.abs((a_ - t + np.pi) % (2 * np.pi) - np.pi) < .16].max() for t in az])
    rad = np.convolve(np.r_[rad[-5:-1], rad, rad[1:5]], np.ones(5) / 5, "same")[4:-4] * r
    half = np.array([rad[10], rad[0]])
    ring = lambda k, h: np.stack([np.sin(az) * rad * k, h + .010 * np.cos(az), np.cos(az) * rad * k], 1) + c
    edge = [(.985, -.5), (1.0, -.42), (1.008, -.16), (1.008, .16), (1.0, .42), (.985, .5)]
    out = [(col, np.array([ring(k, h * tall) for k, h in edge[a:b]])) for a, b in ((0, 3), (3, 6))] + [(stripe, np.array([ring(k, h * tall) for k, h in edge[2:4]]))]
    if lamp:                                          # 灯：一个短筒，前头一片亮的
        t = np.linspace(0, 2 * np.pi, 17)
        disc = lambda rad, z: np.stack([np.cos(t) * rad, np.sin(t) * rad + .012, np.full_like(t, z)], 1) + c + [0, 0, half[1]]
        out += [(col, np.array([disc(k, z) for k, z in ((.013, -.004), (.017, .006), (.019, .016), (.0165, .0165), (.0155, .0125))])), (lamp, np.array([disc(.0155, .0125), disc(.008, .0145), disc(0, .015)]))]
    return out


def grid(X, flip=False):
    n, m = X.shape[:2]
    a = (np.arange(n - 1)[:, None] * m + np.arange(m - 1)[None]).reshape(-1)
    t = np.concatenate([np.stack([a, a + 1, a + m], 1), np.stack([a + 1, a + m + 1, a + m], 1)])
    v = X.reshape(-1, 3)
    e = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    nn = np.zeros_like(v)
    for k in range(3):
        np.add.at(nn, t[:, k], e)
    s = np.unique((v * 1e5).round().astype(int), axis=0, return_inverse=True)[1].reshape(-1)
    acc = np.zeros((s.max() + 1, 3))
    np.add.at(acc, s, nn)
    nn = acc[s]
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    return (v, -nn, t[:, ::-1]) if flip else (v, nn, t)


def outward(v, n, t, c):
    """法线和三角都朝外。"""
    bad = ((v - c) * n).sum() < 0
    return (v, -n, t[:, ::-1]) if bad else (v, n, t)


def extras(p, M, J, head):
    """眼镜、草帽：硬的，跟着头骨走。返回一张网格，颜色按格子记在 uv.x。"""
    import wardrobe as W
    pal, out = [], []

    def add(v, n, t, col):
        if col not in pal:
            pal.append(col)
        out.append((v - head, n, t, pal.index(col)))
    if p.get("glasses"):
        g = dict(p["glasses"])
        col = g.pop("col")
        w = M["white"]["v"]
        w = w[w[:, 0] > 0]
        b = dict(eye=(w.min(0) + w.max(0)) / 2, eye_w=np.ptp(w[:, 0]) / 2, head=M["head"]["v"], J=J)
        for q in W.glasses(b, **g):
            X = q["X"]
            v, n, t = grid(X)
            mid = X[:, :-1].mean(1)                   # 每一圈的圆心，法线该从圆心往外
            c = np.repeat(mid, X.shape[1], 0)
            if ((v - c) * n).sum() < 0:
                n, t = -n, t[:, ::-1]
            add(v, n, t, col)
    if p.get("hat"):
        a, b = straw(M)
        for (kind, X) in a + b:
            v, n, t = grid(X)
            up = n[:, 1].mean() + ((v - v.mean(0)) * n)[:, [0, 2]].sum() * 2
            if kind == "band":
                up = ((v - v.mean(0)) * n)[:, [0, 2]].sum()
            if (up < 0) != (X is a[1][1]):
                n, t = -n, t[:, ::-1]
            add(v, n, t, {"straw": "#D9BE82", "band": "#5A4634"}[kind])
    if p.get("strap"):
        for k, (col, X) in enumerate(strap(M, **p["strap"])):
            v, n, t = grid(X)
            want = n[:, 2].sum() if k == 4 else ((v - v.mean(0)) * n).sum()
            if want < 0:
                n, t = -n, t[:, ::-1]
            add(v, n, t, col)
    if not out:
        return None, []
    at = np.cumsum([0] + [len(q[0]) for q in out])
    return dict(v=np.vstack([q[0] for q in out]).astype(np.float32), n=np.vstack([q[1] for q in out]).astype(np.float32), t=np.vstack([q[2] + at[i] for i, q in enumerate(out)]),
                uv=np.vstack([np.tile([(q[3] + .5) / 16, 0], (len(q[0]), 1)) for q in out]).astype(np.float32), uv2=np.tile([1.0, 0.0], (at[-1], 1)).astype(np.float32)), pal


def comb(name, kin, style, out, worn=""):
    """照新捏的头梳头发。衣领、肩膀照借来的那副身子；worn：常穿的是另一身（帽子放在背后的），照那一身让开。"""
    import dress
    import groom
    import looks
    import rehair
    M, B = dress.load(os.path.join(out, name + ".glb"))
    J = {x[0]: x[3][:3, 3] for x in B}
    worn_ = worn
    worn = dict(rehair.parts(os.path.join(GAME, kin + worn + "_wear.glb")))["cloth"]
    h, s = M["head"], M["skin"]
    c, R = dress.skull(h["v"], J, kin)
    low = h["v"][:, 1] < c[1] - .98 * R
    bv, bn = np.vstack([s["v"], h["v"][low], worn["v"][::4]]), np.vstack([s["n"], h["n"][low], worn["n"][::4]])
    near = (bv[:, 1] > c[1] - 8.2 * R) & (np.abs(bv[:, 0]) < 2.8 * R)
    sc = groom.Scalp((h["v"] - c) / R, h["t"], ((bv[near] - c) / R, bn[near]))
    sc.fit, sc.joint = looks.LOOKS[kin].get("fit", 1.0) / R, (J["head"] - c) / R
    m = hairs()[style](sc)
    if worn_:
        m = tucked(m, (worn["v"] - c) / R)
    return M, J, dict(v=m["v"] * R + c - J["head"], n=m["n"], t=m["t"], uv=m["uv"], uv2=m["uv2"], col=m["col"], tan=m["tan"])


def build(who, age, out, size=1024, bald=False):
    import glb
    import rehair
    t0 = time.time()
    p, i, name = WHO[who], AGES.index(age), "%s_%s" % (who, age)
    kin, cast.CAST[name] = recipe(who, age)
    make.make(name, out, None, 512)                   # 先捏一遍裸头，照着梳头
    hair = None
    if not bald:
        M, J, hair = comb(name, kin, p["hair"][i], out, p.get("worn", ""))
        tmp = os.path.join(out, "wear")
        os.makedirs(tmp, exist_ok=True)
        _, B = __import__("dress").load(os.path.join(out, name + ".glb"))
        glb.write(os.path.join(tmp, name + "_wear.glb"), B, [("hair", hair)], {})
    make.make(name, out, os.path.join(out, "wear") if hair else None, size)      # 再捏一遍：刘海的影子、头皮的颜色照着头发画
    import dress
    M, B = dress.load(os.path.join(out, name + ".glb"))
    J = {x[0]: x[3][:3, 3] for x in B}
    more, pal = extras(p, M, J, J["head"])
    if more:
        glb.write(os.path.join(out, name + "_more.glb"), B, [("extra", more)], {})
    meta = json.load(open(os.path.join(out, name + ".json")))
    json.dump(dict(kin=kin, look=meta["look"], hair=SHADES[who][i], extra=pal, drop=p.get("drop", []), girth=p.get("girth", [0] * 4)[i], head=[round(float(x), 6) for x in J["head"]],
                   eye_l=[round(float(x), 6) for x in J["eye_l"] - J["head"]], eye_r=[round(float(x), 6) for x in J["eye_r"] - J["head"]]), open(os.path.join(out, name + "_friend.json"), "w"), ensure_ascii=False, indent=1)
    print("%s 借 %s 的身子，%s，%.0f 秒" % (name, kin, "头发 %d 面" % len(hair["t"]) if hair else "没梳头", time.time() - t0), flush=True)


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("who", nargs="*")
    ap.add_argument("--out", default="/tmp/friends")
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--bald", action="store_true", help="不梳头，光看脸")
    o = ap.parse_args()
    os.makedirs(o.out, exist_ok=True)
    for w in WHO:
        for a in WHO[w].get("only", AGES if w not in ("he", "yuan", "duan") else AGES[1:]):
            if not o.who or w in o.who or "%s_%s" % (w, a) in o.who:
                build(w, a, o.out, o.size, o.bald)
