"""Parts for building heroes on top of a CC0 VRoid body: clothes, armour, hair, tails.

Everything is in the T-pose of the body: metres, Y up, the hero looks toward -Z
and their left hand is on the -X side. See docs/VROID.md for how to run it."""
import io
import numpy as np
from PIL import Image, ImageDraw
from glb import GLB

V = lambda *a: np.array(a, float)
UP = V(0, 1, 0)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def bezier(points, n):
    """A smooth curve through all points (Catmull-Rom), n samples."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for t in np.linspace(0, len(p) - 3 - 1e-6, n):
        i = int(t); f = t - i
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def spline(values, n):
    """Values of any width, resampled smoothly to n rows."""
    v = np.asarray(values, float)
    if v.ndim == 1:
        v = v[:, None]
    x = np.linspace(0, 1, len(v))
    return np.stack([np.interp(np.linspace(0, 1, n), x, v[:, k]) for k in range(v.shape[1])], 1)


class Hero:
    def __init__(self, base):
        self.g = GLB(base)
        self.j = self.g.j
        self.vrm = self.j['extensions']['VRM']
        self.nodes = self.j['nodes']
        self.parent = {c: i for i, n in enumerate(self.nodes) for c in n.get('children', [])}
        self.body_i = next(i for i, m in enumerate(self.j['meshes']) if m['name'].startswith('Body'))
        self.hair_i = next(i for i, m in enumerate(self.j['meshes']) if m['name'].startswith('Hair'))
        self.face_i = next(i for i, m in enumerate(self.j['meshes']) if m['name'].startswith('Face'))
        self.parts = {'CLOTH': [], 'GLOW': [], 'HAIR': []}
        self.swatches = []
        self.dim = 1.0      # below 1 for heroes in white: full white glows in the arena's light
        self.springs = []
        self._merge()
        self._read_body()

    def _merge(self):
        """VRoid splits hair and skin into many small pieces. One per material draws much faster."""
        for m in (self.j['meshes'][self.body_i], self.j['meshes'][self.hair_i]):
            groups = {}
            for q in m['primitives']:
                groups.setdefault((q['material'], str(q['attributes'])), []).append(q)
            for qs in groups.values():
                if len(qs) > 1:
                    qs[0]['indices'] = self.g.add(np.concatenate([self.g.get(q['indices']).ravel() for q in qs]).astype(np.uint32), 'SCALAR', 34963)
            m['primitives'] = [qs[0] for qs in groups.values()]

    def drop_hair(self, lock):
        """Removes the locks of the base where lock(lowest corner, highest corner) is true."""
        for q in self.j['meshes'][self.hair_i]['primitives']:
            P = self.g.get(q['attributes']['POSITION'])
            T = self.g.get(q['indices']).reshape(-1, 3)
            root = np.arange(len(P))      # points that share a triangle end up with the same root
            while True:
                low = root[T].min(1)
                new = root.copy()
                for k in range(3):
                    np.minimum.at(new, T[:, k], low)
                new = new[new]
                if (new == root).all():
                    break
                root = new
            gone = [r for r in np.unique(root[T]) if lock(P[root == r].min(0), P[root == r].max(0))]
            keep = T[~np.isin(root[T[:, 0]], gone)]
            q['indices'] = self.g.add((keep if len(keep) else T[:1] * 0).astype(np.uint32).ravel(), 'SCALAR', 34963)

    # --- Bones ---------------------------------------------------------------

    def bone(self, name):
        for i, n in enumerate(self.nodes):
            if n.get('name') in (name, 'J_Bip_' + name):
                return i
        raise KeyError(name)

    def pos(self, i):
        if isinstance(i, str):
            i = self.bone(i)
        p = np.zeros(3)
        while i is not None:
            p += self.nodes[i].get('translation') or [0, 0, 0]
            i = self.parent.get(i)
        return p

    def move_bone(self, name, offset):
        """Moves a bone (with everything on it). Call reshape() to take the skin along."""
        n = self.nodes[self.bone(name)]
        n['translation'] = (np.array(n['translation']) + offset).tolist()

    def chain(self, name, parent, points, stiff=0.6, drag=0.4, gravity=0.15, radius=0.02, collide=True):
        """A row of new bones that swing: tails, capes, ponytails. Returns their node numbers."""
        ids, at, par = [], self.pos(parent), self.bone(parent) if isinstance(parent, str) else parent
        for k, p in enumerate(points):
            i = len(self.nodes)
            self.nodes.append({'name': 'J_Sec_%s_%02d' % (name, k), 'translation': (np.array(p) - at).tolist()})
            self.nodes[par].setdefault('children', []).append(i)
            self.parent[i] = par
            ids.append(i); at = np.array(p, float); par = i
        groups = list(range(len(self.vrm['secondaryAnimation']['colliderGroups']))) if collide else []
        self.springs.append({'comment': name, 'stiffiness': stiff, 'gravityPower': gravity, 'gravityDir': {'x': 0, 'y': -1, 'z': 0},
                             'dragForce': drag, 'center': -1, 'hitRadius': radius, 'bones': [ids[0]], 'colliderGroups': groups})
        return ids

    # --- The body it starts from ------------------------------------------------

    def _read_body(self):
        p = self.j['meshes'][self.body_i]['primitives'][0]
        self.P = self.g.get(p['attributes']['POSITION']).astype(float)
        J = self.g.get(p['attributes']['JOINTS_0']); W = self.g.get(p['attributes']['WEIGHTS_0']).astype(float)
        skin = self.j['skins'][next(n['skin'] for n in self.nodes if n.get('mesh') == self.body_i)]
        self.BJ = np.array(skin['joints'])[J]; self.BW = W
        skin_prim = next(q for q in self.j['meshes'][self.body_i]['primitives'] if 'Body' in self.j['materials'][q['material']]['name'])
        self.skin_verts = np.unique(self.g.get(skin_prim['indices']))
        names = [n.get('name', '') for n in self.nodes]
        dom = self.BJ[np.arange(len(W)), W.argmax(1)]
        self.arm = np.array([any(k in names[d] for k in ('Arm', 'Hand', 'Index', 'Middle', 'Ring', 'Little', 'Thumb')) for d in dom])
        self.torso = np.array([v for v in self.skin_verts if not self.arm[v]])

    def reshape(self, thick=None, shift=None):
        """thick: bone name -> how much wider the body gets around that bone.
        shift: bone name -> offset for that bone and everything on it."""
        old = {i: self.pos(i) for i in range(len(self.nodes))}
        for k, o in (shift or {}).items():
            self.move_bone(k, np.array(o, float))
        new = {i: self.pos(i) for i in range(len(self.nodes))}
        axis = {}
        for i, n in enumerate(self.nodes):
            kids = [c for c in n.get('children', []) if 'J_Bip' in self.nodes[c].get('name', '')]
            axis[i] = unit(old[kids[0]] - old[i]) if kids else V(0, 1, 0)
        grow = {self.bone(k): v for k, v in (thick or {}).items()}
        for mesh_i in (self.body_i, self.face_i, self.hair_i):
            node = next(n for n in self.nodes if n.get('mesh') == mesh_i)
            joints = np.array(self.j['skins'][node['skin']]['joints'])
            done = set()
            for q in self.j['meshes'][mesh_i]['primitives']:
                at = q['attributes']
                if at['POSITION'] in done:
                    continue
                done.add(at['POSITION'])
                P = self.g.get(at['POSITION']).astype(float)
                J = joints[self.g.get(at['JOINTS_0'])]; W = self.g.get(at['WEIGHTS_0']).astype(float)
                out = np.zeros_like(P)
                for k in range(4):
                    for b in np.unique(J[:, k]):
                        m = J[:, k] == b
                        rel = P[m] - old[b]
                        if b in grow:
                            along = (rel @ axis[b])[:, None] * axis[b]
                            s = np.array(grow[b], float)
                            rel = along + (rel - along) * s
                        out[m] += W[m, k:k + 1] * (rel + new[b])
                i = self.g.add(out.astype(np.float32), 'VEC3', 34962, mm=True)
                for r in self.j['meshes'][mesh_i]['primitives']:
                    if r['attributes']['POSITION'] == at['POSITION'] and r is not q:
                        r['attributes']['POSITION'] = i
                q['attributes']['POSITION'] = i
                done.add(i)
        for s in self.j['skins']:
            ibm = np.tile(np.eye(4, dtype=np.float32), (len(s['joints']), 1, 1))
            for k, b in enumerate(s['joints']):
                ibm[k, 3, :3] = -new[b]
            s['inverseBindMatrices'] = self.g.add(ibm.reshape(-1, 16), 'MAT4')
        self._read_body()

    def drop(self, *names):
        """Removes pieces of the base (by a part of the material's name)."""
        for m in self.j['meshes']:
            keep = [q for q in m['primitives'] if not any(n in self.j['materials'][q['material']]['name'] for n in names)]
            if keep:
                m['primitives'] = keep
            else:
                q = m['primitives'][0]  # a mesh can't be empty: leave one invisible triangle
                q['indices'] = self.g.add(np.zeros(3, np.uint32), 'SCALAR')
                m['primitives'] = [q]

    def shell(self, inside, offset, sw, along=lambda p: 0.0, mat='CLOTH'):
        """Tight clothes: a copy of the skin where inside(point) is true, a little bigger."""
        q = next(q for q in self.j['meshes'][self.body_i]['primitives'] if 'Body' in self.j['materials'][q['material']]['name'])
        T = self.g.get(q['indices']).reshape(-1, 3)
        N = self.g.get(q['attributes']['NORMAL']).astype(float)
        ok = np.zeros(len(self.P), bool)
        ok[self.skin_verts] = [inside(self.P[v]) for v in self.skin_verts]
        T = T[ok[T].all(1)]
        used, idx = np.unique(T, return_inverse=True)
        w = [{b: x for b, x in zip(self.BJ[v], self.BW[v]) if x > 0} for v in used]
        off = np.array([offset(p) if callable(offset) else offset for p in self.P[used]])[:, None]
        self.add(self.P[used] + N[used] * off, idx.reshape(-1, 3), [along(p) for p in self.P[used]], sw, w, mat)

    # --- Fitting clothes ---------------------------------------------------------

    def fit(self, y, angle, band=0.02):
        """Distance from the spine to the skin at height y, angle 0 = front, +90 deg = the hero's right."""
        P = self.P[self.torso]
        c = self.spine(y)
        m = np.abs(P[:, 1] - y) < band
        rel = P[m] - c
        a = np.arctan2(rel[:, 0], -rel[:, 2])
        d = np.abs((a - angle + np.pi) % (2 * np.pi) - np.pi)
        near = d < 0.35
        if not near.any():
            return 0.1
        return float(np.average(np.hypot(rel[near, 0], rel[near, 2]), weights=np.exp(-(d[near] / 0.12) ** 2) + 1e-6))

    def spine(self, y):
        ys = [self.pos(b)[1] for b in ('C_Hips', 'C_Spine', 'C_Chest', 'C_UpperChest', 'C_Neck')]
        zs = [self.pos(b)[2] for b in ('C_Hips', 'C_Spine', 'C_Chest', 'C_UpperChest', 'C_Neck')]
        return V(0, y, np.interp(y, ys, zs))

    def skin_weights(self, pts, only=None):
        """Weights of the nearest skin, so clothes bend with the body. only: bone names to allow."""
        src = self.skin_verts
        P = self.P[src]
        out = []
        allowed = None if only is None else {self.bone(o) for o in only}
        for q in pts:
            d = np.linalg.norm(P - q, axis=1)
            near = np.argpartition(d, 8)[:8]
            w = {}
            for v in near:
                k = 1.0 / (d[v] + 0.004)
                for b, bw in zip(self.BJ[src[v]], self.BW[src[v]]):
                    if bw > 0 and (allowed is None or b in allowed):
                        w[b] = w.get(b, 0) + k * bw
            if not w:
                w = {self.bone(only[0]): 1.0}
            out.append(w)
        return out

    def bend(self, pts, bones, power=1.0):
        """Weights along a row of bones, by distance to each bone."""
        at = np.array([self.pos(b) for b in bones])
        idx = [self.bone(b) if isinstance(b, str) else b for b in bones]
        out = []
        for q in pts:
            best, seg, f = 1e9, 0, 0
            for k in range(len(at) - 1):
                d = at[k + 1] - at[k]
                t = np.clip((q - at[k]) @ d / (d @ d), 0, 1)
                e = np.linalg.norm(at[k] + d * t - q)
                if e < best - 1e-6:
                    best, seg, f = e, k, t
            out.append({idx[seg]: 1 - f, idx[seg + 1]: f} if len(at) > 1 else {idx[0]: 1})
        return out

    # --- Shapes --------------------------------------------------------------------

    def swatch(self, *stops):
        """A colour column. stops: (position 0..1, '#rrggbb') from the start to the end of the part."""
        if stops not in self.swatches:
            self.swatches.append(stops)
        return self.swatches.index(stops)

    def add(self, verts, faces, vs, sw, weights, mat='CLOTH', us=None):
        """faces: index triples. vs: 0..1 along the swatch. weights: bone name, or one dict per vertex."""
        if isinstance(weights, (str, int)):
            b = self.bone(weights) if isinstance(weights, str) else weights
            weights = [{b: 1.0}] * len(verts)
        elif weights is None:
            weights = self.skin_weights(verts)
        self.parts[mat].append((np.asarray(verts, float), np.asarray(faces, int), np.asarray(vs, float), sw, weights, us))

    def grid(self, fn, nu, nv, sw, weights=None, thick=0.012, mat='CLOTH', inner=None, wrap=False):
        """A curved panel. fn(u, v) -> point, u and v from 0 to 1. v runs along the swatch.
        The outside is where you see u go right and v go down... mirrored: for a coat, u goes
        toward the hero's right hand seen from the front and v goes down.
        thick pushes the inside away from the outside, so the edge has a visible rim."""
        u = np.linspace(0, 1, nu, endpoint=not wrap); v = np.linspace(0, 1, nv)
        P = np.array([[fn(a, b) for a in u] for b in v], float)
        du = np.roll(P, -1, 1) - np.roll(P, 1, 1) if wrap else np.gradient(P, axis=1)
        N = unit(np.cross(np.gradient(P, axis=0), du))
        VV = np.repeat(v[:, None], nu, 1)
        out, back = P.reshape(-1, 3), (P + N * thick).reshape(-1, 3)
        n = nu * nv
        F = []
        cols = nu if wrap else nu - 1
        for i in range(nv - 1):
            for k in range(cols):
                a, b = i * nu + k, i * nu + (k + 1) % nu
                c, d = a + nu, b + nu
                F += [(a, b, d), (a, d, c), (n + a, n + d, n + b), (n + a, n + c, n + d)]
        rim = []
        for k in range(cols):
            rim += [(k, (k + 1) % nu), ((nv - 1) * nu + (k + 1) % nu, (nv - 1) * nu + k)]
        if not wrap:
            for i in range(nv - 1):
                rim += [((i + 1) * nu, i * nu), (i * nu + nu - 1, (i + 1) * nu + nu - 1)]
        for a, b in rim:
            F += [(a, n + a, n + b), (a, n + b, b)]
        if weights is None:
            w = self.skin_weights(out); w = w + w
        elif callable(weights):
            w = weights(out); w = w + w
        else:
            w = weights
        self.add(np.vstack([out, back]), F, np.concatenate([VV.ravel()] * 2), sw, w, mat)

    def tube(self, path, sizes, sw, weights=None, seg=10, side=None, mat='CLOTH', smooth=24, shape=None, us=None):
        """A tube along a path. sizes: (half width, half depth) at a few places along it.
        side: the direction of the width. shape: own cross-section, list of (x, y)."""
        path = bezier(path, smooth) if smooth else np.asarray(path, float)
        n = len(path)
        R = spline(sizes, n)
        if R.shape[1] == 1:
            R = np.repeat(R, 2, 1)
        T = unit(np.gradient(path, axis=0))
        ref = unit(side if side is not None else (V(1, 0, 0) if abs(T[0][0]) < 0.9 else UP))
        ring = np.array(shape if shape is not None else [(np.cos(a), np.sin(a)) for a in np.linspace(0, 2 * np.pi, seg, endpoint=False)])
        seg = len(ring)
        verts = []
        for k in range(n):
            x = unit(ref - T[k] * (ref @ T[k])); ref = x
            y = np.cross(T[k], x)
            verts += [path[k] + x * c[0] * R[k, 0] + y * c[1] * R[k, 1] for c in ring]
        F = []
        for k in range(n - 1):
            for s in range(seg):
                a, b = k * seg + s, k * seg + (s + 1) % seg
                F += [(a, b, b + seg), (a, b + seg, a + seg)]
        vs = np.repeat(np.linspace(0, 1, n), seg)
        e = len(verts)
        verts += [path[0], path[-1]]; vs = np.append(vs, [0, 1])
        for s in range(seg):
            F += [(e, (s + 1) % seg, s), (e + 1, (n - 1) * seg + s, (n - 1) * seg + (s + 1) % seg)]
        verts = np.array(verts)
        w = weights(verts) if callable(weights) else weights
        self.add(verts, F, vs, sw, w, mat, us)

    def plate(self, outline, thick, sw, weights, at=(0, 0, 0), x=(1, 0, 0), y=(0, 1, 0), bevel=0.25, mat='CLOTH'):
        """A flat shape with a raised middle, like an armour plate or a blade. outline: (x, y) points."""
        o = np.asarray(outline, float); at = np.asarray(at, float); x = unit(x); y = unit(y); z = np.cross(x, y)
        c = o.mean(0); m = len(o)
        P = lambda q, h: at + q[0] * x + q[1] * y + h * z
        inner = c + (o - c) * (1 - bevel)
        verts = [P(q, 0) for q in o] + [P(q, thick) for q in inner] + [P(q, -thick) for q in inner] + [P(c, thick * 1.15), P(c, -thick * 1.15)]
        F = []
        for k in range(m):
            l = (k + 1) % m
            F += [(k, l, m + l), (k, m + l, m + k), (l, k, 2 * m + k), (l, 2 * m + k, 2 * m + l),
                  (m + k, m + l, 3 * m), (2 * m + l, 2 * m + k, 3 * m + 1)]
        area = np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1])
        if area < 0:
            F = [f[::-1] for f in F]
        vs = [1.0] * m + [0.6] * (2 * m) + [0.0, 0.0]
        self.add(verts, F, vs, sw, weights, mat)

    def ball(self, at, r, sw, weights, mat='CLOTH', seg=14):
        r = np.broadcast_to(np.asarray(r, float), 3)
        F, verts, vs = [], [], []
        rows = seg // 2 + 1
        for i in range(rows):
            for k in range(seg):
                t, a = np.pi * i / (rows - 1), 2 * np.pi * k / seg
                verts.append(np.asarray(at) + r * V(np.sin(t) * np.cos(a), np.cos(t), np.sin(t) * np.sin(a))); vs.append(i / (rows - 1))
        for i in range(rows - 1):
            for k in range(seg):
                a, b = i * seg + k, i * seg + (k + 1) % seg
                F += [(a, b, b + seg), (a, b + seg, a + seg)]
        self.add(verts, F, vs, sw, weights, mat)

    # --- Textures --------------------------------------------------------------------

    def picture(self, name):
        i = next(i for i, m in enumerate(self.j['images']) if m.get('name', '').startswith(name) and not m['name'].endswith(('_nml', '_spe', '_out')))
        return i, Image.open(io.BytesIO(self.g.views[self.j['images'][i]['bufferView']])).convert('RGBA')

    def put_picture(self, i, im):
        b = io.BytesIO(); im.save(b, 'PNG')
        self.j['images'][i]['bufferView'] = self.g.view(b.getvalue()); self.j['images'][i]['mimeType'] = 'image/png'

    def recolor(self, name, colors, size=None, keep=0.0):
        """Repaints a texture from dark to light with the given colours (at least two)."""
        i, im = self.picture(name)
        if size:
            im = im.resize(size, Image.LANCZOS)
        a = np.asarray(im).astype(float)
        lum = a[..., :3] @ [0.3, 0.59, 0.11]
        solid = a[..., 3] > 30
        lo, hi = np.percentile(lum[solid], [2, 98])
        t = np.clip((lum - lo) / max(hi - lo, 1), 0, 1)
        c = np.array([[int(h[k:k + 2], 16) for k in (1, 3, 5)] for h in colors], float)
        x = np.linspace(0, 1, len(c))
        rgb = np.stack([np.interp(t, x, c[:, k]) for k in range(3)], -1)
        a[..., :3] = a[..., :3] * keep + rgb * (1 - keep)
        self.put_picture(i, Image.fromarray(a.astype(np.uint8)))

    def tint(self, name, color, size=None):
        i, im = self.picture(name)
        if size:
            im = im.resize(size, Image.LANCZOS)
        a = np.asarray(im).astype(float)
        a[..., :3] *= color[:3]
        self.put_picture(i, Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)))

    def shrink(self):
        """Smaller textures and no unused ones: these heroes are seen from a distance."""
        for i, m in enumerate(self.j['images']):
            n = m.get('name', '')
            im = Image.open(io.BytesIO(self.g.views[m['bufferView']]))
            if n.endswith(('_nml', '_spe')) or n.startswith(('Matcap', 'Thumbnail')):
                self.put_picture(i, im.convert('RGB').resize((4, 4)))  # the game's shading doesn't use these
            elif max(im.size) > 1024:
                self.put_picture(i, im.resize((im.width // 2, im.height // 2), Image.LANCZOS))

    # --- Saving -----------------------------------------------------------------------

    def _palette(self):
        n = max(len(self.swatches), 1); W, H = n * 16, 128
        a = np.zeros((H, W, 4), np.uint8); a[..., 3] = 255
        for k, stops in enumerate(self.swatches):
            xs = [s[0] for s in stops]
            cs = np.array([[int(s[1][q:q + 2], 16) for q in (1, 3, 5)] for s in stops], float)
            for q in range(3):
                a[:, k * 16:k * 16 + 16, q] = np.interp((np.arange(H) + 0.5) / H, xs, cs[:, q])[:, None] * self.dim
        return Image.fromarray(a)

    def _material(self, name, tex_from):
        """A copy of the hair or cloth material, with its own texture."""
        src = next(i for i, m in enumerate(self.j['materials']) if tex_from in m['name'])
        import copy
        m = copy.deepcopy(self.j['materials'][src]); p = copy.deepcopy(self.vrm['materialProperties'][src])
        m['name'] = p['name'] = name
        m['alphaMode'] = 'MASK'; m['doubleSided'] = True
        p['floatProperties']['_CullMode'] = 0
        p['textureProperties'].pop('_OutlineWidthTexture', None)
        self.j['materials'].append(m); self.vrm['materialProperties'].append(p)
        return len(self.j['materials']) - 1

    def save(self, path, title):
        self.shrink()
        pal = len(self.j['images'])
        self.j['images'].append({'name': title + '_Gear', 'mimeType': 'image/png'}); self.put_picture(pal, self._palette())
        self.j['textures'].append({'source': pal, 'sampler': 0}); pal_tex = len(self.j['textures']) - 1
        joints = sorted({b for ps in self.parts.values() for p in ps for w in p[4] for b in w})
        prims = []
        for kind, ps in self.parts.items():
            if not ps:
                continue
            P, N, UV, J, W, F = [], [], [], [], [], []
            off = 0
            for verts, faces, vs, sw, ws, us in ps:
                p, n, src, f = _shade(verts, faces)
                P.append(p); N.append(n); F.append(f + off); off += len(p)
                if kind == 'HAIR':
                    u = np.full(len(p), sw) if us is None else np.asarray(us)[src]
                else:
                    u = np.full(len(p), (sw + 0.5) / max(len(self.swatches), 1))
                UV.append(np.stack([u, np.clip(vs[src], 0.004, 0.996)], 1))
                for s in src:
                    top = sorted(ws[s].items(), key=lambda t: -t[1])[:4]; tot = sum(t[1] for t in top) or 1
                    J.append([joints.index(t[0]) for t in top] + [0] * (4 - len(top)))
                    W.append([t[1] / tot for t in top] + [0] * (4 - len(top)))
            mat = self._material('%s_%s' % (title, kind), 'HAIR' if kind == 'HAIR' else 'Shoes')
            if kind != 'HAIR':
                self.j['materials'][mat]['pbrMetallicRoughness']['baseColorTexture'] = {'index': pal_tex}
                t = self.vrm['materialProperties'][mat]['textureProperties']; t['_MainTex'] = t['_ShadeTexture'] = pal_tex
            prims.append({'mode': 4, 'material': mat, 'indices': self.g.add(np.vstack(F).astype(np.uint32).ravel(), 'SCALAR', 34963),
                          'attributes': {'POSITION': self.g.add(np.vstack(P).astype(np.float32), 'VEC3', 34962, mm=True),
                                         'NORMAL': self.g.add(np.vstack(N).astype(np.float32), 'VEC3', 34962),
                                         'TEXCOORD_0': self.g.add(np.vstack(UV).astype(np.float32), 'VEC2', 34962),
                                         'JOINTS_0': self.g.add(np.array(J, np.uint16), 'VEC4', 34962),
                                         'WEIGHTS_0': self.g.add(np.array(W, np.float32), 'VEC4', 34962)}})
        ibm = np.tile(np.eye(4, dtype=np.float32), (len(joints), 1, 1))
        for k, b in enumerate(joints):
            ibm[k, 3, :3] = -self.pos(b)
        self.j['skins'].append({'joints': joints, 'skeleton': self.bone('Root'), 'inverseBindMatrices': self.g.add(ibm.reshape(-1, 16), 'MAT4')})
        self.j['meshes'].append({'name': 'Outfit', 'primitives': prims})
        self.nodes.append({'name': 'Outfit', 'mesh': len(self.j['meshes']) - 1, 'skin': len(self.j['skins']) - 1})
        self.j['scenes'][0]['nodes'].append(len(self.nodes) - 1)
        self.vrm['secondaryAnimation']['boneGroups'] += self.springs
        meta = self.vrm['meta']; meta['title'] = title
        if 'based on' not in meta['author']:
            meta['author'] = 'Anime Legends team, based on a VRoid sample model by VRoid Project (pixiv), CC0'
        self.g.save(path)
        print('%s: %d triangles added, %d swatches' % (path, sum(len(p[1]) for ps in self.parts.values() for p in ps), len(self.swatches)))


def _shade(verts, faces, angle=50):
    """Smooth normals inside soft areas, hard edges where faces meet at an angle."""
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    ok = np.linalg.norm(fn, axis=1) > 1e-12
    faces, fn = faces[ok], fn[ok]
    un = unit(fn); limit = np.cos(np.radians(angle))
    key = {}
    weld = np.array([key.setdefault(tuple(np.round(v, 5)), len(key)) for v in verts])
    around = {}
    for f, t in enumerate(faces):
        for c in t:
            around.setdefault(weld[c], []).append(f)
    made, P, N, src, F = {}, [], [], [], []
    for f, t in enumerate(faces):
        tri = []
        for c in t:
            near = around[weld[c]]
            near = [g for g in near if un[g] @ un[f] > limit]
            n = unit(fn[near].sum(0))
            k = (c,) + tuple(np.round(n, 3))
            if k not in made:
                made[k] = len(P); P.append(verts[c]); N.append(n); src.append(c)
            tri.append(made[k])
        F.append(tri)
    return np.array(P), np.array(N), np.array(src), np.array(F)


# --- Weapons: plain .glb files, handle at 0,0,0, pointing up -------------------------------

class Prop(Hero):
    """The same shapes for things without bones."""
    def __init__(self):
        self.parts = {'CLOTH': [], 'GLOW': [], 'HAIR': []}; self.swatches = []; self.dim = 1.0

    def bone(self, name):
        return 0

    def save(self, path, title):
        j = {'asset': {'version': '2.0', 'generator': 'hero_builder'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': title, 'mesh': 0}],
             'accessors': [], 'bufferViews': [], 'images': [{'name': title + '_colors', 'mimeType': 'image/png'}],
             'samplers': [{}], 'textures': [{'source': 0, 'sampler': 0}], 'materials': [], 'meshes': [{'name': title, 'primitives': []}]}
        g = GLB.__new__(GLB); g.j = j; g.views = []; self.g, self.j = g, j
        self.put_picture(0, self._palette())
        for kind, ps in self.parts.items():
            if not ps:
                continue
            P, N, UV, F, off = [], [], [], [], 0
            for verts, faces, vs, sw, ws, us in ps:
                p, n, src, f = _shade(verts, faces)
                P.append(p); N.append(n); F.append(f + off); off += len(p)
                UV.append(np.stack([np.full(len(p), (sw + 0.5) / len(self.swatches)), np.clip(vs[src], 0.004, 0.996)], 1))
            m = {'name': 'Blade_glow' if kind == 'GLOW' else 'Weapon', 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0}}
            if kind == 'GLOW':  # one flat colour: the game's glow has no texture
                c = self.swatches[ps[0][3]][0][1]; m['pbrMetallicRoughness'] = {'baseColorFactor': [(int(c[q:q + 2], 16) / 255) ** 2.2 for q in (1, 3, 5)] + [1]}
            j['materials'].append(m)
            j['meshes'][0]['primitives'].append({'mode': 4, 'material': len(j['materials']) - 1, 'indices': g.add(np.vstack(F).astype(np.uint32).ravel(), 'SCALAR', 34963),
                'attributes': {'POSITION': g.add(np.vstack(P).astype(np.float32), 'VEC3', 34962, mm=True), 'NORMAL': g.add(np.vstack(N).astype(np.float32), 'VEC3', 34962),
                               'TEXCOORD_0': g.add(np.vstack(UV).astype(np.float32), 'VEC2', 34962)}})
        g.save(path); print(path, sum(len(p[1]) for ps in self.parts.values() for p in ps), 'triangles')
