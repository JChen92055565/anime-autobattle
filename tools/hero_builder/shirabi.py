"""Shirabi, Ninefold Fox: a fox spirit in white and vermilion with nine tails and an iron war fan."""
import sys
from armor import *

WHITE_HAIR = ['#8c7890', '#bdaabd', '#d6cad4', '#e2dae0']


def build(base, out):
    h = Hero(base)
    h.dim = .78
    # The sample's cat ears and twin tails make room for fox ears and long hair.
    h.drop_hair(lambda lo, hi: (hi[1] > 1.655 and hi[2] < .065 and max(abs(lo[0]), abs(hi[0])) > .125) or max(abs(lo[0]), abs(hi[0])) > .135)
    h.drop('Tops', 'Shoes')
    # A grown-up figure: longer legs, wider shoulders.
    h.reshape(thick={'C_UpperChest': 1.03},
              shift={'C_Hips': (0, 0.085, 0), 'L_LowerLeg': (0, -0.04, 0), 'R_LowerLeg': (0, -0.04, 0), 'L_Foot': (0, -0.045, 0), 'R_Foot': (0, -0.045, 0),
                     'C_Spine': (0, 0.01, 0), 'L_UpperArm': (-0.01, 0, 0), 'R_UpperArm': (0.01, 0, 0)})
    leg_colliders(h)
    h.recolor('F00_000_Hair_00_01', WHITE_HAIR)
    h.recolor('F00_000_Hair_00_02', ['#ff9a6a', '#ffd9c2'])
    h.recolor('F00_000_00_EyeIris', ['#5a1206', '#e2590f', '#ffb32e', '#fff0a8'])
    h.recolor('F00_000_00_FaceEyeline', ['#7a1420', '#c22a2c'])
    h.recolor('F00_000_00_FaceBrow', ['#b99aa8', '#d8c0c8'])

    white = h.swatch((0, '#ffffff'), (1, '#f1e8ee'))
    under = h.swatch((0, '#fdf8f8'), (1, '#efe4ea'))
    stocking = h.swatch((0, '#2a1d2b'), (1, '#1b1320'))
    red = h.swatch((0, '#e8452c'), (.55, '#c52a22'), (.8, '#d8461f'), (.9, '#ff8a2e'), (.94, '#ffd27a'), (.96, '#ffffff'), (1, '#fff3e0'))
    collar = h.swatch((0, '#ffc95e'), (.14, '#ffc95e'), (.16, '#d8331f'), (1, '#b3221c'))
    obi = h.swatch((0, '#ffc95e'), (.09, '#ffc95e'), (.1, '#3a1626'), (.5, '#5a1f33'), (.9, '#3a1626'), (.91, '#ffc95e'), (1, '#ffc95e'))
    gold = h.swatch((0, '#ffe7a3'), (1, '#e79a2c'))
    fur = h.swatch((0, '#e9b996'), (.25, '#f6dcc8'), (.5, '#fff8f2'), (.68, '#ffe2c4'), (.82, '#ffa14d'), (1, '#ff5a1c'))
    sole = h.swatch((0, '#4a1a22'), (1, '#1d1018'))
    inside = h.swatch((0, '#ffe9dc'), (1, '#ff9f78'))
    glow = h.swatch((0, '#ffa040'), (1, '#ff7a20'))

    ground = h.pos('L_Foot')[1]
    top = h.pos('C_Neck')[1]        # everything on the body is measured from the neck down
    waist = h.pos('C_Spine')[1] + .035
    h.shell(lambda p: waist - .1 < p[1] < top + .02 and abs(p[0]) < .58, .005, under, lambda p: .5)
    h.shell(lambda p: ground - .05 < p[1] < ground + .3 and abs(p[0]) < .3, .004, stocking, lambda p: .3)
    h.shell(lambda p: ground + .25 < p[1] < waist - .06 and abs(p[0]) < .3, .005, h.swatch((0, '#c52a22'), (1, '#c52a22')), lambda p: .3)  # so a knee that pokes through the skirt isn't seen

    # The kimono: white on top, a long vermilion skirt with a band of flame at the hem.
    wave = lambda u: .025 * np.sin(u * np.pi * 10)
    coat(h, 'Skirt', (white, red), top=top - .015, waist=waist, hem=ground + .10, open_top=2, open_hem=9, extra=.018, flare=.26, chains=10, jag=wave, stiff=.7, gravity=.3)
    for s in (-1, 1):
        # collar: from the side of the neck, crossing over the chest
        def band(u, v, s=s):
            k = u if s > 0 else 1 - u
            a = 74 * (1 - k) ** .8 - 20 * k
            y = top + .012 - (top - waist - .07) * k ** 1.15
            return around(h, y + (.5 - v) * .045 * (.5 + k), s * a + (.5 - v) * -10 * s, .034 + (.006 if s > 0 else 0))
        h.grid(band, 22, 4, collar, thick=.008)
    h.grid(lambda u, v: around(h, top + .005 + .04 * (1 - v), 60 + 240 * u, .006 + .022 * (1 - v)), 24, 4, collar, weights='C_UpperChest', thick=.009)
    belt(h, waist + .035, .13, obi, extra=.034, bulge=.008, bone='C_Spine')
    belt(h, waist + .035, .02, gold, extra=.05, bulge=.004, bone='C_Spine')
    # a round clasp like a small sun, and two gold cords
    c = around(h, waist + .035, 0, .062)
    h.ball(c, (.03, .03, .014), gold, 'C_Spine'); h.ball(c - V(0, 0, .008), (.018, .018, .012), glow, 'C_Spine', mat='GLOW')
    for s in (-1, 1):
        a = around(h, waist + .02, s * 9, .06)
        pts = [a + V(s * .012 * i, -.085 * i, -.012 * i) for i in range(5)]
        ids = h.chain('Cord%d' % s, 'C_Hips', pts, .3, .35, .3)
        h.tube(pts, [(.006, .006)] * 2, gold, lambda p, q=ids: h.bend(p, q), seg=6)
        h.ball(pts[-1], .017, gold, ids[-1], seg=10)

    for side in 'LR':
        s = -1 if side == 'L' else 1
        # wide hanging sleeves
        sleeve(h, side, h.swatch((0, '#ffffff'), (.6, '#fff4ee'), (.8, '#ffc08a'), (.9, '#f2622a'), (.95, '#ffd27a'), (1, '#ffffff')), end=.86,
               sizes=((.07, .072), (.068, .066), (.1, .07), (.175, .085)), drop=.115)
        shoe(h, side, sole)
        h.ball(h.pos(side + '_Hand') - V(s * .012, 0, 0), (.012, .034, .034), gold, side + '_LowerArm', seg=12)

    head = h.pos('C_Head')
    crown = head + V(0, .205, 0)
    fur_out = h.swatch((0, '#ffb27a'), (.22, '#fff3ea'), (1, '#ffffff'))
    # fox ears: a curved shell, soft inside, with a tuft
    for s in (-1, 1):
        foot = crown + V(s * .068, -.022, .012); tip = foot + V(s * .046, .175, .012)
        axis = unit(tip - foot); wide = unit(V(1, -s * .25, .15) - axis * (V(1, -s * .25, .15) @ axis)); deep = np.cross(wide, axis) * (1 if np.cross(wide, axis)[2] > 0 else -1)

        def ear(u, v, k=1.0):
            a = np.radians(-88 + 176 * u); r = .052 * k * (1 - v ** 1.5) ** .75 * (1 + .25 * np.sin(v * np.pi))
            return foot + (tip - foot) * v * (.94 if k < 1 else 1) + wide * np.sin(a) * r + deep * np.cos(a) * r * .55
        h.grid(lambda u, v: ear(1 - u, 1 - v), 14, 10, fur_out, weights='C_Head', thick=.007)
        h.grid(lambda u, v: ear(u, 1 - v, .84) - deep * .002, 12, 8, inside, weights='C_Head', thick=.003)
        for k in (-1, 0, 1):
            p = foot + wide * k * .018 - deep * .004
            lock(h, [p, p + axis * .05 - deep * .01, p + axis * .1 + wide * k * .008 - deep * .004], .011, 0, 'C_Head', mat='CLOTH', sw=white, side=wide, n=7)
        # a gold bell on a red cord at each ear
        p = crown + V(s * .1, -.045, -.03)
        h.ball(p, .013, gold, 'C_Head', seg=10)
        h.ball(p + V(0, .02, 0), (.016, .008, .012), collar, 'C_Head', seg=8)

    # long hair down the back, on three swinging chains
    rng = np.random.default_rng(9)
    rows = []
    for k, x in enumerate((-.065, 0, .065)):
        pts = [head + V(x, .11, .085), head + V(x * 1.25, 0, .115), head + V(x * 1.5, -.16, .125), head + V(x * 1.7, -.36, .12), head + V(x * 1.9, -.56, .13), head + V(x * 2, -.72, .15)]
        rows.append((pts, h.chain('BackHair%d' % k, 'C_Head', pts, .55, .4, .22, .03)))
    for i in range(19):
        f = (i - 9) / 9
        pts0, ids = rows[int(np.clip(round(f * 1.4), -1, 1)) + 1]
        end = rng.uniform(0, .1) + .13 * abs(f)
        edge = V(.1 * f, 0, -.055 * f * f)
        pts = [head + V(.082 * f, .13 - .02 * abs(f), .075 - .055 * f * f)]
        for m, p in enumerate(pts0[1:]):
            y = p[1] + (end if m == 4 else 0)
            pts.append(V(0, y, p[2]) + edge * (1 + .22 * m) + V(rng.uniform(-.008, .008), 0, (i % 2) * .016))
        lock(h, pts, .03, .06 + .045 * i, lambda p, q=ids: h.bend(p, q), depth=.42, side=V(1, 0, .5 * -f), n=18, profile=(.7, 1, 1.1, 1.1, .8, .04))
    # two long locks in front, tied with red cord
    for s in (-1, 1):
        a = head + V(s * .098, .1, -.045)
        pts = [a, a + V(s * .012, -.12, -.03), a + V(s * .004, -.26, -.07), a + V(-s * .004, -.42, -.075), a + V(s * .004, -.55, -.055)]
        ids = h.chain('Front%d' % s, 'C_Head', pts, .7, .4, .15)
        for k in (-1, 1):
            lock(h, [p + V(k * .009, 0, 0) for p in pts], .018, .35 + .1 * k, lambda p, q=ids: h.bend(p, q), n=14, side=V(1, 0, .4 * s), depth=.5)
        m = pts[2]
        h.tube([m + V(0, .02, 0), m - V(0, .025, 0)], [(.021, .016)] * 2, collar, lambda p, q=ids: h.bend(p, q), smooth=4)

    # nine tails, fanned out behind her
    root = h.spine(waist - .06) + V(0, 0, .1)
    for i in range(9):
        f = (i - 4) / 4
        a = np.radians(84 * f)
        out_dir = V(np.sin(a), np.cos(a) * .92 + .08, 0)
        ln = .92 - .1 * abs(f) + (.05 if i % 2 else 0)
        back = .13 + .05 * (i % 2)
        curl = V(np.sin(a) * .35 + .14 * (f if f else .3), .3, .0)
        pts = [root + V(.02 * f, 0, 0), root + out_dir * .1 * ln + V(0, -.05, back * .9), root + out_dir * .34 * ln + V(0, -.06, back * 1.9),
               root + out_dir * .62 * ln + V(0, 0, back * 2.1), root + out_dir * .86 * ln + curl * .12 + V(0, .02, back * 1.7), root + out_dir * ln + curl * .3 + V(0, .03, back * 1.1)]
        ids = h.chain('Tail%d' % i, 'C_Hips', pts, 1.6, .5, .0, .03, collide=False)
        w = lambda p, q=ids: h.bend(p, q)
        h.tube(pts, [(.016, .016), (.045, .042), (.082, .076), (.098, .09), (.07, .064), (.002, .002)], fur, w, seg=10, smooth=20)
        # tufts, so the end looks like fur and not like a balloon
        t1 = unit(pts[4] - pts[3]); sidew = unit(np.cross(t1, V(0, 0, 1)))
        for k in range(5):
            b = 2 * np.pi * k / 5 + i
            away = sidew * np.cos(b) + np.cross(t1, sidew) * np.sin(b)
            p0 = pts[3] + away * .058
            lock(h, [p0, p0 + t1 * .1 + away * .038, p0 + t1 * .24 + away * .03], .036, 0, w, mat='CLOTH',
                 sw=h.swatch((0, '#ffffff'), (.35, '#ffe0c0'), (1, '#ff7a2c')), side=np.cross(t1, away), depth=.5, n=8, profile=(.4, 1, .8, .04))
    h.save(out, 'Shirabi')


def weapon(out):
    """An iron war fan, half open, with fire in its paper."""
    p = Prop()
    iron = p.swatch((0, '#3b2b36'), (.6, '#241a25'), (1, '#ffc95e'))
    paper = p.swatch((0, '#fff8ee'), (.35, '#ffe9cf'), (.6, '#ffb25a'), (.82, '#f0521f'), (1, '#a81c1c'))
    gold = p.swatch((0, '#ffe7a3'), (1, '#e79a2c'))
    glow = p.swatch((0, '#ff9a35'), (1, '#ff9a35'))
    red = p.swatch((0, '#e0402a'), (1, '#8e1a1c'))
    ribs, half, reach, base = 11, np.radians(68), .48, V(0, .03, 0)
    ray = lambda a: V(np.sin(a), np.cos(a), 0)
    at = lambda a, r, z=0.0: base + ray(a) * r + V(0, 0, z)
    for i in range(ribs):
        a = -half + 2 * half * i / (ribs - 1)
        thick = 1.7 if i in (0, ribs - 1) else 1
        p.tube([at(a, 0), at(a, .25), at(a, reach + .03)], [(.007 * thick, .004), (.0085 * thick, .004), (.006 * thick, .003)], iron, 0, seg=4, side=np.cross(ray(a), V(0, 0, 1)), smooth=4)
    folds = (ribs - 1) * 4
    pleat = lambda u: .007 * (abs((u * (ribs - 1) * 2) % 2 - 1) - .5)
    p.grid(lambda u, v: at(half - 2 * half * u, .17 + (reach - .17) * v, pleat(u)), folds + 1, 7, paper, weights=0, thick=.003)
    rim = [at(-half + 2 * half * i / 32, reach + .004) for i in range(33)]
    p.tube(rim, [(.007, .005)] * 2, glow, 0, seg=5, side=V(0, 0, 1), mat='GLOW', smooth=0)
    # a sun on the paper, on both sides
    for z in (-1, 1):
        p.ball(at(0, .34, z * .006), (.04, .04, .004), gold, 0)
    # handle
    p.tube([V(0, -.12, 0), V(0, .06, 0)], [(.015, .011), (.018, .012), (.014, .01)], red, 0, smooth=8)
    p.ball(V(0, .035, 0), (.022, .022, .018), gold, 0); p.ball(V(0, -.125, 0), (.017, .012, .014), gold, 0)
    for k in (-1, 0, 1):
        p.tube([V(0, -.13, 0), V(.012 * k, -.2, 0), V(.02 * k, -.29, 0)], [(.004, .004), (.007, .006), (.002, .002)], red, 0, seg=5, smooth=6)
    p.save(out, 'ShirabiFan')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2] + '/shirabi.vrm')
    weapon(sys.argv[2] + '/weapons/shirabi.glb')
