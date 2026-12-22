"""道具的小工具箱（Blender 的 bmesh，无界面）。坐标直接用游戏里的：X 右、Y 上、Z 朝镜头，单位米，东西落在 Y = 0。

一个 Prop 是一堆带颜色的实心块：box 倒角方块、lathe 车出来的、tube 管子、poly 剪一刀再拉厚的片、ball 圆的。
颜色写 sRGB 原值（GL Compatibility 不转线性），存进顶点色；光和描边由 set3d 那套着色器管。
"""
import math

import bpy  # 要先于 bmesh：bmesh 住在 bpy 里
import bmesh
from mathutils import Euler, Matrix, Vector

SMOOTH_ANGLE = math.radians(38)
LINE_W = 0.010  # 描边多宽（米），和 set3d.HULL_W 一路


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def xform(at=(0, 0, 0), rot=(0, 0, 0)):
    return Matrix.Translation(Vector(at)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()


class Prop:
    def __init__(self, name):
        self.name = name
        self.verts, self.norms, self.cols = [], [], []
        self.line = []  # 描边：每块胀大一圈的三角面，只有位置（set3d 只画它的背面）

    def _line(self, start, w=None):
        """给刚收进来的那一块（verts 从 start 起）做描边。w 不给就按这块多薄来定，太薄太小的不描"""
        pts = [Vector(self.verts[i:i + 3]) for i in range(start, len(self.verts), 3)]
        if not pts:
            return
        size = [max(p[k] for p in pts) - min(p[k] for p in pts) for k in range(3)]
        if w is None:
            w = min(LINE_W, min(size) * 0.7) if min(size) >= 0.012 and max(size) >= 0.05 else 0.0
        if w <= 0.0:
            return
        acc = {}
        for i in range(0, len(pts), 3):
            a, b, c = pts[i:i + 3]
            n = (c - a).cross(b - a)
            if n.length < 1e-12:
                continue
            n.normalize()
            for q, u, v in ((a, b, c), (b, c, a), (c, a, b)):
                ang = (u - q).angle(v - q, 0.0)
                k = tuple(round(x, 4) for x in q)
                acc[k] = acc.get(k, Vector()) + n * ang
        for p in pts:
            n = acc.get(tuple(round(x, 4) for x in p), Vector())
            p = p + (n.normalized() * w if n.length > 1e-6 else n)
            self.line += [round(p.x, 5), round(p.y, 5), round(p.z, 5)]

    # -- 收一块网格：算好法线，三角化，记颜色
    def _take(self, bm, col, xf, smooth, line=None, keep=False):
        start = len(self.verts)
        if not keep:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        me = bpy.data.meshes.new("t")
        for f in bm.faces:
            f.smooth = smooth
        bm.to_mesh(me)
        bm.free()
        if smooth:
            me.set_sharp_from_angle(angle=SMOOTH_ANGLE)
        nm = xf.to_3x3().inverted().transposed()
        c = rgb(col)
        flip = xf.to_3x3().determinant() < 0
        cn = me.corner_normals
        for p in me.polygons:
            loops = list(p.loop_indices)
            # 游戏里正面是顺时针
            if not flip:
                loops.reverse()
            for li in loops:
                v = xf @ me.vertices[me.loops[li].vertex_index].co
                n = (nm @ Vector(cn[li].vector)).normalized()
                self.verts += [round(v.x, 5), round(v.y, 5), round(v.z, 5)]
                self.norms += [round(n.x, 4), round(n.y, 4), round(n.z, 4)]
                self.cols += [c[0], c[1], c[2]]
        bpy.data.meshes.remove(me)
        self._line(start, line)
        return self

    def box(self, x0, x1, y0, y1, z0, z1, col, bevel=0.0, rot=(0, 0, 0), seg=1, taper=None):
        """按范围给的方块，绕自己中心转。taper = (顶面 x 缩几成, 顶面 z 缩几成)"""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        s = Vector((abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)))
        for v in bm.verts:
            v.co = Vector((v.co.x * s.x, v.co.y * s.y, v.co.z * s.z))
            if taper and v.co.y > 0:
                v.co.x *= taper[0]
                v.co.z *= taper[1]
        if bevel > 0:
            b = min(bevel, min(s) * 0.45)
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, profile=0.6, affect="EDGES")
        return self._take(bm, col, xform(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), rot), seg > 1)

    def lathe(self, prof, at, col, seg=14, rot=(0, 0, 0), smooth=True, squash=1.0):
        """车一圈：prof = [(半径, 高), …] 从下往上；半径 0 收口"""
        bm = bmesh.new()
        rings = []
        for r, y in prof:
            if r < 1e-5:
                rings.append([bm.verts.new((0, y, 0))])
            else:
                rings.append([bm.verts.new((r * math.cos(math.tau * i / seg), y, squash * r * math.sin(math.tau * i / seg))) for i in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                q = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
                q = list(dict.fromkeys(q))
                if len(q) >= 3:
                    bm.faces.new(q)
        for ring in (rings[0], rings[-1]):
            if len(ring) > 1:
                bm.faces.new(ring)
        return self._take(bm, col, xform(at, rot), smooth)

    def cyl(self, at, r0, r1, h, col, seg=14, rot=(0, 0, 0), bevel=0.0):
        p = [(r0, 0), (r1, h)] if bevel <= 0 else [(r0 - bevel, 0), (r0, bevel), (r1, h - bevel), (r1 - bevel, h)]
        return self.lathe(p, at, col, seg, rot)

    def ball(self, at, r, col, rot=(0, 0, 0), seg=12, rings=8, lo=-1.0, hi=1.0):
        """椭球，r = (x, y, z) 半径；lo/hi 切掉上下（-1..1）"""
        r = (r, r, r) if isinstance(r, (int, float)) else r
        prof = []
        a0, a1 = math.asin(lo), math.asin(hi)
        for i in range(rings + 1):
            a = a0 + (a1 - a0) * i / rings
            prof.append((max(math.cos(a), 0.0) if abs(math.cos(a)) > 1e-4 else 0.0, math.sin(a)))
        bm_xf = xform(at, rot) @ Matrix.Diagonal((r[0], r[1], r[2], 1))
        p2 = Prop("_")
        p2.lathe(prof, (0, 0, 0), col, seg)
        nm = bm_xf.to_3x3().inverted().transposed()
        start = len(self.verts)
        for i in range(0, len(p2.verts), 3):
            v = bm_xf @ Vector(p2.verts[i:i + 3])
            n = (nm @ Vector(p2.norms[i:i + 3])).normalized()
            self.verts += [round(c, 5) for c in v]
            self.norms += [round(c, 4) for c in n]
            self.cols += p2.cols[i:i + 3]
        self._line(start)
        return self

    def tube(self, pts, r, col, seg=8, r1=None, closed=False):
        """沿折线走一根管子，两头封口"""
        pts = [Vector(p) for p in pts]
        n = len(pts)
        r1 = r if r1 is None else r1
        bm = bmesh.new()
        rings = []
        ref = None
        for k, p in enumerate(pts):
            if closed:
                d = pts[(k + 1) % n] - pts[k - 1]
            else:
                d = pts[min(k + 1, n - 1)] - pts[max(k - 1, 0)]
            d.normalize()
            if ref is None or abs(d.dot(ref)) > 0.98:
                ref = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
            s = d.cross(ref).normalized()
            t = s.cross(d).normalized()
            rr = r + (r1 - r) * k / max(1, n - 1)
            rings.append([bm.verts.new(p + (s * math.cos(math.tau * i / seg) + t * math.sin(math.tau * i / seg)) * rr) for i in range(seg)])
        m = n if closed else n - 1
        for k in range(m):
            a, b = rings[k], rings[(k + 1) % n]
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new([a[i], a[j], b[j], b[i]])
        if not closed:
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
        return self._take(bm, col, Matrix.Identity(4), True, min(LINE_W, r * 0.7) if r >= 0.009 else 0.0)

    def ring(self, at, r, t, col, seg=22, rot=(0, 0, 0), tseg=6):
        """一圈管子（车轮），立在 XY 面上"""
        xf = xform(at, rot)
        return self.tube([xf @ Vector((math.cos(math.tau * i / seg) * r, math.sin(math.tau * i / seg) * r, 0)) for i in range(seg)], t, col, tseg, closed=True)

    def poly(self, pts, depth, at, col, rot=(0, 0, 0), bevel=0.0):
        """XY 面上剪一片，往 +Z 拉厚"""
        bm = bmesh.new()
        vs = [bm.verts.new((x, y, 0)) for x, y in pts]
        f = bm.faces.new(vs)
        ext = bmesh.ops.extrude_face_region(bm, geom=[f])
        for v in [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]:
            v.co.z += depth
        if bevel > 0:
            es = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6 and e.verts[0].co.z > depth * 0.5]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES")
        return self._take(bm, col, xform(at, rot), False)

    def cloth(self, w, h, at, col, folds=6, amp=0.04, rot=(0, 0, 0), pinch=1.0, thick=0.012, cuts=6):
        """一幅挂着的布：上头平、下头打褶。pinch 下摆收放"""
        bm = bmesh.new()
        n = folds * 4
        sheets = []
        for back in (0, 1):
            grid = []
            for j in range(cuts + 1):
                v = j / cuts
                a = amp * (0.35 + 0.65 * v)
                k = 1 + (pinch - 1) * v
                grid.append([bm.verts.new(((i / n - 0.5) * w * k, -h * v, a * (1 if i % 4 in (1, 2) else -1) - back * thick)) for i in range(n + 1)])
            sheets.append(grid)
            for j in range(cuts):
                for i in range(n):
                    q = [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]]
                    bm.faces.new(q[::-1] if back else q)
        # 四边缝上，前后两张才是一整块（描边要沿边往外胀）
        f, g = sheets
        rim = [(0, i) for i in range(n + 1)] + [(j, n) for j in range(1, cuts + 1)] + [(cuts, i) for i in range(n - 1, -1, -1)] + [(j, 0) for j in range(cuts - 1, 0, -1)]
        for (j0, i0), (j1, i1) in zip(rim, rim[1:] + rim[:1]):
            bm.faces.new([f[j0][i0], f[j1][i1], g[j1][i1], g[j0][i0]])
        return self._take(bm, col, xform(at, rot), False, LINE_W, keep=True)

    def leaf(self, at, ln, w, col, rot=(0, 0, 0), bend=0.25, notch=0):
        """一片叶子：从根（at）往 +Y 长，往 +Z 弯；notch 边上剪几个口（龟背竹）"""
        k = 9 if notch or ln >= .4 else (6 if ln >= .22 else 4)  # 小叶子用不着那么多段
        pts_l, pts_r = [], []
        for i in range(k + 1):
            u = i / k
            hw = w * 0.5 * math.sin(math.pi * u ** 0.62) if u < 1 else 0.0
            if notch and i % 2 == 0 and 2 <= i <= k - 1:
                hw *= 0.45
            pts_l.append((-hw, u))
            pts_r.append((hw, u))
        bm = bmesh.new()

        def vert(x, u):
            return bm.verts.new((x, ln * (u - bend * 0.25 * u * u), ln * bend * u * u - abs(x) * 0.35))
        mid = [vert(0, i / k) for i in range(k + 1)]
        L = [vert(*p) for p in pts_l]
        R = [vert(*p) for p in pts_r]
        for i in range(k):
            for a, b in ((L, mid), (mid, R)):
                q = [a[i], b[i], b[i + 1], a[i + 1]]
                try:
                    bm.faces.new(q)
                except ValueError:
                    pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.006)
        return self._take(bm, col, xform(at, rot), False, min(0.006, w * 0.06))
