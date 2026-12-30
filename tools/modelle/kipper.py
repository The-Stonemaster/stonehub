"""Die drei Kipper: D3 (Vorderkipper mit Knickgelenk), K25 (Knicklenker, drei Achsen), M60 (starrer Schwerlastkipper)."""
from teile import *

def form(bw, bl, bh, s):
    """Eingezogene Kanten der Mulde: Bauch (Breite, Hoehe), Stirnwand (Laenge, Hoehe), Heck (Laenge, Anstieg).
    GGVehicleArt rechnet dieselben Werte und laesst die Ladung dort weg, wo sie durchs Blech kaeme."""
    return min(.17 * bw, .55 * s), .36 * bh, .11 * bl, 1.12 * bh, .17 * bl, .10 * bh

def mulde(b, bw, bl, bh, s, HI, bc, tail, offen):
    """Mulde aus gekanteten Blechen: glatte Seiten mit einer Knicklinie, eingezogener Bauch, geneigte Stirnwand,
    ansteigendes Heck. tail: +1 kippt nach hinten, -1 nach vorn; offen: Heck fuer eine Klappe offen lassen.
    Gibt Kippende, Stirnwand und die Kante am Heck zurueck"""
    y = bc.y - HI.y; z = bc.z - HI.z; w = bw / 2; f = tail; ya, yb = y - f * bl / 2, y + f * bl / 2; cw, ch, fl, fh, tl, tr = form(bw, bl, bh, s); lean = .30 * s if offen else .16 * s
    P = lambda x, u, h: Vector((x, u, z + h)); fy = lambda h: yb - f * fl * (1 - min(1, h / fh)); ty = lambda h: ya - f * lean * max(0, h - tr) / bh
    ym = ya + f * bl * .30; hv, hm, hh = bh * 1.10, bh * .985, bh * 1.03 # Oberkante vorn, am Knick, hinten
    F = [[P(-(w - cw), fy(0), 0), P(w - cw, fy(0), 0), P(w - cw, ya + f * tl, 0), P(-(w - cw), ya + f * tl, 0)], [P(-(w - cw), ya + f * tl, 0), P(w - cw, ya + f * tl, 0), P(w - cw, ya, tr), P(-(w - cw), ya, tr)]]
    for q in (-1, 1):
        F += [[P(q * (w - cw), fy(0), 0), P(q * w, fy(ch), ch), P(q * w, ya + f * tl, ch), P(q * (w - cw), ya + f * tl, 0)], [P(q * (w - cw), ya + f * tl, 0), P(q * w, ya + f * tl, ch), P(q * w, ty(ch + tr * .6), ch + tr * .6), P(q * (w - cw), ya, tr)]]
        F += [[P(q * w, fy(ch), ch), P(q * w, fy(hv), hv), P(q * w, ym, hm), P(q * w, ya + f * tl, ch)], [P(q * w, ya + f * tl, ch), P(q * w, ym, hm), P(q * w, ty(hh), hh), P(q * w, ty(ch + tr * .6), ch + tr * .6)]]
    F += [[P(-(w - cw), fy(0), 0), P(-w, fy(ch), ch), P(w, fy(ch), ch), P(w - cw, fy(0), 0)], [P(-w, fy(ch), ch), P(-w, fy(hv), hv), P(-w * .86, fy(fh * 1.12), fh * 1.12), P(w * .86, fy(fh * 1.12), fh * 1.12), P(w, fy(hv), hv), P(w, fy(ch), ch)]]
    if not offen: F.append([P(-(w - cw), ya, tr), P(-w, ty(ch + tr * .6), ch + tr * .6), P(-w, ty(hh), hh), P(w, ty(hh), hh), P(w, ty(ch + tr * .6), ch + tr * .6), P(w - cw, ya, tr)])
    b.schale(F, P(0, y, bh * .6), .055 * s, 'Paint', 'Bucket')
    t = .055 * s
    for q in (-1, 1):
        X = q * (w + t * .6); kante = [Vector((X, fy(hv), z + hv)), Vector((X, ym, z + hm)), Vector((X, ty(hh), z + hh))]
        for p0, p1 in zip(kante, kante[1:]): b.beam(p0, p1, .125 * s, 'Paint', .115 * s, .022 * s)
        for p0, p1 in (((fy(ch) - f * .02, ch), (ya + f * tl, ch)), ((ya + f * tl, ch), (ty(ch + tr * .6), ch + tr * .6))): b.beam((X + q * .01 * s, p0[0], z + p0[1]), (X + q * .01 * s, p1[0], z + p1[1]), .055 * s, 'Paint', .055 * s, .014 * s)
        b.beam((X + q * .035 * s, fy(ch), z + ch), (X + q * .035 * s, fy(hv), z + hv), .09 * s, 'Paint', .16 * s, .02 * s); b.beam((X, ty(ch + tr * .6), z + ch + tr * .6), (X, ty(hh), z + hh), .09 * s, 'Paint', .13 * s, .018 * s)
        for yy, zz in ((ym, hm * .80), (ya + f * tl * .55, ch * 1.25)): b.cyl((X - q * .02, yy, z + zz), (X + q * .05 * s, yy, z + zz), .125 * s, 'Paint', 22, .010); b.cyl((X, yy, z + zz), (X + q * .085 * s, yy, z + zz), .05 * s, 'Steel', 14)
        b.cyl((q * .42 * s, 0, 0), (q * .60 * s, 0, 0), .11 * s, 'Dark', 20); b.prism([(-.14 * s, -.06 * s), (.14 * s, -.06 * s), (.30 * s, z - .02), (-.30 * s, z - .02)], q * .51 * s - .045 * s, q * .51 * s + .045 * s, 'Paint', .010)
        b.box((q * .51 * s, y + f * .02 * bl, z - .11 * s), (.12 * s, bl * .80, .17 * s), 'Paint2', .014)
        for i in range(3): b.box((X + q * (t * .55), yb - f * bl * (.16 + .20 * i), z + bh * .90), (.012, .14 * s, .045 * s), 'Beacon', .004, seg=1)
    n = max(3, round(bl / (.8 * s)))
    for i in range(n): b.box((0, y + f * bl * (-.30 + .66 * i / (n - 1)), z - .085 * s), ((w - cw) * 2 + .04, .09 * s, .10 * s), 'Paint', .010, seg=1)
    for h in (.42, .80): b.box((0, fy(h * fh) + f * .13 * s, z + h * fh), (bw * .97, .10 * s, .11 * s), 'Paint', .018 * s) # Quertraeger der Stirnwand
    for i in range(3): x = (i - 1) * bw * .27; b.beam((x, fy(.04 * fh) + f * .125 * s, z + .04 * fh), (x, fy(fh) + f * .125 * s, z + fh * 1.08), .09 * s, 'Paint', .10 * s)
    b.box((0, fy(fh) + f * .04 * s, z + fh * 1.12), (w * 1.74, .16 * s, .10 * s), 'Paint', .022 * s)
    if not offen: heckblech(b, bw, bh, s, lambda h: ty(h), z, f, w, cw, tr, hh)
    return ya, yb, fy, ty, hh, tr, ym, hm

def heckblech(k, bw, bh, s, ty, z, f, w, cw, tr, hh, voll=False):
    """Heck mit Laengssicken und Gummilippe; voll: mit eigenem Blech (Klappe)"""
    a = math.atan2(ty(tr) - ty(hh), hh - tr) # Neigung
    if voll:
        k.prism([(ty(tr) - f * .01, z + tr * .4), (ty(hh) - f * .01, z + hh), (ty(hh) - f * .05 * s, z + hh), (ty(tr) - f * .05 * s, z + tr * .4)], -w - .06 * s, w + .06 * s, 'Paint', .008, seg=1)
    for i, g in enumerate((.94, .72, .50)): h = tr + (hh - tr) * g; k.box((0, ty(h) - f * .075 * s, z + h), (bw + .10 * s, .07 * s, .10 * s), 'Paint', .024 * s, ('X', a), 2)
    h = tr + (hh - tr) * .08; k.box((0, ty(h) - f * .08 * s, z + h), (bw * .96, .05 * s, .16 * s), 'Rubber', .010, ('X', a))

def klappe(HI, bw, bh, s, bc, M):
    """Heckklappe an zwei Armen; Ursprung im Drehpunkt an der Seite der Mulde"""
    ya, yb, fy, ty, hh, tr, ym, hm = M; z = bc.z - HI.z; w = bw / 2; O = Vector((0, ym, z + hm * .80)); k = Part('Klappe', HI + O); g = lambda h: ty(h) - O.y; zz = z - O.z
    heckblech(k, bw + .06 * s, bh, s, g, zz, 1, w, 0, tr, hh, True)
    for q in (-1, 1):
        X = q * (w + .15 * s); k.prism([(.10 * s, -.07 * s), (.10 * s, .07 * s), (0, .11 * s), (g(hh * .8), zz + hh * .86), (g(hh * .5) - .03, zz + hh * .5), (g(hh * .62) + .22 * s, zz + hh * .60), (0, -.11 * s)], X - .022 * s, X + .022 * s, 'Paint', .008, seg=1)
        k.cyl((X - q * .05 * s, 0, 0), (X + q * .05 * s, 0, 0), .10 * s, 'Paint', 20, .008); k.cyl((X, 0, 0), (X + q * .07 * s, 0, 0), .045 * s, 'Steel', 14); k.box((q * (w + .10 * s), g(hh * .68), zz + hh * .68), (.14 * s, .06 * s, hh * .34), 'Paint', .010)
    return k.done()

def rahmen(p, x, y0, y1, z0, z1, s, m='Paint2'):
    for q in (-1, 1):
        p.box((q * x, (y0 + y1) / 2, (z0 + z1) / 2), (.10 * s, abs(y1 - y0), z1 - z0), m, .014)
        for z in (z0, z1): p.box((q * (x + .02 * s), (y0 + y1) / 2, z), (.17 * s, abs(y1 - y0), .028 * s), m, .005, seg=1)
        p.bolts([(q * (x + .05 * s), y0 + (y1 - y0) * (i + .5) / 9, (z0 + z1) / 2 + (.06 * s if i % 2 else -.06 * s)) for i in range(9)], (q, 0, 0), .018 * s, .012 * s)

def scheinwerfer(p, x, y, z, s):
    """Doppelscheinwerfer mit Blinker in einem Gehaeuse"""
    q = 1 if x > 0 else -1; p.box((x, y - .04 * s, z), (.50 * s, .12 * s, .20 * s), 'Dark', .025)
    for k in (-.10, .06): p.cyl((x + q * k * s, y, z), (x + q * k * s, y + .035 * s, z), .070 * s, 'Rail', 18, .004); p.cyl((x + q * k * s, y + .02 * s, z), (x + q * k * s, y + .042 * s, z), .058 * s, 'Lamp', 18, .008)
    p.box((x + q * .185 * s, y + .022 * s, z), (.07 * s, .03 * s, .13 * s), 'Beacon', .008)

def kipper(D, id):
    R, W, TX = D['wheel_r'], D['wheel_w'], D['track'] / 2; ax = [-a for a in D['axles']]; B = D['bed']; HI = Vector(B['hinge']); bc = Vector(B['pos']); bw, bl, bh = B['size'][0], abs(B['size'][1]), B['size'][2]; at = D['cab_at']; cw, cd, ch = D['cab'][0], abs(D['cab'][1]), D['cab'][2]; nose = -D['nose']; hz = -D['hinge_z']; s = R / .8; xi = TX - W / 2
    grp = kabine(at, D['cab'], 'kipper', 'l'); tail = 1 if B['tip'] == 'hinten' else -1; th = bh * (.55 if tail > 0 else 1.0)
    c0, c1 = [Vector(q) for q in B['cyl']]; r0 = c1 - HI
    def hub(i): a = -B['max_angle'] * i * tail; return math.hypot(HI.y + r0.y * cos(a) + r0.z * sin(a) - c0.y, HI.z - r0.y * sin(a) + r0.z * cos(a) - c0.z)
    h0, h1 = min(hub(i / 40) for i in range(41)), max(hub(i / 40) for i in range(41)); print('Hub', h0, h1, h1 / h0)
    grp += zylinder('Kipp', h0 * .94, .105 * s, 2, 'Paint2' if id == 'k25' else 'Paint')
    b = Part('Mulde', HI); M = mulde(b, bw, bl, bh, s, HI, bc, tail, tail > 0); ya, yb, fy, ty, hh, tr, ym, hm = M; z = bc.z - HI.z; w = bw / 2
    for q in ((-1, 1) if c1.x > 0 else (0,)): # Lager des Kippzylinders
        if id == 'k25': # aussen an der Seitenwand
            b.box((q * (w + .075), r0.y, r0.z), (.07, .50, .34), 'Paint', .025); b.cyl((q * (w + .04), r0.y, r0.z), (q * (c1.x - .12), r0.y, r0.z), .13, 'Paint', 24, .01); b.cyl((q * (w + .04), r0.y, r0.z), (q * (c1.x + .15), r0.y, r0.z), .055, 'Steel', 16); continue
        for o in (-.13, .13): x = q * c1.x + o * s; b.prism([(r0.y - .20 * s, z - .02), (r0.y + .20 * s, z - .02), (r0.y + .08 * s, r0.z - .09 * s), (r0.y - .08 * s, r0.z - .09 * s)], x - .02 * s, x + .02 * s, 'Paint2', .006)
        b.cyl((q * c1.x - .17 * s, r0.y, r0.z), (q * c1.x + .17 * s, r0.y, r0.z), .05 * s, 'Steel', 14)
    if id == 'm60':
        hs = 1.25 * bh; ye = at[1] + cd / 2 + .55; y0 = yb - .05; yv = ye - HI.y; zd = max(z + hs, at[2] + ch + .42 - HI.z)
        b.prism([(y0, z + hs - .22), (yv, zd + .10), (yv, zd + .20), (y0, zd + .06)], -w - .10, w + .10, 'Paint', .02) # Schutzdach
        for i in range(7): x = (i - 3) * bw * .165; b.prism([(y0, zd + .04), (yv - .03, zd + .19), (yv - .03, zd + .28), (y0 + .1, zd + .20)], x - .05, x + .05, 'Paint', .012)
        b.box((0, yv, zd + .17), (bw + .26, .12, .20), 'Paint', .03)
        for q in (-1, 1): b.prism([(y0, z + bh * .75), (y0 + .9, zd + .04), (y0, zd + .02)], q * (w + .04) - .03, q * (w + .04) + .03, 'Paint', .01)
    grp.append(b.done())
    if tail > 0: grp.append(klappe(HI, bw, bh, s, bc, M))
    if id == 'k25': grp += k25(D, locals())
    elif id == 'm60': grp += m60(D, locals())
    else: grp += d3(D, locals())
    lh = {'k25': .24, 'm60': .40, 'd3': .15}[id]; grp.append(leer('Logo', (w + .062 * s, bc.y + tail * bl * (.04 if id == 'k25' else .10), bc.z + bh * (.70 if id == 'k25' else .64)), lh))
    if tail > 0: h = tr + (hh - tr) * .29; grp.append(leer('TypHeck', (0, HI.y + ty(h) - .10 * s, HI.z + z + h), .12 * (hh - tr) * 1.15))
    return grp

def k25(D, L):
    R, W, TX, ax, HI, bc, bl, at, cw, cd, ch, nose, hz, s, xi, c0, bw = [L[k] for k in ('R', 'W', 'TX', 'ax', 'HI', 'bc', 'bl', 'at', 'cw', 'cd', 'ch', 'nose', 'hz', 's', 'xi', 'c0', 'bw')]
    f = Part('Vorn'); y1 = at[1] + cd / 2; y0 = at[1] - cd / 2; zb = at[2]
    rahmen(f, .40, hz + .30, nose - .35, -.12, .30, s); achse(f, xi + .02, ax[0], 0, .20)
    # Haube: lang und kantig, oben und seitlich dunkle Gitterfelder; darunter breiterer Vorbau mit Kuehler und Leuchten
    zt = zb + .56; hx = .80; HB = [(y1 + .01, .95), (y1 + .01, zt), (nose - .62, zt - .13), (nose - .20, zt - .30), (nose - .06, 1.02), (nose - .06, .95)]
    f.prism(HB, -hx, hx, 'Paint', .075, seg=3); a_ = math.atan2(-.13, nose - .62 - y1)
    f.prism([(y1 + .12, zt - .012 + .006), (y1 + .12, zt + .022), (nose - .66, zt - .10), (nose - .66, zt - .125)], -.50, .50, 'Dark', .010)
    for i in range(8): u_ = (i + .5) / 8; f.box((0, y1 + .16 + u_ * (nose - .86 - y1), zt + .018 - .125 * u_), (.90, .045, .018), 'Rail', .004, ('X', a_), 1)
    f.prism([(y1 - .30, .42), (y1 - .30, 1.10), (nose - .30, 1.10), (nose - .02, .92), (nose + .03, .60), (nose + .03, .30), (nose - .4, .30)], -1.04, 1.04, 'Paint', .07, seg=3)
    for q in (-1, 1):
        X = q * (hx + .004); T_ = [(X, y1 + .10, 1.17), (X, nose - .34, 1.17), (X, nose - .48, zt - .30), (X, y1 + .10, zt - .14)]; f.poly(T_ if q > 0 else T_[::-1], 'Dark'); lamellen(f, (X, (y1 + nose) / 2 - .16, 1.29), nose - y1 - .70, .20, 4, 'x', 'Rail', .016)
        X = q * 1.044; T_ = [(X, y1 + .55, .56), (X, nose - .16, .56), (X, nose - .16, .84), (X, nose - .34, .98), (X, y1 + .55, .98)]; f.poly(T_ if q > 0 else T_[::-1], 'Dark'); lamellen(f, (X, (y1 + .55 + nose - .2) / 2, .74), nose - y1 - .98, .32, 5, 'x', 'Rail', .016)
        griff(f, [(q * hx, nose - .72, 1.13), (q * (hx + .05), nose - .74, 1.14), (q * (hx + .05), nose - .98, 1.14), (q * hx, nose - 1.0, 1.13)], .011)
    f.box((0, nose + .02, .68), (1.22, .06, .50), 'Dark', .03)
    for i in range(6): f.box((0, nose + .056, .49 + i * .076), (1.14, .035, .030), 'Rail', .008, ('X', .35), 1)
    f.box((0, nose - .035, 1.00), (.70, .05, .11), 'Paint2', .015)
    for q in (-1, 1): scheinwerfer(f, q * .84, nose + .06, .60, .92); f.box((q * .84, nose + .02, .60), (.50, .06, .26), 'Dark', .03)
    # Stossfaenger in Wagenfarbe, zu den Seiten hochgezogen, darunter Schutzblech
    f.prism([(nose - .75, .02), (nose + .10, .02), (nose + .21, .14), (nose + .21, .32), (nose + .10, .40), (nose - .75, .40)], -1.12, 1.12, 'Paint', .055, seg=3); f.prism([(nose - .75, .04), (nose + .06, .04), (nose - .14, -.24), (nose - .75, -.28)], -.95, .95, 'Paint2', .03)
    for q in (-1, 1):
        f.prism([(nose + .12, .06), (nose + .19, .16), (nose + .19, .33), (nose + .06, .42), (nose - .62, .62), (nose - .90, .50), (nose - .55, .06)], min(q * 1.08, q * 1.30), max(q * 1.08, q * 1.30), 'Paint', .05, seg=3)
        f.tube([(q * .20, nose + .19, .10), (q * .20, nose + .30, .10), (q * .34, nose + .30, .10), (q * .34, nose + .19, .10)], .024, 'Beacon', 8); f.box((q * .72, nose + .214, .23), (.44, .012, .09), 'Rail', .006, seg=1)
        # Kotfluegel in Wagenfarbe: flache Oberseite, dahinter Saeule mit Trittstufen
        cy, cz_, Ri = ax[0], .10, R * 1.17; bog = [(cy + cos(math.radians(g)) * Ri, cz_ + sin(math.radians(g)) * Ri) for g in range(22, 166, 11)]; xa_, xb_ = q * .82, q * (TX + W / 2 + .06)
        f.prism([(cy + Ri + .13, cz_ + .30), (cy + Ri * .72, 1.115), (cy - Ri * .86, 1.115), (cy - Ri - .40, 1.115), (cy - Ri - .40, -.46), (cy - Ri - .02, -.46), (cy - Ri - .02, .20)] + bog[::-1], min(xa_, xb_), max(xa_, xb_), 'Paint', .03, seg=2)
        for i in range(4): zt_ = -.30 + i * .36; f.box((xb_ - q * .02, cy - Ri - .21, zt_ + .11), (.10, .27, .24), 'Dark', .02); f.box((xb_ - q * .01, cy - Ri - .21, zt_ + .01), (.12, .27, .03), 'Rail', .006, seg=1)
        f.box(((xa_ + xb_) / 2, cy - .30, 1.125), (abs(xb_ - xa_) * .82, Ri * 1.5, .018), 'Dark', .006, seg=1); f.box((q * (TX + .02), cy - Ri - .43, -.18), (W * .95, .02, .62), 'Rubber', .005, seg=1)
        gelaender(f, [(xb_ - q * .06, cy - Ri - .34, 1.12), (xb_ - q * .06, cy + .12, 1.12)], .56, .019, 'Paint'); griff(f, [(xb_ - q * .02, cy - Ri + .02, .62), (xb_ + q * .05, cy - Ri + .02, .72), (xb_ + q * .05, cy - Ri + .02, 1.05), (xb_ - q * .02, cy - Ri + .02, 1.10)], .014)
    # Hinter der Kabine: Luftfilter, Auspuff, Oeltank, Batteriekasten
    zk = zb; f.box((0, (y0 + hz + .42) / 2, zb - .16), (1.35, y0 - hz - .40, .10), 'Paint2', .02); f.box((.62, y0 - .22, .46), (.70, .38, .66), 'Paint2', .04); f.box((-.62, y0 - .22, .46), (.70, .38, .66), 'Dark', .04); f.cyl((-.62, y0 - .22, .78), (-.62, y0 - .22, .86), .07, 'Steel', 14); f.box((-.985, y0 - .22, .50), (.012, .04, .34), 'GlassDark', .003, seg=1)
    f.cyl((.18, y0 - .24, zb + .18), (.72, y0 - .24, zb + .18), .17, 'Dark', 24, .02); f.cyl((.24, y0 - .24, zb + .18), (.27, y0 - .24, zb + .18), .18, 'Steel', 24, .004); vorabscheider(f, .60, y0 - .24, zb + .30, zb + ch + .08, .12); auspuff(f, -.62, y0 - .24, zb - .12, zb + ch + .10, .075)
    # Knickgelenk vorn: Gabel mit Bolzen
    for z in (-.20, .26): f.prism([(-.42, hz + .62), (.42, hz + .62), (.17, hz - .10), (-.17, hz - .10)], z - .04, z + .04, 'Paint2', .015, axis='z'); f.cyl((0, hz, z - .07), (0, hz, z + .08), .10, 'Steel', 18)
    for i in range(4): x = (i - 1.5) * .09; f.tube(spline([(x, hz + .55, .36), (x * 1.3, hz + .25, .56), (x * 1.6, hz - .15, .55), (x * 1.3, hz - .42, .36)], 6), .020, 'Rubber')
    o = [f.done()]
    h = Part('Hinten'); ye = ax[2] - .62; h.cyl((0, hz - .14, .03), (0, hz - .52, .03), .27, 'Paint2', 28, .02); h.cyl((0, hz - .20, .03), (0, hz - .28, .03), .31, 'Steel', 28, .01); h.box((0, hz - .03, .03), (.26, .24, .34), 'Paint2', .03); h.box((0, hz - .62, .08), (1.0, .34, .50), 'Paint2', .05)
    for q in (-1, 1): h.tube([(q * .52, hz - .55, .20), (q * .70, hz - .55, .20), (q * .70, hz - .72, .20), (q * .52, hz - .72, .20)], .035, 'Beacon', 10) # Zurroesen am Gelenk
    rahmen(h, .40, hz - .70, HI.y - .06, .10, .50, s)
    for y in (hz - 1.3, ax[1] + .7, (ax[1] + ax[2]) / 2, ax[2] - .45): h.box((0, y, .30), (.76, .18, .30), 'Paint2', .02)
    for y in ax[1:]: achse(h, xi + .02, y, 0, .19); [h.beam((q * .30, y, .14), (q * .30, y + .75, .16), .08, 'Dark') for q in (-1, 1)]
    h.cyl((0, hz - .6, .0), (0, ax[1] + .4, .0), .075, 'Steel', 16); h.cyl((0, ax[1] - .4, .0), (0, ax[2] + .4, .0), .075, 'Steel', 16)
    ym = (ax[1] + ax[2]) / 2
    for q in (-1, 1): # Pendelbalken zwischen den Hinterachsen, Gummilager
        x = q * .74; h.prism([(ax[1] + .16, -.10), (ax[1] + .16, .10), (ym + .24, .28), (ym - .24, .28), (ax[2] - .16, .10), (ax[2] - .16, -.10), (ym, .04)], x - .07, x + .07, 'Paint', .02); h.cyl((q * .40, ym, .20), (x + q * .09, ym, .20), .085, 'Dark', 18)
        for y in ax[1:]: h.cyl((x, y, .08), (x, y, .20), .10, 'Rubber', 16)
        h.beam((q * .38, c0.y, c0.z), (q * (c0.x - .20), c0.y, c0.z), .24, 'Paint2', .30, .03); h.cyl((q * .60, c0.y, c0.z), (q * (c0.x + .14), c0.y, c0.z), .060, 'Steel', 16); h.cyl((q * (c0.x - .24), c0.y, c0.z), (q * (c0.x - .12), c0.y, c0.z), .15, 'Paint2', 22, .01)
        h.box((q * TX, ax[2] - R * 1.12, .16), (W * .95, .025, .74), 'Rubber', .005, seg=1); h.box((q * (TX - .2), ax[2] - R * 1.12, .55), (W * 1.5, .07, .08), 'Paint2', .015)
        rueckleuchte(h, (q * .62, HI.y - .28, .30), 1.0); lampe(h, (q * .26, HI.y - .28, .32), -1, .15, .10)
        h.cyl((q * .30, HI.y, HI.z), (q * .64, HI.y, HI.z), .06, 'Steel', 16); h.prism([(HI.y - .20, .46), (HI.y + .30, .46), (HI.y + .10, HI.z + .09), (HI.y - .10, HI.z + .09)], q * .38 - .035, q * .38 + .035, 'Paint2', .012)
    h.box((0, HI.y - .20, .28), (1.72, .10, .24), 'Paint2', .03); h.cyl((0, HI.y - .24, .10), (0, HI.y - .40, .10), .06, 'Steel', 14)
    for q in (-1, 1): h.beam((q * .40, HI.y - .05, .20), (q * .40, HI.y - .20, .20), .10, 'Paint2')
    for q in (-1, 1): h.box((q * .42, bc.y + bl * .36, bc.z - .245), (.13, .30, .09), 'Rubber', .012) # Auflage der Mulde
    o.append(h.done()); o += zylinder('Lenk', .42, .060); o.append(rad('Rad', R, W, 'Paint', 22)); o.append(leer('PAuspuff', (-.62, y0 - .34, zb + ch + .30))); return o

def m60(D, L):
    R, W, TX, ax, HI, bc, bl, at, cw, cd, ch, nose, s, c0 = [L[k] for k in ('R', 'W', 'TX', 'ax', 'HI', 'bc', 'bl', 'at', 'cw', 'cd', 'ch', 'nose', 's', 'c0')]; zb = at[2]; yf, yr = ax
    p = Part('Rahmen'); rahmen(p, .34, HI.y - .35, nose - .3, -.10, .55, 1.25); zd = zb - .06
    for y in (yf - 1.35, .3, -1.0, yr - .8): p.cyl((-.34, y, .22), (.34, y, .22), .16, 'Paint2', 18)
    p.lathe([(-.55, .30), (-.45, .42), (.45, .42), (.55, .30)], 'Dark', 26, (0, yr, 0)); p.cyl((-1.25, yr, 0), (1.25, yr, 0), .30, 'Dark', 24, .02); p.cyl((0, yr + .4, .05), (0, yf - 1.2, .15), .085, 'Steel', 16)
    # Motor und Getriebe zwischen den Rahmentraegern, Haube, Kuehler mit Gitter
    p.box((0, yf - 1.0, .32), (.60, 1.3, .62), 'Dark', .06); p.box((0, yf + .1, .55), (.62, 2.1, .9), 'Dark', .06)
    haube(p, [(yf - .75, .85), (yf - .75, zd - .02), (nose - .30, zd - .02), (nose - .30, .60), (yf + .2, .60)], .68, 'Paint', .05)
    p.prism([(nose - .80, .25), (nose - .80, zd + .02), (nose - .10, zd + .02), (nose - .02, zd - .12), (nose - .02, .25)], -1.12, 1.12, 'Paint', .06, seg=3); p.box((0, nose - .005, 1.10), (1.62, .07, 1.22), 'Dark', .03)
    for i in range(11): p.box((0, nose + .035, .60 + i * .102), (1.52, .035, .034), 'Rail', .008, ('X', .35), 1)
    for q in (-1, 1): p.box((q * .38, nose + .05, 1.10), (.035, .03, 1.20), 'Rail', .006, seg=1)
    p.prism([(nose - .75, -.42), (nose + .22, -.36), (nose + .32, -.16), (nose + .32, .24), (nose + .18, .36), (nose - .75, .36)], -1.62, 1.62, 'Paint', .06, seg=3)
    for q in (-1, 1):
        scheinwerfer(p, q * 1.30, nose + .30, .06, 1.25); p.box((q * .55, nose + .325, .04), (.60, .02, .16), 'Dark', .01); p.tube([(q * .20, nose + .28, -.22), (q * .20, nose + .42, -.22), (q * .36, nose + .42, -.22), (q * .36, nose + .28, -.22)], .032, 'Beacon', 8)
        for i in range(7): xx = q * (.30 + i * .11); p.poly([(xx, nose + .323, .15), (xx + .09, nose + .323, .15), (xx + .14, nose + .323, .235), (xx + .05, nose + .323, .235)], 'ReflRed' if i % 2 else 'ReflWhite')
        # Kotfluegel vorn mit Deck darueber, Federbein, Achsschenkel
        kotfluegel(p, q * (TX - W / 2 - .15), q * (TX + W / 2 + .10), yf, .20, R * 1.24, 38, 158, .045, 'Paint', .12, 14); p.cyl((q * .92, yf + .02, .25), (q * .84, yf - .02, 1.30), .13, 'Paint', 22); p.cyl((q * .98, yf + .04, -.25), (q * .92, yf + .02, .30), .10, 'Chrome', 18); p.cyl((q * .85, yf, 0), (q * (TX - W * .3), yf, 0), .20, 'Dark', 20); p.beam((q * .36, yf - .75, .10), (q * .96, yf - .05, -.18), .16, 'Paint2')
        # Hinterachse: Laengslenker, Federbein
        p.beam((q * .34, yr + 1.35, .12), (q * .40, yr + .15, .05), .20, 'Paint2'); p.cyl((q * .40, yr - .55, .05), (q * .42, yr - .75, .82), .12, 'Paint', 20)
        p.cyl((q * .30, c0.y, c0.z), (q * .72, c0.y, c0.z), .08, 'Steel', 16); p.cyl((q * .26, HI.y, HI.z), (q * .82, HI.y, HI.z), .09, 'Steel', 18); p.prism([(HI.y - .28, .40), (HI.y + .55, .40), (HI.y + .16, HI.z + .13), (HI.y - .14, HI.z + .13)], q * .34 - .055, q * .34 + .055, 'Paint2', .016)
        rueckleuchte(p, (q * .72, HI.y - .42, .34), 1.3); lampe(p, (q * .26, HI.y - .42, .36), -1, .17, .12); p.box((q * .34, bc.y + bl * .30, bc.z - .29), (.16, .5, .10), 'Rubber', .015)
        # Seitentank links, Oeltank rechts
        X = q * 1.22; yt = (yf + yr) / 2 + .02; p.box((X, yt, .30), (1.0, 1.15, .86), 'Paint', .10, seg=3); p.box((X, yt, .745), (.80, .9, .03), 'Dark', .01); p.cyl((X + q * .22, yt + .30, .72), (X + q * .22, yt + .30, .82), .09, 'Steel', 16); p.beam((q * .36, yt - .35, .3), (X - q * .3, yt - .35, .3), .16, 'Paint2'); p.beam((q * .36, yt + .35, .3), (X - q * .3, yt + .35, .3), .16, 'Paint2')
        for y in (-.36, .36): p.box((X + q * .003, yt + y, .30), (1.03, .06, .90), 'Dark', .02, seg=1)
        p.box((q * (TX - .35), yr - R * 1.14, .1), (1.45, .03, .85), 'Rubber', .006, seg=1); p.beam((q * .30, yr - R * 1.12, .52), (q * (TX + .3), yr - R * 1.12, .52), .09, 'Paint2')
    p.box((0, HI.y - .33, .34), (1.95, .12, .26), 'Paint2', .03)
    # Deck, Gelaender, Treppen zu beiden Seiten des Kuehlers
    y1, y0 = nose + .02, at[1] - cd / 2 - .02; DX = TX + W / 2 + .08; p.box((0, (y0 + y1) / 2, zd), (2 * DX, y1 - y0, .09), 'Paint2', .02); lamellen(p, (.75, (y0 + y1) / 2, zd + .05), 2.4, (y1 - y0) * .9, 16, 'z', 'Rail', .014); lamellen(p, (-1.2, y1 - .10, zd + .05), 1.4, .14, 2, 'z', 'Rail', .014)
    for q in (-1, 1): p.beam((q * .7, yf + .35, 1.2), (q * (TX + .1), yf + .35, zd - .06), .12, 'Paint2')
    gelaender(p, [(DX - .05, y0 + .05, zd), (DX - .05, (y0 + y1) / 2, zd), (DX - .05, y1 - .05, zd), (1.35, y1 - .05, zd)], 1.0, .024); gelaender(p, [(.62, y1 - .05, zd), (0, y1 - .05, zd), (-.55, y1 - .05, zd)], 1.0, .024); gelaender(p, [(-DX + .04, y1 - .05, zd), (-1.55, y1 - .05, zd)], 1.0, .024)
    for q, x in ((1, .98), (-1, -1.05)): # Treppe
        n = 6
        for i in range(n): k = (i + .5) / n; p.box((x, nose + .40 - k * .30, .38 + k * (zd - .40)), (.60, .16, .025), 'Rail', .006, seg=1)
        for o in (-.31, .31): p.beam((x + o, nose + .43, .30), (x + o, nose + .08, zd), .03, 'Paint2', .11, .005); p.tube([(x + o, nose + .46, .45), (x + o, nose + .48, 1.1), (x + o, nose + .12, zd + .98), (x + o, nose - .03, zd + .98)], .022, 'Yellow')
    # Aufbauten rechts: Luftfilter, Schaltschrank, Auspuff
    for x in (.62, 1.16): p.cyl((x, y0 + .42, zd + .42), (x, y0 + 1.02, zd + .42), .24, 'Dark', 26, .03); p.cyl((x, y0 + 1.0, zd + .42), (x, y0 + 1.06, zd + .42), .20, 'Steel', 24, .02); vorabscheider(p, x, y0 + .55, zd + .60, zd + 1.05, .15); p.box((x, y0 + .72, zd + .12), (.30, .40, .18), 'Paint2', .02)
    p.box((1.76, y0 + .55, zd + .52), (.42, .85, .95), 'Paint', .05, seg=3); fuge(p, 1.972, [(y0 + .20, zd + .12), (y0 + .20, zd + .92), (y0 + .90, zd + .92), (y0 + .90, zd + .12)]); p.box((1.98, y0 + .82, zd + .52), (.02, .04, .12), 'Dark', .006, seg=1)
    auspuff(p, .20, y0 + .18, zd - .1, zd + 1.05, .095)
    p.box((at[0], y0 + .02, zb + .02), (cw + .1, .10, .12), 'Paint2', .02)
    # Zwillingsreifen hinten: schmaler als das Rad der Physik, zusammen gleich breit
    return [p.done(), rad('Rad', R, W, 'Paint', 24), rad('RadHinten', R, W * .86, 'Paint', 24, twin=W * .93), leer('PAuspuff', (.20, y0 + .05, zd + 1.35))]

def d3(D, L):
    R, W, TX, ax, HI, bc, bl, at, cw, cd, ch, nose, hz, xi, c0, bw = [L[k] for k in ('R', 'W', 'TX', 'ax', 'HI', 'bc', 'bl', 'at', 'cw', 'cd', 'ch', 'nose', 'hz', 'xi', 'c0', 'bw')]; s = .7; zb = at[2]; yf, yr = ax
    f = Part('Vorn'); achse(f, xi + .02, yf, 0, .14); rahmen(f, .27, hz + .20, HI.y + .10, -.02, .24, s); f.box((0, HI.y - .06, .14), (.62, .14, .26), 'Paint2', .02); f.box((0, yf - .45, .10), (.50, .20, .24), 'Paint2', .02)
    for q in (-1, 1):
        f.prism([(HI.y - .30, .16), (HI.y + .10, .16), (HI.y + .07, HI.z + .07), (HI.y - .07, HI.z + .07)], q * .27 - .03, q * .27 + .03, 'Paint2', .010); f.cyl((q * .20, HI.y, HI.z), (q * .46, HI.y, HI.z), .045, 'Steel', 14)
        f.box((q * .27, bc.y - bl * .40, .34), (.12, .20, .22), 'Paint2', .02); f.box((q * .27, bc.y - bl * .40, .47), (.12, .20, .06), 'Rubber', .01)
        f.beam((q * .27, yf + .60, .12), (q * (TX - .10), yf + .72, .22), .05, 'Paint2'); lampe(f, (q * (TX - .06), yf + .76, .30), 1, .17, .12); f.box((q * (TX + .07), yf + .77, .30), (.05, .06, .11), 'Beacon', .008)
        kotfluegel(f, q * (xi - .02), q * (TX + W / 2 + .03), yf, .04, R * 1.12, 100, 165, .022, 'Dark', .05, 7)
    for z in (-.10, .18): f.box((0, hz + .12, z), (.30, .42, .045), 'Paint2', .010); f.cyl((0, hz, z - .05), (0, hz, z + .06), .06, 'Steel', 16)
    f.cyl((-.10, c0.y, c0.z), (.10, c0.y, c0.z), .04, 'Steel', 12)
    for q in (-1, 1): f.box((q * .10, c0.y, c0.z), (.03, .22, .18), 'Paint2', .008)
    for i in range(3): x = (i - 1) * .06; f.tube(spline([(x, hz + .30, .24), (x * 1.3, hz + .10, .36), (x * 1.4, hz - .12, .34), (x, hz - .26, .22)], 5), .013, 'Rubber')
    o = [f.done()]
    h = Part('Hinten'); y0, y1 = at[1] - cd / 2, at[1] + cd / 2; ye = yr - R * 1.18; achse(h, xi + .02, yr, 0, .14); rahmen(h, .24, hz - .16, ye + .1, -.02, .24, s)
    h.box((0, hz - .10, .04), (.24, .30, .20), 'Paint2', .02)
    for z in (-.05, .125): h.cyl((0, hz, z - .03), (0, hz, z + .03), .10, 'Paint2', 18)
    # Wanne unter der Kabine mit Trittkaesten zwischen den Raedern
    h.prism([(y1 + .02, .02), (y1 + .02, zb - .01), (y0 - .02, zb - .01), (y0 - .02, .02)], -cw / 2 + .06, cw / 2 - .06, 'Paint2', .03); yk = (y1 + yr + R * 1.12) / 2
    for q in (-1, 1): h.box((q * (cw / 2 + .10), yk, .10), (.24, .34, .36), 'Paint' if q > 0 else 'Paint2', .025); leiter(h, q * (cw / 2 + .24), yk, -.30, .24, .28, 2); h.box((q * (cw / 2 + .12), yk, .295), (.30, .38, .03), 'Dark', .008)
    # Haube ueber dem Heckmotor: rund abfallend
    zh = zb + .62; hx = .56
    haube(h, [(y0 - .01, .28), (y0 - .01, zh), (yr - .18, zh - .04), (ye + .10, zh - .20), (ye, zh - .42), (ye, .24)], hx, 'Paint', .06); lamellen(h, (0, y0 - .30, zh + .004), .70, .30, 6, 'z', 'Dark', .025)
    for q in (-1, 1):
        X = q * (hx + .002); fuge(h, X, [(y0 - .08, .36), (y0 - .08, zh - .10), (yr - .20, zh - .13), (ye + .12, zh - .30), (ye + .12, .36)], .010); lamellen(h, (X, y0 - .34, .56), .34, .26, 6); h.box((X + q * .008, ye + .24, .46), (.018, .07, .03), 'Dark', .005, seg=1)
        kotfluegel(h, q * (xi - .06), q * (TX + W / 2 + .03), yr, .03, R * 1.15, 25, 150, .025, 'Dark', .06, 10); rueckleuchte(h, (q * .60, ye - .055, .16), .62)
    h.box((0, ye - .005, .50), (.80, .04, .26), 'Dark', .015); lamellen(h, (0, ye - .028, .50), .74, .23, 5, 'y', 'Rail')
    h.prism([(ye + .16, -.10), (ye + .16, .30), (ye - .03, .30), (ye - .06, .24), (ye - .06, .0), (ye, -.10)], -.86, .86, 'Paint', .035, seg=3); h.box((0, ye - .068, .16), (.34, .016, .10), 'White', .004, seg=1); h.cyl((0, ye - .05, .02), (0, ye - .13, .02), .04, 'Steel', 14)
    for q in (-1, 1):
        for i in range(3): xx = q * (.24 + i * .075); h.poly([(xx, ye - .063, .20), (xx + .06, ye - .063, .20), (xx + .09, ye - .063, .27), (xx + .03, ye - .063, .27)], 'ReflRed' if i % 2 else 'ReflWhite')
    auspuff(h, .36, y0 - .16, zh - .06, zh + .62, .040); vorabscheider(h, -.34, y0 - .18, zh - .05, zh + .16, .075)
    o.append(h.done()); o += [rad('Rad', R, W, 'Paint', 18), leer('PAuspuff', (.36, y0 - .24, zh + .74)), leer('TypHeck', (0, ye - .078, .16), .055)]; return o
