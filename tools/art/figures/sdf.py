"""距离场小工具：放样、并、割，再转成网格。人物的身子、衣服、鞋都用它捏。

每个形状是一个函数 f(P) -> d，P 是 (N, 3) 的点（米），d < 0 在里头。
转网格：skimage 走方块取面，Blender（bpy）减面，再把顶点贴回距离场，法线直接取梯度，减过面明暗也是干净的。
"""
import bpy
import numpy as np
from scipy.interpolate import PchipInterpolator
from skimage.measure import marching_cubes


def V(*a):
    return np.array(a, np.float32)


def unit(v):
    v = np.asarray(v, np.float32)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


class Loft:
    """沿一根轴叠起来的一串椭圆圈。keys 每行：y, 半宽, 前深, 后深, 中心x, 中心z, 方圆（2 是椭圆，越大越方）。"""

    def __init__(self, keys, origin=(0, 0, 0), axis=(0, 1, 0), front=(0, 0, 1), rnd=0.0):
        k = np.array([list(r) + [None] * 0 for r in ([*r, 0, 0, 2.0][:7] if len(r) == 4 else [*r, 2.0][:7] if len(r) == 6 else r for r in keys)], float)
        k = k[np.argsort(k[:, 0])]
        self.y0, self.y1 = k[0, 0], k[-1, 0]
        self.itp = PchipInterpolator(k[:, 0], k[:, 1:], axis=0)
        self.o = np.asarray(origin, np.float32)
        self.Y = unit(axis)
        z = np.asarray(front, np.float32)
        self.Z = unit(z - self.Y * np.dot(z, self.Y))
        self.X = np.cross(self.Y, self.Z)
        self.rnd = rnd

    def local(self, P):
        q = P - self.o
        return q @ self.X, q @ self.Y, q @ self.Z

    def ring(self, y):
        return self.itp(np.clip(y, self.y0, self.y1))

    def __call__(self, P, grow=0.0):
        x, y, z = self.local(P)
        r = self.ring(y).astype(np.float32)
        x = x - r[:, 3]
        z = z - r[:, 4]
        rx = np.maximum(r[:, 0], 1e-4)
        rz = np.maximum(np.where(z > 0, r[:, 1], r[:, 2]), 1e-4)
        n = r[:, 5]
        k = ((np.abs(x) / rx) ** n + (np.abs(z) / rz) ** n) ** (1 / n)
        q = np.sqrt(x * x + z * z)
        side = q * (1 - 1 / np.maximum(k, 1e-4)) - grow
        side = np.where(k < 1e-3, -np.minimum(rx, rz), side)
        cap = np.maximum(self.y0 - y, y - self.y1) - grow
        out = np.sqrt(np.maximum(side + self.rnd, 0) ** 2 + np.maximum(cap + self.rnd, 0) ** 2)
        return np.where((side + self.rnd > 0) & (cap + self.rnd > 0), out, np.maximum(side, cap) + self.rnd) - self.rnd


def cone(a, b, ra, rb):
    """两头粗细不同的圆头棒。"""
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    ab = b - a
    L2 = float(ab @ ab)

    def f(P):
        t = np.clip((P - a) @ ab / L2, 0, 1)
        return np.linalg.norm(P - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return f


def blob(c, r):
    c, r = np.asarray(c, np.float32), np.asarray(r, np.float32)

    def f(P):
        q = (P - c) / r
        k = np.linalg.norm(q, axis=1)
        g = np.linalg.norm(q / r, axis=1)
        return k * (k - 1) / np.maximum(g, 1e-6)
    return f


def mesh(f, lo, hi, res, tris, snap=2, soft=None):
    """距离场 → (顶点, 三角形, 法线)。

    soft：取法线时往两边看多远（米）。形状照旧，法线从糊过一遍的形状上取（法线传递的做法），
    明暗分界就是一条顺的弧，不会跟着小坑小包碎掉。
    """
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.maximum(((hi - lo) / res).astype(int) + 1, 4)
    ax = [lo[i] + np.arange(n[i]) * res for i in range(3)]
    D = sample(f, ax, n, res)
    if D.min() > 0 or D.max() < 0:
        raise ValueError("这块地方没有面")
    v, t, _, _ = marching_cubes(D, 0.0, spacing=(res,) * 3)
    v = (v + lo).astype(np.float32)
    v, t = decimate(v, t[:, ::-1], tris)
    for _ in range(snap):
        g, d = grad(f, v)
        v = v - g * np.clip(d, -res, res)[:, None]
    g, _ = grad(f, v, soft or 0.0015)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if np.sum(fn * g[t[:, 0]]) < 0:
        t = t[:, ::-1]
    return v.astype(np.float32), t.astype(np.int32), g.astype(np.float32)


def sample(f, ax, n, res):
    """格点上的距离。先隔一格粗算，只有离面近的地方再细算，别的地方只要正负号对就行（快三四倍，出来的面一样）。"""
    def at(P):
        return np.concatenate([f(P[i:i + 400000]) for i in range(0, len(P), 400000)]) if len(P) else np.zeros(0, np.float32)
    c = [np.append(a[::2], a[-1] + res) if len(a) % 2 == 0 else a[::2] for a in ax]
    D = at(np.stack(np.meshgrid(*c, indexing="ij"), -1).reshape(-1, 3).astype(np.float32)).reshape([len(q) for q in c])
    D = D.repeat(2, 0).repeat(2, 1).repeat(2, 2)[:n[0], :n[1], :n[2]].astype(np.float32)
    near = np.argwhere(np.abs(D) < res * 7)
    D[tuple(near.T)] = at(np.stack([ax[i][near[:, i]] for i in range(3)], 1).astype(np.float32))
    return D


def grad(f, v, e=0.0015):
    g = np.zeros_like(v)
    for i in range(3):
        o = np.zeros(3, np.float32)
        o[i] = e
        g[:, i] = f(v + o) - f(v - o)
    return unit(g), f(v)


def decimate(v, t, tris):
    if len(t) <= tris:
        return v, t
    me = bpy.data.meshes.new("m")
    me.from_pydata(v.tolist(), [], t.tolist())
    ob = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(ob)
    md = ob.modifiers.new("d", "DECIMATE")
    md.ratio = tris / len(t)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = ev.to_mesh()
    out.calc_loop_triangles()
    nv = np.empty(len(out.vertices) * 3, np.float32)
    out.vertices.foreach_get("co", nv)
    nt = np.empty(len(out.loop_triangles) * 3, np.int32)
    out.loop_triangles.foreach_get("vertices", nt)
    ev.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return nv.reshape(-1, 3), nt.reshape(-1, 3)
