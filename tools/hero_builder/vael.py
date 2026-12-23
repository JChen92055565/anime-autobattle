"""Vael, The Last Wall: a white and gold knight whose armour shines with sky-blue light."""
import sys
from armor import *


def build(base, out):
    h = Hero(base)
    h.dim = .84
    h.drop('Tops', 'Gear', 'Bottoms', 'Shoes')
    h.reshape(thick={'C_UpperChest': 1.12, 'C_Chest': 1.1, 'C_Spine': 1.08, 'L_UpperArm': 1.2, 'R_UpperArm': 1.2, 'L_LowerArm': 1.12, 'R_LowerArm': 1.12,
                     'L_UpperLeg': 1.12, 'R_UpperLeg': 1.12, 'L_LowerLeg': 1.08, 'R_LowerLeg': 1.08, 'C_Head': 0.96, 'C_Neck': 1.12},
              shift={'L_UpperArm': (-.03, 0, 0), 'R_UpperArm': (.03, 0, 0), 'C_Spine': (0, .02, 0), 'C_UpperChest': (0, .015, 0)})
    leg_colliders(h)
    h.recolor('F00_000_Hair', ['#8a7a5c', '#c9b485', '#efe0b4', '#fff6da', '#ffffff'])
    h.recolor('M00_000_00_EyeIris', ['#0b2c52', '#2b7fd0', '#8fd9ff', '#f0fbff'])
    h.tint('M00_000_00_EyeHighlight', (0.8, 1.0, 1.2))
    h.recolor('M00_000_00_FaceBrow', ['#a08a5c', '#d8c48e'])

    suit = h.swatch((0, '#3b4a74'), (1, '#28345a'))
    white = h.swatch((0, '#ffffff'), (.72, '#d7deee'), (.8, '#d7deee'), (.84, '#b8862f'), (.94, '#ffe08a'), (1, '#e0b04a'))
    plain = h.swatch((0, '#ffffff'), (1, '#c3cde2'))
    gold = h.swatch((0, '#fff0b0'), (.5, '#e9b84c'), (1, '#a87424'))
    cloth = h.swatch((0, '#4a86d8'), (.86, '#2a56a8'), (.88, '#f0c860'), (.94, '#f0c860'), (.95, '#ffffff'), (1, '#ffffff'))
    glow = h.swatch((0, '#7fd8ff'), (1, '#7fd8ff'))

    h.shell(lambda p: .06 < p[1] < 1.52 and abs(p[0]) < .7, .006, suit, lambda p: abs(p[0]))
    # body armour
    h.shell(lambda p: 1.2 < p[1] < 1.53 and abs(p[0]) < .175, .03, plain, lambda p: .3)
    chest_plate(h, white, top=1.44, bottom=1.14, extra=.04, ridge=.026)
    chest_plate(h, white, top=1.45, bottom=1.14, extra=.034, ridge=.01, back=True)
    waist_plates(h, white, top=1.16, bottom=1.02, extra=.03)
    h.grid(lambda u, v: around(h, 1.44 + .085 * (1 - v), 360 * u, .012 + .03 * (1 - v) ** 2), 30, 5, white, weights='C_UpperChest', wrap=True, thick=.012)
    belt(h, 1.0, .05, gold, extra=.06)
    c = around(h, 1.33, 0, .085)
    h.plate([(0, .06), (.034, 0), (0, -.075), (-.034, 0)], .016, glow, 'C_UpperChest', at=c, x=(-1, 0, 0), bevel=.4, mat='GLOW')
    ring = [c + V(np.sin(a) * .058, np.cos(a) * .085 - .006, .012 + .02 * abs(np.sin(a))) for a in np.linspace(0, 2 * np.pi, 25)]
    h.tube(ring, [.008, .008], gold, 'C_UpperChest', seg=6, smooth=0, side=V(0, 0, 1))
    # tabard in front, plates on the sides
    pts = [around(h, 1.0, 0, .07) + V(0, -.13 * i, -.004 * i) for i in range(5)]
    ids = h.chain('Tabard', 'C_Hips', pts, .4, .4, .35)
    h.grid(lambda u, v: pts[0] + V((2 * u - 1) * (.075 + .02 * v), -.55 * v - .05 * (1 - abs(2 * u - 1)) * v, -.02 * v + .02 * (2 * u - 1) ** 2), 9, 12, cloth, weights=lambda p: h.bend(p, ids), thick=.008)
    for a in (48, 92, -48, -92):
        tasset(h, a, .075, .25, white, leg=.45, tilt=.06, extra=.06)
        tasset(h, a, .06, .13, white, extra=.075, tilt=.1)
    for side in 'LR':
        s = -1 if side == 'L' else 1
        pauldron(h, side, white, size=.125, layers=3, lift=.045)
        limb_plate(h, side + '_UpperArm', side + '_LowerArm', .062, .058, white, side + '_UpperArm', .45, .85)
        gauntlet(h, side, white, plain, r=(.066, .048))
        e = h.pos(side + '_LowerArm')
        h.ball(e + V(0, 0, .022), (.045, .042, .042), gold, side + '_LowerArm')
        limb_plate(h, side + '_UpperLeg', side + '_LowerLeg', .108, .082, white, side + '_UpperLeg', .28, .86)
        greave(h, side, white, white, gold, r=(.084, .06), knee=.07)
        k, f = h.pos(side + '_LowerLeg'), h.pos(side + '_Foot')
        h.plate([(0, .12), (.012, 0), (0, -.13), (-.012, 0)], .008, glow, side + '_LowerLeg', at=k + (f - k) * .5 + V(0, 0, -.092), x=(-1, 0, 0), bevel=.4, mat='GLOW')
    cape(h, 'Cape', cloth, hem=.16, half=.17, flare=.42, out=.185)
    # winged crown
    head = h.pos('C_Head')
    hc = head + V(0, .165, -.005)
    h.grid(lambda u, v: hc + V(np.sin((u * 230 - 115) * np.pi / 180) * .158, .022 * (.5 - v) + .035 * np.exp(-((u - .5) * 9) ** 2) * (1 - v), -np.cos((u * 230 - 115) * np.pi / 180) * .168 - .012), 34, 4, gold, weights='C_Head', thick=.008)
    h.plate([(0, .035), (.014, 0), (0, -.022), (-.014, 0)], .009, glow, 'C_Head', at=hc + V(0, .015, -.185), x=(-1, 0, 0), bevel=.4, mat='GLOW')
    for s in (-1, 1):
        for i in range(4):
            q = hc + V(s * .16, .0 - .012 * i, -.02 + .02 * i)
            d = unit(V(s * (.35 + .12 * i), 1 - .28 * i, .75))
            l = .22 - .035 * i
            h.plate([(-.012, 0), (.016, .02), (.02, l * .6), (0, l), (-.012, l * .55)], .006, plain, 'C_Head', at=q, x=np.cross(d, V(s, 0, 0)), y=d, bevel=.35)
        h.ball(hc + V(s * .163, -.005, -.01), .02, gold, 'C_Head')
    h.save(out, 'Vael')


def sword(out):
    p = Prop()
    steel = p.swatch((0, '#ffffff'), (1, '#b9c8e4')); gold = p.swatch((0, '#fff0b0'), (.5, '#e9b84c'), (1, '#a87424'))
    grip = p.swatch((0, '#2a56a8'), (1, '#1a3260')); light = p.swatch((0, '#7fd8ff'), (1, '#7fd8ff'))
    p.tube([V(0, .14, 0), V(0, .4, 0), V(0, .85, 0), V(0, 1.02, 0), V(0, 1.16, 0)], [(.045, .012), (.04, .011), (.043, .01), (.036, .008), (.001, .001)], steel, 0, side=V(1, 0, 0), shape=[(1, 0), (.45, 1), (-.45, 1), (-1, 0), (-.45, -1), (.45, -1)], smooth=0)
    p.tube([V(0, .16, 0), V(0, .5, 0), V(0, .92, 0)], [(.011, .0145), (.009, .013), (.002, .009)], light, 0, side=V(1, 0, 0), seg=4, mat='GLOW', smooth=0)
    p.tube([V(-.17, .175, 0), V(-.09, .125, 0), V(0, .112, 0), V(.09, .125, 0), V(.17, .175, 0)], [(.01, .012), (.018, .016), (.026, .022), (.018, .016), (.01, .012)], gold, 0, side=UP, seg=8, smooth=16)
    p.ball((0, .118, 0), (.03, .03, .027), light, 0, mat='GLOW')
    p.tube([V(0, -.13, 0), V(0, .1, 0)], [(.015, .013), (.017, .015)], grip, 0, smooth=4)
    p.ball((0, -.15, 0), .026, gold, 0)
    p.save(out, 'VaelSword')


def shield(out):
    """Held on the left arm: the grip is at 0,0,0, the front looks along +Z, the top is +Y."""
    p = Prop()
    white = p.swatch((0, '#ffffff'), (.6, '#e6ecf8'), (1, '#aab8d6')); gold = p.swatch((0, '#fff0b0'), (.5, '#e9b84c'), (1, '#a87424'))
    blue = p.swatch((0, '#4a86d8'), (1, '#24488e')); light = p.swatch((0, '#7fd8ff'), (1, '#7fd8ff'))
    shape = [(0, .74), (.2, .62), (.33, .66), (.35, .2), (.29, -.3), (0, -.82), (-.29, -.3), (-.35, .2), (-.33, .66), (-.2, .62)]
    s = lambda k: [(x * k * .84, y * k * .84) for x, y in shape][::-1]
    p.plate(s(1.0), .03, gold, 0, at=(0, 0, .07), bevel=.06)
    p.plate(s(.93), .05, white, 0, at=(0, 0, .075), bevel=.3)
    p.plate(s(.62), .045, blue, 0, at=(0, .0, .1), bevel=.3)
    p.plate(s(.52), .05, white, 0, at=(0, .0, .105), bevel=.5)
    p.plate([(0, .3), (.035, .035), (.17, 0), (.035, -.035), (0, -.42), (-.035, -.035), (-.17, 0), (-.035, .035)][::-1], .03, light, 0, at=(0, .02, .145), bevel=.3, mat='GLOW')
    for x, y in ((.19, .42), (-.19, .42), (.17, -.23), (-.17, -.23)):
        p.ball((x, y, .1), .026, gold, 0)
    p.save(out, 'VaelShield')


if __name__ == '__main__':
    build(sys.argv[1], sys.argv[2] + '/vael.vrm')
    sword(sys.argv[2] + '/weapons/vael.glb')
    shield(sys.argv[2] + '/weapons/vael_shield.glb')
