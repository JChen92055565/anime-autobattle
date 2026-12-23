"""Clothes and hair that several heroes use, built from the shapes in kit.py."""
from kit import *


def leg_colliders(h):
    """Invisible balls in the legs, so coats and tails swing around them."""
    for side in 'LR':
        for bone, r in (('UpperLeg', 0.085), ('LowerLeg', 0.065)):
            i = h.bone('%s_%s' % (side, bone))
            down = h.pos('%s_%s' % (side, 'LowerLeg' if bone == 'UpperLeg' else 'Foot')) - h.pos(i)
            balls = [{'offset': dict(zip('xyz', (down * f * V(1, 1, -1)).tolist())), 'radius': r} for f in (0.15, 0.5, 0.85)]
            h.vrm['secondaryAnimation']['colliderGroups'].append({'node': i, 'colliders': balls})


def around(h, y, a, extra):
    """A point around the body at height y. a in degrees: 0 front, 90 the hero's right, 180 back."""
    r = np.radians(a)
    return h.spine(y) + V(np.sin(r), 0, -np.cos(r)) * (h.fit(max(y, 0.93), r) + extra)


def shirt(h, sw, top=1.44, bottom=0.94, extra=0.012, thick=0.006):
    h.grid(lambda u, v: around(h, top + (bottom - top) * v, u * 360, extra * (0.4 + 0.6 * min(v * 5, 1))), 40, 14, sw, wrap=True, thick=thick)


def coat(h, name, sw, top=1.43, waist=1.03, hem=0.35, open_top=18, open_hem=40, extra=0.03, flare=0.2,
         chains=8, jag=None, back_slit=0.0, stiff=0.55, gravity=0.25, thick=0.012):
    """An open coat: the top follows the body, the skirt swings on its own bones.
    jag(u) -> how much longer or shorter the hem is there, in metres."""
    jag = jag or (lambda u: 0.0)

    def angle(u, v):
        o = open_top + (open_hem - open_top) * v
        return o + (360 - 2 * o) * u

    def upper(u, v):
        y = top + (waist - top) * v
        return around(h, y, angle(u, 0.0), extra * (0.5 + 0.5 * min(v * 4, 1)))
    split = 0.42
    upper_sw, lower_sw = sw if isinstance(sw, tuple) else (sw, sw)
    h.grid(upper, 46, 12, upper_sw, thick=thick)
    rows = 5

    def lower(u, v):
        a = angle(u, v)
        r = np.radians(a)
        y = waist + (hem + jag(u) - waist) * v
        c = h.spine(waist)
        return V(0, y, c[2]) + V(np.sin(r), 0, -np.cos(r)) * (h.fit(max(waist, 0.93), r) + extra + flare * v ** 0.8 * (1 + 0.25 * (np.cos(r) < 0)))
    ids = []
    for k in range(chains):
        u = (k + 0.5) / chains
        ids.append(h.chain('%s%d' % (name, k), 'C_Hips', [lower(u, v) for v in np.linspace(0.06, 1, rows)], stiff, 0.35, gravity, 0.02))
    nu, nv = 46, 14
    w = []
    hips = h.bone('C_Hips')
    for v in np.linspace(0, 1, nv):
        for u in np.linspace(0, 1, nu):
            f = np.clip(u * chains - 0.5, 0, chains - 1); a = int(min(f, chains - 2)); f -= a
            g = max((v - 0.06) / 0.94, 0) * (rows - 1); b = int(min(g, rows - 2)); g -= b
            d = {}
            for c, cw in ((a, 1 - f), (a + 1, f)):
                for r, rw in ((b, 1 - g), (b + 1, g)):
                    # a bone turns what is below it: a point between two joints belongs to the upper one
                    d[ids[c][max(r - 1, 0)]] = d.get(ids[c][max(r - 1, 0)], 0) + cw * rw
            if v < 0.12:
                k = v / 0.12
                d = {q: x * k for q, x in d.items()}; d[hips] = 1 - k
            w.append({q: x for q, x in d.items() if x > 1e-4})
    h.grid(lower, nu, nv, lower_sw, weights=lambda p: w, thick=thick)
    return ids


def sleeve(h, side, sw, start=0.0, end=0.95, sizes=((0.075, 0.08), (0.07, 0.07), (0.08, 0.075), (0.11, 0.09)), drop=0.03):
    s = -1 if side == 'L' else 1
    a, b, c = h.pos(side + '_UpperArm'), h.pos(side + '_LowerArm'), h.pos(side + '_Hand')
    pts = [a + (b - a) * start - V(s * 0.02, 0, 0), a + (b - a) * 0.55, b + (c - b) * 0.05, b + (c - b) * end - UP * drop]
    n = 16
    path = bezier(pts, n); R = spline(sizes, n)

    def fn(u, v):
        k = v * (n - 1); i = int(min(k, n - 2)); f = k - i
        p = path[i] * (1 - f) + path[i + 1] * f; r = R[i] * (1 - f) + R[i + 1] * f
        t = 2 * np.pi * u * s
        return p + V(0, np.cos(t) * r[0], np.sin(t) * r[1])
    bones = [side + '_UpperArm', side + '_LowerArm', side + '_Hand']
    h.grid(fn, 18, n, sw, weights=lambda p: arm_weights(h, side, p), wrap=True, thick=0.01)


def arm_weights(h, side, pts):
    up, low, hand = (h.bone(side + x) for x in ('_UpperArm', '_LowerArm', '_Hand'))
    sh = h.bone(side + '_Shoulder')
    e, t = abs(h.pos(low)[0]), abs(h.pos(up)[0])
    out = []
    for p in pts:
        x = abs(p[0]); f = float(np.clip((x - e + 0.05) / 0.1, 0, 1)); k = float(np.clip((t + 0.02 - x) / 0.06, 0, 0.6))
        out.append({up: (1 - f) * (1 - k), low: f, sh: (1 - f) * k})
    return out


def boot(h, side, sw, top=0.42, wide=(0.075, 0.062, 0.07, 0.085), foot=True):
    """A tall boot around the shin."""
    k, f = h.pos(side + '_LowerLeg'), h.pos(side + '_Foot')
    n = 12
    R = spline(wide, n)

    def fn(u, v):
        y = f[1] + 0.02 + (top - f[1] - 0.02) * (1 - v)
        t = (k[1] - y) / (k[1] - f[1]); c = k + (f - k) * t
        a = 2 * np.pi * u; r = R[int(round((1 - v) * (n - 1)))][0]
        return V(c[0], y, c[2] + 0.006) + V(np.sin(a), 0, -np.cos(a) * 1.1) * r
    h.grid(fn, 20, n, sw, weights=side + '_LowerLeg', wrap=True, thick=0.01)


def belt(h, y, height, sw, extra=0.035, bulge=0.012, bone='C_Hips', tilt=0.0):
    h.grid(lambda u, v: around(h, y + height * (0.5 - v), u * 360, extra + bulge * np.sin(v * np.pi)) + UP * tilt * np.sin(u * 2 * np.pi), 40, 6, sw,
           weights=bone, wrap=True, thick=0.01)


def lock(h, points, width, u, weights, depth=0.35, side=None, mat='HAIR', sw=None, n=14, profile=(0.55, 1.0, 0.95, 0.7, 0.04)):
    """A lock of hair: flat, pointed at the end. width in metres."""
    sizes = [(width * p, width * p * depth) for p in profile]
    h.tube(points, sizes, u if mat == 'HAIR' else sw, weights, seg=6, side=side, mat=mat, smooth=n)


def paint_eyes(h, colors):
    h.recolor('M00_000_00_EyeIris' if any(i.get('name', '').startswith('M00_000_00_EyeIris') for i in h.j['images']) else 'F00_000_00_EyeIris', colors)
