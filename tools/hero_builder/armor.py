"""Plate armour that fits the body, for knights and monsters."""
from clothes import *


def chest_plate(h, sw, top=1.42, bottom=1.12, extra=0.035, ridge=0.02, a0=-78, a1=78, back=False):
    def fn(u, v):
        a = a0 + (a1 - a0) * u
        y = top + (bottom - top) * v - 0.03 * np.cos(np.radians(a)) * (v - .5) * 2 * (v > .5)
        bulge = ridge * np.exp(-(a / 14) ** 2) + 0.022 * np.sin(np.pi * min(1, v * 1.25)) * (abs(np.sin(np.radians(a * 1.9))))
        return around(h, y, a + (180 if back else 0), extra + bulge)
    h.grid(fn, 34, 12, sw, weights='C_UpperChest', thick=0.018)


def waist_plates(h, sw, top=1.12, bottom=0.98, rows=3, extra=0.03):
    for i in range(rows):
        y0 = top + (bottom - top) * i / rows; y1 = top + (bottom - top) * (i + 1.35) / rows
        bone = 'C_Chest' if i == 0 else ('C_Spine' if i < rows - 1 else 'C_Hips')
        h.grid(lambda u, v: around(h, y0 + (y1 - y0) * v, 360 * u, extra + .006 * i + .008 * v), 36, 4, sw, weights=bone, wrap=True, thick=0.012)


def pauldron(h, side, sw, size=0.12, layers=3, lift=0.03, spread=1.0, spikes=None, spike_sw=None):
    """A dome over the shoulder with bands below it."""
    s = -1 if side == 'L' else 1
    c = h.pos(side + '_UpperArm') + V(s * .02, lift - .03, 0)
    axis = unit(V(s * .5, 1, 0)); fwd = V(0, 0, -1); out = np.cross(axis, fwd)
    up, sh = h.bone(side + '_UpperArm'), h.bone(side + '_Shoulder')
    for i in range(layers):
        t0, t1 = ((4, 84) if i == 0 else (62, 96)); r = size * (1.06 - .1 * i); off = V(s * .058, -.052, 0) * i * spread

        def fn(u, v, r=r, off=off, t0=t0, t1=t1):
            t = np.radians(t0 + (t1 - t0) * v); a = 2 * np.pi * u * s
            return c + off + r * (axis * np.cos(t) * .92 + np.sin(t) * (fwd * np.cos(a) + out * np.sin(a)))
        h.grid(fn, 26, 9, sw, weights=lambda p, i=i: [{up: .55 + .15 * i, sh: .45 - .15 * i}] * len(p), wrap=True, thick=.013)
    for (a, l, w) in spikes or ():
        d = unit(V(s * np.cos(np.radians(a)), np.sin(np.radians(a)), 0))
        p = c + d * size * .8
        h.tube([p, p + d * l * .5 + UP * l * .06, p + d * l + UP * l * .3], [w, w * .7, .002], spike_sw, lambda p: [{up: .55, sh: .45}] * len(p), seg=8, smooth=8)


def limb_plate(h, a, b, r0, r1, sw, bone, f0=0.0, f1=1.0, seg=16, flat=1.0, flare=0.0):
    """Armour around an arm or a leg from joint a to joint b."""
    A, B = h.pos(a), h.pos(b)
    p0, p1 = A + (B - A) * f0, A + (B - A) * f1
    n = 7
    h.tube([p0 + (p1 - p0) * t for t in np.linspace(0, 1, n)], [((r0 + (r1 - r0) * t + flare * (abs(t - .0) < .08)) , (r0 + (r1 - r0) * t + flare * (abs(t - .0) < .08)) * flat) for t in np.linspace(0, 1, n)],
           sw, bone, seg=seg, smooth=0)


def gauntlet(h, side, sw, knuckle_sw=None, r=(0.055, 0.042), claws=None, flare=0.018):
    s = -1 if side == 'L' else 1
    limb_plate(h, side + '_LowerArm', side + '_Hand', r[0], r[1], sw, side + '_LowerArm', .18, .97, flare=flare)
    c = h.pos(side + '_Hand')
    h.grid(lambda u, v: c + V(s * (.012 + .072 * v), .026 + .01 * np.sin(np.pi * u) - .012 * v, -.044 + .088 * (u if s < 0 else 1 - u)), 8, 5, knuckle_sw or sw, weights=side + '_Hand', thick=0.012)
    for f in ('Index', 'Middle', 'Ring', 'Little'):
        for k in (1, 2, 3):
            i = h.bone('%s_%s%d' % (side, f, k)); p = h.pos(i); q = p + V(s * (.03 if k < 3 else .022), 0, 0)
            if claws and k == 3:
                h.tube([p, q + V(s * .005, .002, 0), q + V(s * .035, -.018, 0)], [.0125, .011, .001], claws, i, seg=6, smooth=6)
            else:
                h.tube([p, q], [.0125, .0115], knuckle_sw or sw, i, seg=7, smooth=3)
    i = h.bone(side + '_Thumb2'); p = h.pos(i); d = unit(h.pos(side + '_Thumb3') - p)
    h.tube([p - d * .01, p + d * .045], [.014, .011], knuckle_sw or sw, i, seg=7, smooth=3)


def greave(h, side, sw, sole, knee_sw=None, r=(0.078, 0.055), knee=0.075, toe_claws=None):
    k, f = h.pos(side + '_LowerLeg'), h.pos(side + '_Foot')
    n = 8
    h.tube([k + (f - k) * (.1 + .88 * t) + V(0, 0, .016 * np.sin(np.pi * t)) for t in np.linspace(0, 1, n)], [(r[0] + (r[1] - r[0]) * t + .010 * np.sin(np.pi * t), (r[0] + (r[1] - r[0]) * t) * 1.14 + .016 * np.sin(np.pi * t)) for t in np.linspace(0, 1, n)],
           sw, side + '_LowerLeg', seg=18, smooth=0)
    both = {h.bone(side + '_LowerLeg'): .5, h.bone(side + '_UpperLeg'): .5}
    h.plate([(0, knee * 1.35), (knee * .75, knee * .4), (knee * .6, -knee * .7), (0, -knee * 1.25), (-knee * .6, -knee * .7), (-knee * .75, knee * .4)], .03, knee_sw or sw, [both] * 20,
            at=k + V(0, .01, -r[0] * .92), x=(-1, 0, 0), y=(0, 1, 0), bevel=.45)
    shoe(h, side, sole, toe_claws)


def shoe(h, side, sole, toe_claws=None):
    f, t = h.pos(side + '_Foot'), h.pos(side + '_ToeBase')
    n = 9
    path = [V(f[0], .052, f[2] + .055), V(f[0], .06, f[2] + .01), V(f[0], .05, (f[2] + t[2]) / 2), V(t[0], .036, t[2] - .01), V(t[0], .028, t[2] - .075)]
    w = lambda p: [{h.bone(side + '_Foot'): 1.0} if q[2] > t[2] else {h.bone(side + '_ToeBase'): 1.0} for q in p]
    h.tube(path, [(.038, .046), (.05, .055), (.053, .048), (.055, .036), (.03, .02)], sole, w, seg=12, side=V(1, 0, 0), smooth=n)
    for x in toe_claws or ():
        p = V(t[0] + x, .03, t[2] - .06)
        h.tube([p, p + V(0, .008, -.05), p + V(0, -.025, -.1)], [.016, .012, .001], toe_claws_sw(h), side + '_ToeBase', seg=6, smooth=6)


def toe_claws_sw(h):
    return h.swatch((0, '#9b8c78'), (1, '#f4ead6'))


def tasset(h, a, w, l, sw, y=0.99, extra=0.05, leg=0.0, tilt=0.35):
    """A plate hanging from the belt at angle a. leg: how much it follows the thigh."""
    bone = [{h.bone('C_Hips'): 1 - leg, h.bone(('R' if a > 0 else 'L') + '_UpperLeg'): leg}] * 20
    r = np.radians(a); out = V(np.sin(r), 0, -np.cos(r)); x = np.cross(UP, out)
    h.plate([(-w * .8, 0), (w * .8, 0), (w, -l * .7), (0, -l), (-w, -l * .7)][::-1], .012, sw, bone, at=around(h, y, a, extra), x=-x, y=unit(UP - out * tilt), bevel=.22)


def cape(h, name, sw, top=1.42, hem=0.2, half=0.17, flare=0.32, out=0.11, chains=5, rows=6, parent='C_UpperChest', jag=None, stiff=.35, gravity=.3):
    jag = jag or (lambda u: 0)
    z0 = h.spine(top)[2] + out

    def fn(u, v):
        x = (2 * u - 1) * (half + (flare - half) * v)
        fold = .018 * np.sin(u * np.pi * 7) * (.25 + v)
        return V(x, top + (hem + jag(u) - top) * v, z0 + .05 * np.sin(v * 2.2) + .13 * v - .10 * (2 * u - 1) ** 2 * (1 - .4 * v) + fold)
    ids = [h.chain('%s%d' % (name, k), parent, [fn((k + .5) / chains, v) for v in np.linspace(.02, 1, rows)], stiff, .4, gravity, .03) for k in range(chains)]
    nu, nv = 36, 18
    w = []
    for v in np.linspace(0, 1, nv):
        for u in np.linspace(0, 1, nu):
            f = np.clip(u * chains - .5, 0, chains - 1); a = int(min(f, chains - 2)); f -= a
            g = max((v - .02) / .98, 0) * (rows - 1); b = int(min(g, rows - 2)); g -= b
            d = {}
            for c, cw in ((a, 1 - f), (a + 1, f)):
                for r, rw in ((b, 1 - g), (b + 1, g)):
                    d[ids[c][max(r - 1, 0)]] = d.get(ids[c][max(r - 1, 0)], 0) + cw * rw
            w.append({q: x for q, x in d.items() if x > 1e-4})
    h.grid(lambda u, v: fn(1 - u, v), nu, nv, sw, weights=lambda p: [w[i * nu + nu - 1 - k] for i in range(nv) for k in range(nu)], thick=0.01)
