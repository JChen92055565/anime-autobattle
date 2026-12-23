"""Gravemaw, The World Eater: a horned giant in black plate, with a second mouth in his belly."""
import sys
from armor import *


def tooth(h, at, d, l, w, sw, bone):
    d = unit(d)
    h.tube([at, at + d * l * .5, at + d * l], [w, w * .72, .0008], sw, bone, seg=6, smooth=5)


def build(base, out):
    h = Hero(base)
    h.drop('Tops', 'Gear', 'Bottoms', 'Shoes', 'Hair', 'FACE', 'EYE', 'Face_00')
    arm = {k: v for s in 'LR' for k, v in ((s + '_UpperArm', 1.75), (s + '_LowerArm', 1.65), (s + '_Hand', 1.35), (s + '_UpperLeg', 1.35), (s + '_LowerLeg', 1.3))}
    h.reshape(thick={'C_UpperChest': (1.5, 1, 1.55), 'C_Chest': (1.45, 1, 1.5), 'C_Spine': (1.42, 1, 1.5), 'C_Hips': (1.28, 1, 1.35), 'C_Neck': 1.7, **arm},
              shift={'L_Shoulder': (-.03, .0, 0), 'R_Shoulder': (.03, .0, 0), 'L_UpperArm': (-.075, .01, 0), 'R_UpperArm': (.075, .01, 0), 'C_UpperChest': (0, .03, 0), 'C_Neck': (0, -.03, -.03),
                     'L_UpperLeg': (-.03, 0, 0), 'R_UpperLeg': (.03, 0, 0), 'L_LowerArm': (-.02, 0, 0), 'R_LowerArm': (.02, 0, 0)})
    leg_colliders(h)
    h.tint('M00_001_00_Body', (.42, .33, .42)); h.tint('M00_000_00_Face_00', (.42, .33, .42))

    skin = h.swatch((0, '#4a3546'), (1, '#33232f'))
    plate = h.swatch((0, '#5b4358'), (.7, '#33232f'), (.86, '#2a1b27'), (.9, '#8c2b40'), (1, '#c2405a'))
    dark = h.swatch((0, '#453040'), (1, '#1f131d'))
    bone = h.swatch((0, '#b09a80'), (.4, '#e9dcc2'), (1, '#fff8e8'))
    horn = h.swatch((0, '#2a1b27'), (.45, '#6b4a52'), (.8, '#d9c4a8'), (1, '#fff2d8'))
    glow = h.swatch((0, '#ff2f55'), (1, '#ff2f55'))
    rag = h.swatch((0, '#7d1f38'), (.7, '#4a1226'), (1, '#1f0913'))
    mane = h.swatch((0, '#1c1119'), (.5, '#3a1a2a'), (.8, '#a3213f'), (1, '#ff5a72'))

    h.shell(lambda p: .06 < p[1] < 1.58 and abs(p[0]) < .72, .004, skin, lambda p: .5)
    h.shell(lambda p: 1.27 < p[1] < 1.6 and abs(p[0]) < .27, .03, plate, lambda p: .25)
    # chest and back armour, open over the belly
    chest_plate(h, plate, top=1.45, bottom=1.24, extra=.045, ridge=.03, a0=-86, a1=86)
    chest_plate(h, plate, top=1.47, bottom=1.12, extra=.04, ridge=.03, a0=-90, a1=90, back=True)
    # the mouth in the belly
    c = around(h, 1.12, 0, .0)
    zf = c[2] - .045
    W, H = .17, .105
    lip = [V(np.cos(a) * W, 1.12 + np.sin(a) * H * (1 + .25 * abs(np.cos(a))), zf + .10 * np.cos(a) ** 2) for a in np.linspace(0, 2 * np.pi, 33)]
    h.tube(lip, [.03, .03], plate, 'C_Spine', seg=9, smooth=0, side=V(0, 0, 1))
    h.grid(lambda u, v: V(np.cos(2 * np.pi * u) * W * (1 - v) , 1.12 + np.sin(2 * np.pi * u) * H * (1 - v), zf + .012 + .10 * np.cos(2 * np.pi * u) ** 2 * (1 - v) - .03 * v), 24, 4, glow, weights='C_Spine', wrap=True, mat='GLOW', thick=.004)
    for a in np.linspace(12, 168, 9):
        for sgn in (1, -1):
            r = np.radians(a * sgn)
            l = (.088 if abs(a - 90) > 12 else .07) * (.75 + .25 * np.sin(np.radians(a)))
            p = V(np.cos(r) * W * .95, 1.12 + np.sin(r) * H * 1.05, zf + .085 * np.cos(r) ** 2 - .024)
            tooth(h, p + V(.008 * sgn, 0, 0), V(-np.cos(r) * .35, -np.sin(r), -.12), l, .0165, bone, 'C_Spine')
    belt(h, .955, .075, dark, extra=.04, bulge=.02)
    for i in range(-3, 4):   # skulls and claws on the belt
        p = around(h, .955, i * 24, .075)
        tooth(h, p + UP * .02, V(0, -1, -.1), .1, .018, bone, 'C_Hips')
    jag = lambda u: .1 * abs(((u * 7.3) % 1) - .5) + .05 * np.sin(u * 23)
    coat_skirt(h, rag, jag)
    for side in 'LR':
        s = -1 if side == 'L' else 1
        pauldron(h, side, plate, size=.2, layers=3, lift=.05, spread=1.25, spikes=[(62, .36, .045), (28, .28, .04), (98, .24, .036)], spike_sw=horn)
        limb_plate(h, side + '_UpperArm', side + '_LowerArm', .098, .088, plate, side + '_UpperArm', .55, .9)
        gauntlet(h, side, plate, dark, r=(.115, .078), claws=bone, flare=.03)
        a, b = h.pos(side + '_LowerArm'), h.pos(side + '_Hand')
        for f in (.3, .55, .8):
            tooth(h, a + (b - a) * f + V(0, .08, 0), V(-s * .45, 1, 0), .12, .024, horn, side + '_LowerArm')
        # glowing cracks
        for q, (x, y) in enumerate(((-.03, .02), (.03, -.02), (0, .06))):
            h.plate([(-.006, -.05), (.012, -.01), (-.004, .012), (.008, .055), (-.014, .015), (.0, -.008)], .006, glow, side + '_UpperLeg', at=h.pos(side + '_UpperLeg') + V(s * .02 + x, -.2 + y * 2, -.145), x=(-1, 0, 0), bevel=.3, mat='GLOW')
        limb_plate(h, side + '_UpperLeg', side + '_LowerLeg', .145, .112, plate, side + '_UpperLeg', .3, .88)
        greave(h, side, plate, dark, plate, r=(.118, .088), knee=.1, toe_claws=(-.035, 0, .035))
        k = h.pos(side + '_LowerLeg')
        tooth(h, k + V(0, .05, -.13), V(0, .7, -1), .15, .034, horn, side + '_LowerLeg')
    # head: a beast skull with jaws around burning eyes
    head = h.pos('C_Head'); hc = head + V(0, .125, -.015)
    h.ball(hc, (.142, .165, .165), dark, 'C_Head', seg=22)

    def snout(u, v):
        a = np.radians(-100 + 200 * u)
        return hc + V(np.sin(a) * (.15 - .055 * v), .105 - .11 * v - .012 * np.cos(a * 3), -np.cos(a) * (.15 + .09 * v) - .02 * v)
    h.grid(snout, 22, 8, plate, weights='C_Head', thick=.02)
    h.grid(lambda u, v: hc + V(np.sin(np.radians(-105 + 210 * u)) * (.125 - .02 * (1 - v)), -.15 + .06 * (1 - v), -np.cos(np.radians(-105 + 210 * u)) * (.17 + .03 * (1 - v))), 22, 6, plate, weights='C_Head', thick=.02)
    for x in np.linspace(-1, 1, 7):
        a = np.radians(x * 62)
        tooth(h, hc + V(np.sin(a) * .1, -.0, -np.cos(a) * .235), V(-np.sin(a) * .1, -1, .05), .075 + .025 * (abs(x) > .5), .014, bone, 'C_Head')
        tooth(h, hc + V(np.sin(a) * .1, -.1, -np.cos(a) * .19), V(0, 1, -.15), .055, .0125, bone, 'C_Head')
    h.ball(hc + V(0, -.045, -.12), (.085, .045, .06), glow, 'C_Head', mat='GLOW')
    for s in (-1, 1):
        h.plate([(-.042, .012), (.0, .026), (.04, .0), (.0, -.012)], .008, glow, 'C_Head', at=hc + V(s * .066, .062, -.186), x=unit(V(s, -.25, .45)), y=unit(V(.0, 1, .25)), bevel=.2, mat='GLOW')
        # great curved horns
        b = hc + V(s * .1, .115, .0)
        h.tube([b, b + V(s * .14, .06, .04), b + V(s * .24, .19, .02), b + V(s * .2, .36, -.08), b + V(s * .1, .45, -.16)], [.052, .046, .036, .022, .001], horn, 'C_Head', seg=10, smooth=20)
        b = hc + V(s * .125, .02, -.05)
        h.tube([b, b + V(s * .06, -.03, -.07), b + V(s * .06, .03, -.17), b + V(s * .03, .1, -.2)], [.026, .023, .014, .001], horn, 'C_Head', seg=8, smooth=12)
    # mane down the neck and back
    rng = np.random.default_rng(9)
    pts = [hc + V(0, .06, .09), hc + V(0, .03, .24), hc + V(0, -.2, .33), hc + V(0, -.42, .33), hc + V(0, -.62, .3)]
    ids = h.chain('Mane', 'C_Head', pts, .6, .4, .2, .04)
    for i in range(24):
        a = rng.uniform(-1, 1); q = rng.uniform(0, 1)
        o = V(.13 * a, .06 * (1 - a * a) - .1 * q, .02 - .06 * abs(a))
        l = rng.uniform(.62, 1.1)
        path = [pts[0] + o * .9] + [pts[0] + (p - pts[0]) * l + V(.17 * a, rng.uniform(-.03, .03), rng.uniform(-.03, .05) - .05 * abs(a)) for p in pts[1:]]
        lock(h, path, .038, 0, lambda p: h.bend(p, ids), depth=.5, mat='CLOTH', sw=mane, side=V(1, 0, 0), n=12)
    h.save(out, 'Gravemaw')


def coat_skirt(h, sw, jag):
    """A torn cloth around the hips, open at the front of the legs."""
    for name, a0, a1, hem in (('RagB', 105, 255, .3), ('RagF', -24, 24, .42)):
        def fn(u, v, a0=a0, a1=a1, hem=hem):
            a = a0 + (a1 - a0) * u
            r = np.radians(a)
            y = .95 + (hem + jag(u) - .95) * v
            return around(h, .95, a, .03) * V(1, 0, 1) + V(np.sin(r), 0, -np.cos(r)) * .12 * v + UP * y
        n = 4 if name == 'RagB' else 2
        ids = [h.chain('%s%d' % (name, k), 'C_Hips', [fn((k + .5) / n, v) for v in np.linspace(0, 1, 5)], .4, .4, .3, .03) for k in range(n)]
        nu, nv = 24 if n == 4 else 10, 12
        w = []
        for v in np.linspace(0, 1, nv):
            for u in np.linspace(0, 1, nu):
                f = np.clip(u * n - .5, 0, n - 1); a = int(min(f, n - 2)); f -= a
                g = v * 4; b = int(min(g, 3)); g -= b
                d = {}
                for c, cw in ((a, 1 - f), (a + 1, f)):
                    for r, rw in ((b, 1 - g), (b + 1, g)):
                        d[ids[c][max(r - 1, 0)]] = d.get(ids[c][max(r - 1, 0)], 0) + cw * rw
                w.append({q: x for q, x in d.items() if x > 1e-4})
        h.grid(fn, nu, nv, sw, weights=lambda p, w=w: w, thick=.012)


def weapon(out):
    """An axe whose head is a pair of jaws."""
    p = Prop()
    haft = p.swatch((0, '#2a1b27'), (.3, '#5a3d4c'), (.32, '#8c2b40'), (.36, '#8c2b40'), (.38, '#3a2633'), (1, '#4a3342'))
    plate = p.swatch((0, '#7a5a74'), (.6, '#4a3446'), (1, '#2a1b27')); edge = p.swatch((0, '#fff2e0'), (1, '#b7a08c'))
    bone = p.swatch((0, '#b09a80'), (.4, '#e9dcc2'), (1, '#fff8e8')); glow = p.swatch((0, '#ff2f55'), (1, '#ff2f55'))
    p.tube([V(0, -.42, 0), V(0, .3, 0), V(0, 1.12, 0)], [.022, .024, .028], haft, 0, smooth=14)
    p.tube([V(0, -.5, 0), V(0, -.4, 0)], [.004, .034], bone, 0, smooth=4, seg=6)
    sharp = [(1, 0), (.25, .8), (-.7, 1), (-1, .6), (-1, -.6), (-.7, -1), (.25, -.8)]
    for s, r, w in ((1, .3, 1.0), (-1, .22, .72)):
        arc = [V(s * (.06 + r * np.cos(a)), .8 + 1.35 * r * np.sin(a), 0) for a in np.linspace(-1.35, 1.35, 21)]
        side = V(s, 0, 0)
        p.tube([a - side * .02 for a in arc], [(.03 * w, .02), (.12 * w, .04), (.15 * w, .046), (.12 * w, .04), (.03 * w, .02)], plate, 0, side=side, shape=sharp, smooth=0)
        p.tube([a + side * .075 * w for a in arc], [(.02 * w, .008), (.075 * w, .02), (.095 * w, .024), (.075 * w, .02), (.012 * w, .006)], edge, 0, side=side, shape=sharp, smooth=0)
    for i, y in enumerate((.56, .66, .76, .86, .96)):   # teeth along both blades
        for z in (.03, -.03):
            p.tube([V(.27 - .025 * abs(i - 2), y, z), V(.36 - .02 * abs(i - 2), y + .005, z * 2.2), V(.45 - .03 * abs(i - 2), y + .015, z * 1.2)], [.022, .017, .001], bone, 0, smooth=5, seg=6)
    p.ball((0, .8, 0), (.085, .11, .075), glow, 0, mat='GLOW')
    for a in np.linspace(0, 2 * np.pi, 8, endpoint=False):
        d = V(np.cos(a) * .1, np.sin(a) * .13, 0)
        for z in (.05, -.05):
            p.tube([V(0, .8, z) + d, V(0, .8, z * 1.6) + d * .45], [.018, .001], bone, 0, smooth=3, seg=6)
    p.tube([V(0, 1.1, 0), V(0, 1.2, 0), V(.0, 1.36, 0)], [.04, .03, .001], bone, 0, smooth=6)
    p.save(out, 'GravemawAxe')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2] + '/gravemaw.vrm')
    weapon(sys.argv[2] + '/weapons/gravemaw.glb')
