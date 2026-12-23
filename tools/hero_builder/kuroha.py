"""Kuroha, Eclipse Wanderer: a swordfighter in a raven-feather coat with teal light in it."""
import sys
from armor import *


def build(base, out):
    h = Hero(base)
    h.drop('Tops', 'Gear', 'Shoes')
    h.reshape(thick={'C_UpperChest': 1.04, 'L_UpperArm': 1.08, 'R_UpperArm': 1.08},
              shift={'L_UpperArm': (-0.012, 0, 0), 'R_UpperArm': (0.012, 0, 0), 'C_Spine': (0, 0.02, 0)})
    leg_colliders(h)
    h.recolor('F00_000_Hair', ['#10121f', '#1e2238', '#333c5c', '#2f7f8c', '#6dffe6'])
    h.recolor('M00_000_00_EyeIris', ['#03231f', '#0e8f82', '#4dffe4', '#d8fff8'])
    h.tint('M00_000_00_EyeHighlight', (0.7, 1.1, 1.1, 1))
    h.recolor('M00_001_01_Bottoms', ['#171927', '#272b40', '#41486a'])
    h.recolor('M00_000_00_FaceBrow', ['#0a0b12', '#141824'])

    under = h.swatch((0, '#4a4f68'), (1, '#2b2e42'))
    coat_top = h.swatch((0, '#2c3152'), (1, '#1f2340'))
    coat_low = h.swatch((0, '#1f2340'), (.6, '#1a1e38'), (.86, '#0e3b41'), (.95, '#1fa898'), (1, '#7dffe9'))
    trim = h.swatch((0, '#8ffbe9'), (1, '#1fae9d'))
    silver = h.swatch((0, '#dfe8f2'), (1, '#6f7d94'))
    leather = h.swatch((0, '#2b2f3d'), (.12, '#2b2f3d'), (.13, '#8ea4b8'), (.2, '#8ea4b8'), (.21, '#2a2f45'), (1, '#1c2032'))
    sash = h.swatch((0, '#2fd0bd'), (.5, '#168e84'), (1, '#0c5f5b'))
    feather = h.swatch((0, '#171a2c'), (.55, '#262b47'), (.8, '#17525a'), (1, '#6fffe8'))
    glow = h.swatch((0, '#5dffe6'), (1, '#5dffe6'))

    h.shell(lambda p: .93 < p[1] < 1.505 and abs(p[0]) < .42, .006, under, lambda p: (1.47 - p[1]) * 1.5)
    jag = lambda u: 0.09 * abs(((u * 9) % 1) - 0.5) - 0.06 * np.sin(u * np.pi) + (0.12 if u < 0.12 or u > 0.88 else 0)
    coat(h, 'Coat', (coat_top, coat_low), hem=0.33, open_top=24, open_hem=52, jag=jag, flare=0.17)
    # collar standing up around the neck
    h.grid(lambda u, v: around(h, 1.42 + 0.115 * (1 - v), 32 + 296 * u, -0.012 + 0.05 * (1 - v)), 30, 6, h.swatch((0, '#7dffe9'), (.12, '#1fa898'), (.16, '#2c3152'), (1, '#1f2340')), weights='C_UpperChest', thick=0.012)
    belt(h, 1.02, 0.1, sash, extra=0.045)
    belt(h, 1.02, 0.022, silver, extra=0.062, bulge=0.004)
    # the knot of the sash, with two ends that swing
    for k, (x, l) in enumerate(((0.07, 0.42), (0.105, 0.34))):
        top = around(h, 1.0, 20 + 14 * k, 0.06)
        pts = [top + V(0.02 * i / 4, -l * i / 4, -0.01 * i / 4) for i in range(5)]
        ids = h.chain('Sash%d' % k, 'C_Hips', pts, 0.3, 0.35, 0.3)
        h.tube(pts, [(0.018, 0.005), (0.028, 0.005), (0.034, 0.005)], sash, lambda p, ids=ids: h.bend(p, ids), seg=6)
    h.ball(around(h, 1.01, 24, 0.065), (0.035, 0.03, 0.025), sash, 'C_Hips')
    for side in 'LR':
        sleeve(h, side, h.swatch((0, '#2c3152'), (.8, '#1a1e38'), (.9, '#0e4f52'), (.97, '#2fd0bd'), (1, '#8ffbe9')), end=0.8,
               sizes=((0.075, 0.08), (0.072, 0.072), (0.085, 0.08), (0.15, 0.09)), drop=0.07)
        s = -1 if side == 'L' else 1
        a, b = h.pos(side + '_LowerArm'), h.pos(side + '_Hand')
        h.tube([a + (b - a) * .45, b - V(s * .005, 0, 0)], [(0.04, 0.042), (0.034, 0.038)], leather, side + '_LowerArm', smooth=6)
        boot(h, side, leather, top=0.47, wide=(0.066, 0.058, 0.064, 0.082))
        shoe(h, side, h.swatch((0, '#3a4160'), (1, '#1c2032')))
        for y in (0.27,):
            k, f = h.pos(side + '_LowerLeg'), h.pos(side + '_Foot'); c = k + (f - k) * ((k[1] - y) / (k[1] - f[1]))
            h.grid(lambda u, v: V(c[0], y + 0.02 * (0.5 - v), c[2] + 0.006) + V(np.sin(2 * np.pi * u), 0, -1.1 * np.cos(2 * np.pi * u)) * (0.076 if y < .3 else .079), 18, 3, silver, weights=side + '_LowerLeg', wrap=True)
    # a mantle of raven feathers, two rows over the shoulders and back
    rng = np.random.default_rng(4)
    for row, (n, y, ln, w) in enumerate(((15, 1.40, 0.24, 0.036), (17, 1.44, 0.17, 0.032))):
        for i in range(n):
            a = 48 + 264 * i / (n - 1)
            r = np.radians(a)
            out_dir = V(np.sin(r), 0, -np.cos(r))
            wide = abs(np.sin(r))
            p0 = around(h, y, a, 0.02 + 0.015 * row)
            if wide > 0.55:
                p0 = p0 * V(1, 1, 1) + V(0, 0.015, 0)
            l = ln * rng.uniform(.85, 1.15)
            pts = [p0, p0 + out_dir * l * (.38 + .25 * wide) - UP * l * .22, p0 + out_dir * l * (.55 + .35 * wide) - UP * l * .75]
            shoulder = 'C_UpperChest' if wide < .62 else ('R_Shoulder' if np.sin(r) > 0 else 'L_Shoulder')
            lock(h, pts, w, 0, shoulder, depth=0.22, side=np.cross(out_dir, UP), mat='CLOTH', sw=feather, n=8, profile=(.6, 1, .95, .06))
    # eclipse brooch
    c = around(h, 1.405, 22, 0.045)
    # long hair tied at the back: seven locks on two swinging chains
    head = h.pos('C_Head')
    tie = head + V(0, 0.17, 0.125)
    tail = [tie, tie + V(0, 0.03, 0.09), tie + V(0, -0.12, 0.17), tie + V(0, -0.34, 0.17), tie + V(0, -0.58, 0.14), tie + V(0, -0.8, 0.16)]
    ids = h.chain('Ponytail', 'C_Head', tail, 0.45, 0.4, 0.2, 0.03)
    for i in range(11):
        f = (i - 5) / 5
        off = V(0.055 * f, 0, 0.02 * np.cos(f * 2) - .01)
        pts = [tail[0] + off * .25] + [p + off * k + V(rng.uniform(-.012, .012), rng.uniform(-.02, .02), rng.uniform(-.015, .015)) for p, k in zip(tail[1:], (.8, 1.1, 1.2, 1, 1.1))]
        cut = rng.uniform(.0, .16) + .1 * abs(f)
        pts[-1] = pts[-1] + V(0, cut, 0)
        lock(h, pts, 0.036, 0.1 + 0.07 * i, lambda p: h.bend(p, ids), depth=.5, side=V(1, 0, 0), n=20, profile=(.5, 1, 1.1, 1, .75, .04))
    h.tube([tie - V(0, 0, .02), tie + V(0, .012, .035)], [.036, .034], trim, 'C_Head', smooth=4)
    # two long locks in front of the ears
    for s in (-1, 1):
        a = head + V(s * .108, .12, -.055)
        pts = [a, a + V(s * .012, -.1, -.012), a + V(s * .004, -.22, -.02), a + V(-s * .008, -.32, -.012)]
        ids2 = h.chain('Lock%d' % s, 'C_Head', pts, .7, .4, .1)
        lock(h, pts, .017, .3, lambda p, q=ids2: h.bend(p, q), n=12, side=V(0, 0, 1))
    # scabbard on the left hip
    a = around(h, 1.0, 275, 0.075)
    d = unit(V(-0.05, -0.28, 1.0))
    h.tube([a - d * .22, a + d * .1, a + d * .42 + V(0, .015, 0), a + d * .74 + V(0, .06, 0)], [(.017, .03), (.017, .029), (.016, .027), (.013, .02)],
           h.swatch((0, '#dfe8f2'), (.05, '#8494aa'), (.055, '#10131d'), (.9, '#0c0e16'), (.905, '#2fd0bd'), (1, '#8ffbe9')), 'C_Hips', side=V(1, 0, 0))
    h.save(out, 'Kuroha')


def weapon(out):
    p = Prop()
    blade = p.swatch((0, '#2a3040'), (.5, '#141822'), (1, '#0b0d14'))
    edge = p.swatch((0, '#5dffe6'), (1, '#5dffe6'))
    wrap = p.swatch((0, '#0f1118'), (.2, '#25d0bc'), (.21, '#0f1118'), (.4, '#0f1118'), (.41, '#25d0bc'), (.45, '#0f1118'), (.65, '#0f1118'), (.66, '#25d0bc'), (.7, '#0f1118'), (1, '#0f1118'))
    silver = p.swatch((0, '#e8f0f8'), (1, '#7c8aa2'))
    curve = lambda t: V(0.075 * t * t, 0.13 + 1.08 * t, 0)     # the blade bends away from the edge
    pts = [curve(t) for t in np.linspace(0, 1, 9)]
    p.tube(pts, [(.021, .0065), (.02, .006), (.019, .006), (.017, .005), (.002, .002)], blade, 0, side=V(1, 0, 0), shape=[(1, 0), (0, 1), (-1.0, 0), (0, -1)], smooth=24)
    p.tube([q - V(.0205, 0, 0) for q in pts[:-1]] + [pts[-1] + V(-.004, .012, 0)], [(.005, .0035), (.005, .0035), (.004, .003), (.001, .001)], edge, 0, side=V(1, 0, 0), seg=4, mat='GLOW', smooth=24)
    p.tube([V(0, -.17, 0), V(0, .12, 0)], [(.0165, .013), (.0145, .011), (.0165, .013)], wrap, 0, smooth=10)
    p.tube([V(0, .1, 0), V(0, .135, 0)], [(.024, .012), (.022, .009)], silver, 0, smooth=3)
    p.tube([V(0, -.19, 0), V(0, -.165, 0)], [(.017, .014), (.019, .016)], silver, 0, smooth=3)
    # the guard is a crescent around a black sun
    ring = [V(np.cos(a) * .052, .115, np.sin(a) * .04) for a in np.linspace(0, 2 * np.pi, 25)]
    p.tube(ring, [.0075, .0075], silver, 0, smooth=0, seg=6, side=UP)
    p.tube([V(0, .106, 0), V(0, .124, 0)], [(.05, .038), (.05, .038)], blade, 0, smooth=3, seg=20)
    p.save(out, 'KurohaBlade')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2] + '/kuroha.vrm')
    weapon(sys.argv[2] + '/weapons/kuroha.glb')
