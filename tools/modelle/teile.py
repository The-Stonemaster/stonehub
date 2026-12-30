"""Gemeinsame Baugruppen der Fahrzeuge: Raeder, Kotfluegel, Leuchten, Leitern, Zylinder, Fuehrerhaus.
Achsen: x rechts, y vorn, z oben. s ist der Massstab der Kleinteile (1 = mittlere Maschine)."""
from kit import *
sin, cos, pi, tau = math.sin, math.cos, math.pi, math.tau

def rad(name, R, W, col='Paint', blocks=20, twin=0.0):
    """Reifen mit Stollenprofil auf Felge mit Radnabe; aussen = +x. twin: Abstand des inneren Zwillingsreifens"""
    p = Part(name); h = .055 * R; B = R - h
    for off in ((0, -twin) if twin else (0,)):
        pr = [(-.36, .60), (-.44, .635), (-.485, .72), (-.50, .80), (-.485, .89), (-.445, .955), (-.36, .985), (-.18, 1), (.18, 1), (.36, .985), (.445, .955), (.485, .89), (.50, .80), (.485, .72), (.44, .635), (.36, .60)]
        p.lathe([(off + a * W, b * B) for a, b in pr], 'Rubber', 40, smooth=50)
        for q in (-1, 1): # Wulst auf der Flanke
            p.lathe([(off + q * W * .478, .715 * B), (off + q * W * .497, .735 * B), (off + q * W * .497, .755 * B), (off + q * W * .487, .775 * B)], 'Rubber', 40)
        secs = []; dt = tau / blocks
        for i in range(blocks):
            for q in (-1, 1):
                a0 = i * dt + (dt / 2 if q > 0 else 0); w = dt * .27; row = []
                for x, sk, lo, hi, ww in ((.015, 0, .97, 1.0, .9), (.20, .20, .97, 1.0, 1), (.40, .42, .95, .992, 1.1), (.495, .52, .86, .962, 1.1), (.507, .55, .80, .87, .7)):
                    a = a0 + sk * dt; lo_, hi_ = lo * B, hi * R; x = off + q * x * W
                    row.append([(x, sin(a + k * w * ww) * rr, cos(a + k * w * ww) * rr) for k, rr in ((-1, lo_), (1, lo_), (.86, hi_), (-.86, hi_))])
                secs.append(row)
        p.hexas(secs, 'Rubber')
        # Felge
        p.lathe([(off - .36 * W, .60 * B), (off - .43 * W, .625 * B), (off - .43 * W, .655 * B), (off - .40 * W, .655 * B), (off - .34 * W, .57 * B), (off - .10 * W, .54 * B), (off - .10 * W, 0)], col, 32, smooth=40)
        o = off + .06 * W
        p.lathe([(off + .36 * W, .60 * B), (off + .43 * W, .625 * B), (off + .43 * W, .655 * B), (off + .45 * W, .650 * B), (off + .45 * W, .600 * B), (off + .38 * W, .575 * B), (off + .16 * W, .555 * B), (o, .50 * B), (o, 0)], col, 40, smooth=40)
        if not (twin and off):
            for i in range(10): # Fluegel zwischen Felgenring und Nabe
                a = i * tau / 10; d = Vector((0, sin(a), cos(a))); t = Vector((0, cos(a), -sin(a)))
                p.hexas([[[tuple(d * r + t * k * ww * B + Vector((x, 0, 0))) for k, x in ((-1, o), (1, o), (1, top), (-1, top))] for r, ww, top in ((.27 * B, .035, o + .15 * W), (.53 * B, .028, o + .04 * W))]], col)
            p.lathe([(o, .335 * B), (o + .035 * W, .33 * B), (o + .035 * W, .285 * B), (o + .16 * W, .265 * B), (o + .27 * W, .225 * B), (o + .29 * W, .20 * B), (o + .29 * W, .11 * B), (o + .33 * W, .10 * B), (o + .33 * W, 0)], 'Dark', 28, smooth=30)
            n = 12; p.bolts([(o + .035 * W, sin(k * tau / n) * .308 * B, cos(k * tau / n) * .308 * B) for k in range(n)], (1, 0, 0), .024 * B, .022 * B, 'Steel')
            p.bolts([(o + .29 * W, sin(k * tau / 6) * .155 * B, cos(k * tau / 6) * .155 * B) for k in range(6)], (1, 0, 0), .016 * B, .014 * B, 'Steel')
            p.cyl((off + .40 * W, .50 * B, .28 * B), (off + .50 * W, .49 * B, .27 * B), .010, 'Steel', 6, 0)
    p.cyl((-.42 * W - twin, 0, 0), (0, 0, 0), .20 * B, 'Dark', 16, .01)
    return p.done()

def kotfluegel(p, x0, x1, y, z, R, a0, a1, th=.03, m='Dark', lip=.07, n=12, dr=None):
    """Blechbogen ueber einem Rad; Winkel in Grad, 0 = vorn, 90 = oben"""
    pts = [(math.radians(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    o = [(y + cos(a) * R, z + sin(a) * R) for a in pts]; i_ = [(y + cos(a) * (R - th), z + sin(a) * (R - th)) for a in pts]
    p.prism(o + i_[::-1], x0, x1, m, .006, seg=1)
    if lip:
        i2 = [(y + cos(a) * (R - lip), z + sin(a) * (R - lip)) for a in pts]; xe = x1 if abs(x1) > abs(x0) else x0; s = 1 if xe > 0 else -1
        p.prism([(y + cos(a) * (R + .006), z + sin(a) * (R + .006)) for a in pts] + i2[::-1], min(xe, xe - s * .025), max(xe, xe - s * .025), m, .006, seg=1)

def lampe(p, c, d=1, w=.15, h=.10, m='Lamp', t=.07, x=False):
    """Kastenleuchte; d = Blickrichtung +1 vorn, -1 hinten (x: seitlich)"""
    c = Vector(c)
    p.box(c, (w, t, h), 'Dark', .012); p.box(c + Vector((0, d * t * .52, 0)), (w * .82, .014, h * .76), m, .004, seg=1)
    if m == 'Lamp': p.box(c + Vector((0, d * t * .3, h * .5)), (w * 1.02, t * .9, .010), 'Rail', 0, seg=1)

def rueckleuchte(p, c, s=1, d=-1):
    c = Vector(c); p.box(c, (.38 * s, .05, .13 * s), 'Dark', .010)
    for k, m, w in ((-.115, 'TailLamp', .11), (.01, 'Beacon', .08), (.12, 'White', .07)): p.box(c + Vector((k * s, d * .03, 0)), (w * s, .018, .09 * s), m, .005, seg=1)

def leiter(p, x, y, z0, z1, w=.40, n=4, dx=0, axis='y', m='Dark'):
    """Trittstufen zwischen zwei Wangen. axis: Richtung der Breite; dx: Versatz nach aussen am unteren Ende"""
    L = Vector((0, 1, 0)) if axis == 'y' else Vector((1, 0, 0)); O = Vector((1, 0, 0)) if axis == 'y' else Vector((0, 1, 0))
    a = Vector((x, y, z1)); b = Vector((x, y, z0)) + O * dx
    for q in (-1, 1): p.beam(a + L * q * w / 2, b + L * q * w / 2, .022, m, .055, .004)
    for i in range(n):
        c = a.lerp(b, (i + .5) / n) if n > 1 else b; sz = (.11, w, .022) if axis == 'y' else (w, .11, .022); p.box(c, sz, 'Rail', .005, seg=1)
        for k in range(3):
            o = L * (k - 1) * w * .28; p.box(c + o + Vector((0, 0, .014)), (.08, w * .14, .010) if axis == 'y' else (w * .14, .08, .010), 'Steel', 0, seg=1)

def griff(p, pts, r=.016, m='Rail', n=5): p.tube(spline(pts, n), r, m)
def gelaender(p, pts, h=.95, r=.019, m='Yellow'):
    pts = [Vector(q) for q in pts]
    for a in pts: p.cyl(a, a + Vector((0, 0, h)), r, m, 10, 0)
    for k in (h, h * .55): p.tube([q + Vector((0, 0, k)) for q in pts], r, m)

def lamellen(p, c, w, h, n, axis='x', m='Dark', t=.02, tilt=.5):
    """Lueftungsschlitze auf einer Flaeche: axis x = Seitenflaeche, y = Stirnflaeche, z = Deckflaeche"""
    c = Vector(c)
    for i in range(n):
        k = (i - (n - 1) / 2) * h / n
        if axis == 'x': p.box(c + Vector((0, 0, k)), (t, w, h / n * .5), m, .004, ('Y', tilt if c.x > 0 else -tilt), 1)
        elif axis == 'y': p.box(c + Vector((0, 0, k)), (w, t, h / n * .5), m, .004, ('X', tilt), 1)
        else: p.box(c + Vector((0, k, 0)), (w, h / n * .5, t), m, .004, ('X', tilt), 1)

def haube(p, pts, x, m='Paint', bevel=.05, x2=None): return p.prism(pts, -x, x if x2 is None else x2, m, bevel, seg=3)

def fuge(p, x, pts, w=.010, m='Dark'):
    """Dunkle Spaltlinie auf einer Seitenflaeche: geschlossener Linienzug (y, z)"""
    for a, b in zip(pts, pts[1:] + pts[:1]):
        L = math.hypot(b[0] - a[0], b[1] - a[1]); p.box((x, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2), (.008, L, w), m, 0, ('X', math.atan2(b[1] - a[1], b[0] - a[0])), 1)

def auspuff(p, x, y, z0, z1, r=.06):
    p.cyl((x, y, z0), (x, y, z0 + (z1 - z0) * .22), r * 1.5, 'Dark', 18); p.cyl((x, y, z0), (x, y, z1), r, 'Dark', 18); n = 5
    for i in range(n): z = z0 + (z1 - z0) * (.34 + .085 * i); p.cyl((x, y, z), (x, y, z + (z1 - z0) * .035), r * 1.22, 'Steel', 18, .003)
    p.cyl((x, y, z1 - .02), (x, y - r * 1.4, z1 + r * 2.6), r * .95, 'Steel', 18)

def vorabscheider(p, x, y, z0, z1, r=.10):
    p.cyl((x, y, z0), (x, y, z1), r * .55, 'Dark', 16); p.cyl((x, y, z1 - r * .2), (x, y, z1 + r * 1.2), r, 'Dark', 20, .015); p.cyl((x, y, z1 + r * 1.2), (x, y, z1 + r * 1.5), r * 1.12, 'Dark', 20, .012); p.lathe([(z1 + r * 1.5, r * .5), (z1 + r * 1.8, r * .35), (z1 + r * 1.85, 0)], 'GlassDark', 14, (x, y, 0), axis='z')

def zylinder(n, L, r, stufen=1, m='Paint'):
    """Hydraulikzylinder entlang +y: Rohr der Laenge L, Stangen (Teile n+'Rohr', n+'Stange1' ..). Der Ursprung liegt am Auge"""
    o = []; a = Part(n + 'Rohr'); a.cyl((0, r * .8, 0), (0, L, 0), r, m, 22, .006); a.cyl((0, L - r * 1.1, 0), (0, L + r * .2, 0), r * 1.14, 'Dark', 22, .006); a.cyl((-r * 1.05, 0, 0), (r * 1.05, 0, 0), r * .92, m, 18, .006); a.cyl((-r * 1.25, 0, 0), (r * 1.25, 0, 0), r * .5, 'Steel', 14, .004)
    a.tube([(0, r * 1.8, r * .9), (0, r * 2.3, r * 1.3), (0, L - r * 2.6, r * 1.3), (0, L - r * 1.6, r * .9)], r * .16, 'Steel', 6); o.append(a.done())
    for i in range(stufen):
        rr = r * (.58 if stufen == 1 else (.80, .60)[i]); b = Part('%sStange%d' % (n, i + 1)); last = i == stufen - 1
        b.cyl((0, -L * .97, 0), (0, -r * .5 if last else 0, 0), rr, 'Chrome', 20, .003)
        if last: b.cyl((-r, 0, 0), (r, 0, 0), r * .85, 'Dark', 18, .005); b.cyl((-r * 1.2, 0, 0), (r * 1.2, 0, 0), r * .5, 'Steel', 14, .004)
        else: b.cyl((0, -r * .3, 0), (0, 0, 0), rr * 1.08, 'Steel', 20, .004)
        o.append(b.done())
    return o

def achse(p, x, y, z, r):
    """Achsbruecke mit Ausgleichsgetriebe zwischen zwei Raedern"""
    p.cyl((-x, y, z), (x, y, z), r * .62, 'Dark', 16, .01)
    for s in (-1, 1): p.cyl((s * x * .45, y, z), (s * x * .9, y, z), r * .62, 'Dark', 16, .01, r * .9 ) if s > 0 else p.cyl((s * x * .9, y, z), (s * x * .45, y, z), r * .9, 'Dark', 16, .01, r * .62)
    p.lathe([(-r * 1.5, 0), (-r * 1.4, r * .8), (-r * .5, r * 1.45), (r * .5, r * 1.45), (r * 1.4, r * .8), (r * 1.5, 0)], 'Dark', 20, (0, y, z)); p.cyl((0, y, z), (0, y + r * 2.2, z), r * .75, 'Dark', 14, .01)

# ------------------------------------------------------------------------------------------------ Fuehrerhaus
def kabine(at, size, art, tuer='l'):
    """Fuehrerhaus: Teile Kabine (aussen), Innen, Glas, dazu Lenkrad oder Hebel und zwei Anzeigen (TafelA, TafelB).
    Ursprung Mitte Boden. art: kipper (hohes Armaturenbrett), lader (tiefe Frontscheibe), raupe (Hebel, schmale Front)"""
    w, d, h = size[0], abs(size[1]), size[2]; X, y0, y1 = w / 2, -d / 2, d / 2; k = max(.86, min(1.03, h / 1.75)); T = h - .06
    lean = {'kipper': .10, 'lader': .13, 'raupe': .02}[art]; yt = y1 - lean * h / 1.75
    sf = {'kipper': .60, 'lader': .26, 'raupe': .34}[art] * k; ss = {'kipper': .60, 'lader': .52, 'raupe': .56}[art] * k; sb = .68 * k; ym = y0 + d * (.40 if art != 'raupe' else .34)
    c = Part('Kabine', at); fr = 'Paint2'; b = .07; e = b / 2; seiten = [-1] if tuer == 'l' else [-1, 1]
    c.box((0, 0, .03), (w + .02, d + .02, .07), 'Dark', .012)
    for s in (-1, 1):
        x = s * (X - e)
        c.beam((x, y1 - e, .05), (x, y1 - e, sf), b, fr); c.beam((x, y1 - e, sf), (x, yt - e, T - .02), b, fr); c.beam((x, y0 + e, .05), (x, y0 + e, T - .02), b * 1.15, fr); c.beam((x, y0, T - .02), (x, yt - e, T - .02), b, fr)
        c.beam((x, ym, .05), (x, ym, T - .02), b * .8, fr)
        c.box((s * (X - .015), (y0 + ym) / 2, ss / 2 + .02), (.03, ym - y0, ss - .02), 'Paint', .008); c.box((s * (X - .013), (ym + y1) / 2 - .02, ss / 2 + .02), (.034, y1 - ym - .03, ss - .02), 'Paint', .010)
        c.box((s * (X - .005), (y0 + y1) / 2, ss + .012), (.03, d - .04, .024), 'Rubber', .005, seg=1)
        # Tuerspalt, Scharniere, Griff
        yv = lambda z: y1 - .045 - max(0, z - sf) / (T - sf) * (y1 - yt)
        for (a0, a1), (b0, b1) in (((ym + .03, .10), (yv(.1), .10)), ((ym + .03, .10), (ym + .03, T - .07)), ((ym + .03, T - .07), (yv(T - .07), T - .07)), ((yv(.1), .10), (yv(sf), sf)), ((yv(sf), sf), (yv(T - .07), T - .07))):
            c.beam((s * (X + .001), a0, a1), (s * (X + .001), b0, b1), .010, 'Rubber', bevel=0)
        for z in (.26 * h, .80 * h): c.cyl((s * (X + .012), ym + .005, z - .05), (s * (X + .012), ym + .005, z + .05), .018, 'Dark', 10, .004); c.box((s * (X + .008), ym + .05, z), (.018, .09, .06), 'Dark', .005, seg=1)
        c.box((s * (X + .008), y1 - .20, ss - .10), (.026, .15, .06), 'Dark', .010); c.box((s * (X + .022), y1 - .18, ss - .10), (.012, .09, .026), 'Steel', .004, seg=1)
        griff(c, [(s * (X - .01), ym - .07, ss * .55), (s * (X + .055), ym - .07, ss * .62), (s * (X + .055), ym - .07, h * .78), (s * (X - .01), ym - .07, h * .84)], .015)
        # Spiegel mit Buegel
        mx, my = X + .27 * k, y1 + .10
        c.tube([(s * (X - .01), y1 - .06, h * .80), (s * mx, my, h * .84), (s * mx, my, h * .46), (s * (X - .01), y1 - .03, h * .44)], .011, 'Rail'); c.box((s * mx, my, h * .67), (.20 * k, .045, .36 * k), 'Dark', .022); c.box((s * mx, my - .024, h * .69), (.165 * k, .006, .28 * k), 'Mirror', .002, seg=1)
        c.box((s * mx, my, h * .43), (.16 * k, .045, .13 * k), 'Dark', .018); c.box((s * mx, my - .024, h * .43), (.13 * k, .006, .10 * k), 'Mirror', .002, seg=1)
        for y, dr in ((yt + .10, 1), (y0 - .03, -1)):
            for q in ((.72,) if w < 1.3 else (.76, .42)): xx = s * X * q; lampe(c, (xx, y, h + .10), dr, .15 * k, .10 * k); c.tube([(xx - .085 * k, y, h + .03), (xx - .085 * k, y, h + .11)], .007, 'Rail', 6); c.tube([(xx + .085 * k, y, h + .03), (xx + .085 * k, y, h + .11)], .007, 'Rail', 6)
        c.box((s * (X + .012), y1 - .06, h * .30), (.02, .08, .05), 'Beacon', .006, seg=1)
    for z, y in ((sf, y1 - e), (T - .02, yt - e), (T - .02, y0 + e), (sb, y0 + e)): c.beam((-X + .03, y, z), (X - .03, y, z), b, fr)
    c.box((0, y1 - .02, sf / 2 + .02), (w - .06, .035, sf - .02), 'Paint', .010); c.box((0, y0 + .02, sb / 2 + .02), (w - .06, .035, sb - .02), 'Paint', .010); lamellen(c, (0, y0 - .002, sb * .52), w * .5, sb * .5, 6, 'y', t=.016)
    if art == 'raupe': c.beam((0, y1 - e, sf), (0, yt - e, T), b * .55, fr)
    # Dach mit Ueberstand, Klimageraet, Luke, Antenne, Rundumleuchte
    c.prism([(y0 - .07, h - .06), (yt + .13, h - .06), (yt + .17, h - .02), (yt + .10, h + .035), (y0 + .03, h + .055), (y0 - .07, h + .02)], -X - .04, X + .04, 'Paint', .024, seg=3)
    c.prism([(yt + .10, h - .055), (yt + .16, h - .055), (yt + .26, h - .105), (yt + .25, h - .118)], -X + .02, X - .02, 'Dark', .003, seg=1)
    c.box((X * .12, y0 + d * .30, h + .09), (w * .52, d * .34, .10), 'Paint2', .03); lamellen(c, (X * .12, y0 + d * .30, h + .143), w * .42, d * .26, 6, 'z', t=.012)
    c.box((-X * .1, yt - d * .22, h + .05), (w * .42, d * .26, .02), 'Dark', .008)
    c.cyl((X * .72, y0 + .10, h + .03), (X * .72, y0 + .10, h + .09), .018, 'Dark', 10); c.tube([(X * .72, y0 + .10, h + .08), (X * .72, y0 + .02, h + .66)], .006, 'Rubber', 6)
    bx = -X * .66; c.cyl((bx, y0 + d * .30, h + .03), (bx, y0 + d * .30, h + .11), .05, 'Dark', 16); c.cyl((bx, y0 + d * .30, h + .11), (bx, y0 + d * .30, h + .22), .058, 'Beacon', 18, .012); c.cyl((bx, y0 + d * .30, h + .22), (bx, y0 + d * .30, h + .235), .045, 'Dark', 14, .004)
    # Scheibenwischer auf der geneigten Frontscheibe
    fy = lambda z: y1 + .012 - (z - sf) / (T - sf) * (y1 - yt)
    for x in ((-X * .42, X * .22) if w > 1.7 else (X * (.72 if art == 'raupe' else .30),)):
        z0 = sf + .045; hh = (T - sf) * .42; q = -.34 * k
        c.box((x, fy(z0) + .015, z0), (.09, .05, .06), 'Dark', .012); c.tube([(x, fy(z0) + .045, z0), (x + q * .5, fy(z0 + hh * .5) + .038, z0 + hh * .5), (x + q, fy(z0 + hh) + .030, z0 + hh)], .009, 'Dark', 6)
        c.beam((x + q - .10, fy(z0 + hh * .55) + .014, z0 + hh * .55), (x + q + .09, fy(z0 + hh * 1.45) + .014, z0 + hh * 1.45), .014, 'Rubber', bevel=0)
    KAB = c.done()
    # --- Glas
    g = Part('Glas', at); q = .045
    g.quad((-X + q, y1 - .015, sf + .02), (X - q, y1 - .015, sf + .02), (X - q, yt - .015, T - .05), (-X + q, yt - .015, T - .05))
    for s in (-1, 1): x = s * (X - .02); g.poly([(x, y0 + q, ss + .02), (x, y1 - q, ss + .02), (x, y1 - q, max(sf, ss + .02)), (x, yt - q, T - .05), (x, y0 + q, T - .05)])
    g.quad((-X + q, y0 + .02, sb + .03), (X - q, y0 + .02, sb + .03), (X - q, y0 + .02, T - .05), (-X + q, y0 + .02, T - .05)); GL = g.done()
    # --- Innen
    n = Part('Innen', at); I = .024
    for s in (-1, 1):
        x = s * (X - e - I)
        for a, bb in (((x, y1 - .06, .06), (x, y1 - .06, sf)), ((x, y1 - .06, sf), (x, yt - .06, T - .05)), ((x, y0 + .06, .06), (x, y0 + .06, T - .05)), ((x, y0, T - .05), (x, yt - .06, T - .05)), ((x, ym, .06), (x, ym, T - .05))): n.beam(a, bb, .060, 'CabIn', bevel=.012)
        n.box((s * (X - .045), 0, ss / 2 + .02), (.02, d - .10, ss - .04), 'CabIn', .004, seg=1); n.box((s * (X - .062), (ym + y1) / 2 - .05, ss * .62), (.03, (y1 - ym) * .62, .10), 'Seat', .012); n.box((s * (X - .065), y1 - .22, ss - .06), (.03, .14, .03), 'Steel', .008, seg=1)
    for z, y in ((sf, y1 - .055), (T - .05, yt - .055), (T - .05, y0 + .06), (sb, y0 + .06)): n.beam((-X + .04, y, z), (X - .04, y, z), .060, 'CabIn', bevel=.012)
    n.box((0, (y0 + yt) / 2, T - .035), (w - .10, yt - y0 - .08, .025), 'Seat', .006); n.box((0, y0 + d * .45, T - .055), (.26, .12, .02), 'White', .006, seg=1); n.box((0, y0 + .05, sb / 2), (w - .10, .02, sb), 'CabIn', .004); n.box((0, 0, .072), (w - .08, d - .08, .014), 'Rubber', .003, seg=1)
    for i in range(6): n.box((0, y1 - .16 - i * .09, .083), (w * .55, .035, .008), 'Dark', 0, seg=1)
    n.cyl((-X * .72, yt - .11, T - .075), (X * .72, yt - .11, T - .075), .026, 'Seat', 12)
    # Sitz mit Federung, Armlehnen, Gurt; der Fahrer sitzt mittig
    sy = y0 + d * .5 - .12 * k; sx = 0; B = lambda x, y, z: (sx + x * k, sy + y * k, .08 + z * k); S = lambda *q: tuple(v * k for v in q)
    n.box(B(0, 0, .10), S(.40, .42, .16), 'Dark', .03)
    for i in range(3): n.box(B(0, 0, .19 + i * .035), S(.36, .38, .022), 'Rubber', .008, seg=1)
    n.box(B(0, .02, .37), S(.50, .50, .13), 'Seat', .05, seg=3); n.box(B(0, -.24, .70), S(.47, .13, .62), 'Seat', .05, ('X', .12), 3); n.box(B(0, -.175, .70), S(.27, .04, .52), 'CabIn', .02, ('X', .12)); n.box(B(0, -.31, 1.10), S(.27, .10, .19), 'Seat', .04, ('X', .12), 3)
    for s in (-1, 1): n.box(B(s * .215, .03, .42), S(.09, .46, .09), 'Seat', .035); n.tube([B(s * .08, -.30, 1.0), B(s * .08, -.31, 1.05)], .009, 'Steel', 6)
    n.tube([B(-.22, -.16, .98), B(0, -.09, .72), B(.20, .04, .46)], .013, 'ReflRed', 6); n.box(B(.24, .04, .46), S(.03, .05, .08), 'ReflRed', .006, seg=1)
    O = []; AUGE = Vector(at) + Vector((0, sy - .04 * k, .08 + 1.12 * k))
    eng = (X - .34 * k) # Platz neben dem Sitz
    def hebel(name, x):
        px, py, pz = sx + x * k, sy + .27 * k, .08 + .665 * k
        n.box((px, sy + .02 * k, .08 + .50 * k), S(.13, .66, .17), 'CabIn', .025); n.box((px, sy - .14 * k, .08 + .615 * k), S(.11, .34, .06), 'Seat', .02); n.box((px, sy - .02 * k, .08 + .24 * k), S(.06, .30, .36), 'Dark', .02)
        j = Part(name, Vector(at) + Vector((px, py, pz - .06 * k))); j.cyl((0, 0, -.02), (0, 0, .045 * k), .036 * k, 'Rubber', 16, .01, .018 * k); j.cyl((0, 0, .035 * k), (0, .008, .11 * k), .012 * k, 'Steel', 10); j.cyl((0, .008, .10 * k), (0, .02, .20 * k), .021 * k, 'Dark', 14, .008, .025 * k); j.box((0, .022, .215 * k), (.050 * k, .055 * k, .035 * k), 'Dark', .012)
        j.box((0, .030, .236 * k), (.014, .014, .010), 'GlowAmber', 0, seg=1); O.append(j.done())
    def knoepfe(x, y, z, cnt, dy=.05, tilt=0):
        for i in range(cnt): n.box((x, y + (i - (cnt - 1) / 2) * dy * k, z), (.045 * k, .032 * k, .014), ('GlowGreen', 'Dark', 'GlowAmber', 'Dark', 'White', 'GlowRed')[i % 6], .003, seg=1)
    def tafel(name, c, sz, tx, tz=0):
        """Anzeige: Flaeche fuer das Livebild, zum Fahrer geneigt (tx) und gedreht (tz)"""
        M = Matrix.Rotation(tz, 3, 'Z') @ Matrix.Rotation(tx, 3, 'X'); c = Vector(c); f = lambda x, z, y=0: c + M @ Vector((x, y, z))
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(sz[0] + .035, .035, sz[1] + .035), verts=bm.verts); bmesh.ops.transform(bm, matrix=Matrix.Translation(f(0, 0, .021)) @ M.to_4x4(), verts=bm.verts); n._add(bm, 'Dark', .010, 2)
        t = Part(name, Vector(at)); a, z_ = sz[0] / 2, sz[1] / 2; t.quad(f(-a, -z_, -.004), f(a, -z_, -.004), f(a, z_, -.004), f(-a, z_, -.004), 'Dark'); O.append(t.done())
    if art in ('kipper', 'lader'): # Lenksaeule, Lenkrad, Pedale, Instrumente hinter dem Lenkrad
        hoch = art == 'kipper'; lz = .72 * k; ly = sy + .50 * k; zt = max(sf + .02, .56 * k)
        if hoch:
            n.prism([(y1 - .06, .30), (y1 - .06, sf + .02), (y1 - .16, sf + .055), (y1 - .30 * k, sf + .045), (y1 - .36 * k, sf - .03), (y1 - .30 * k, .34)], -X + .06, X - .06, 'CabIn', .025, seg=3)
            n.prism([(y1 - .14, sf + .02), (y1 - .16, sf + .125 * k), (y1 - .34 * k, sf + .115 * k), (y1 - .36 * k, sf + .095 * k), (y1 - .36 * k, sf - .02)], -.23 * k, .23 * k, 'CabIn', .02, seg=2)
            tafel('TafelA', (0, y1 - .372 * k, sf + .045 * k), (.36 * k, .125 * k), -.22); tafel('TafelB', (X * .56, y1 - .36 * k, sf + .125 * k), (.25 * k, .165 * k), -.18, -.38)
            n.cyl((X * .56, y1 - .28 * k, sf), (X * .56, y1 - .31 * k, sf + .10), .02, 'Dark', 10)
            for q in (-.62, .30, .86): n.box((X * q, y1 - .355 * k, sf - .025), (.13 * k, .02, .055), 'Rail', .006, seg=1); lamellen(n, (X * q, y1 - .366 * k, sf - .025), .11 * k, .05, 3, 'y', 'Dark', .008)
            for i in range(5): n.box((-X * .62 + (i - 2) * .05 * k, y1 - .345 * k, sf + .035), (.034 * k, .012, .03), ('GlowGreen', 'Dark', 'GlowAmber', 'GlowRed', 'Dark')[i], .003, ('X', -.5), 1)
            kx = X * .62; n.box((kx, sy + .10, .26 * k), (.26 * k, .70 * k, .40 * k), 'CabIn', .03); knoepfe(kx + .05, sy - .02, .47 * k, 5); n.cyl((kx - .03, sy + .30 * k, .44 * k), (kx - .03, sy + .32 * k, .60 * k), .013, 'Steel', 10); n.box((kx - .03, sy + .325 * k, .63 * k), (.045, .05, .08), 'Dark', .016)
        else:
            n.prism([(ly + .02, .08), (ly + .16, .08), (ly + .10 * k, .52 * k), (ly - .02, .50 * k)], -.07, .07, 'CabIn', .02); n.box((0, ly + .06 * k, .585 * k), (.36 * k, .07, .16 * k), 'CabIn', .022, ('X', -.35))
            tafel('TafelA', (0, ly + .02 * k, .60 * k), (.30 * k, .105 * k), -.35); tafel('TafelB', (X - .15 * k, y1 - .30 * k, .80 * k), (.20 * k, .14 * k), -.12, -.75); n.tube([(X - .08, y1 - .20, .5 * k), (X - .11, y1 - .24, .80 * k)], .016, 'Dark')
            hebel('JoyR', .37); n.box((-.37 * k, sy - .10 * k, .08 + .56 * k), S(.09, .36, .06), 'Seat', .02); knoepfe(.37 * k, sy + .13 * k, .08 + .592 * k, 3, .042); n.box((X - .11, y0 + d * .30, ss * .60), (.12, d * .34, ss * .85), 'CabIn', .03); knoepfe(X - .11, y0 + d * .30, ss * 1.04, 6, .06)
        r_ = .195 * k; v = Part('Lenkrad', Vector(at) + Vector((0, ly - .05 * k, lz))); ring = [(cos(i * tau / 28) * r_, sin(i * tau / 28) * r_, 0) for i in range(29)]; v.tube(ring, .0155, 'Rubber', 8)
        for a in (pi * 1.5, pi * .17, pi * .83): v.beam((cos(a) * .03, sin(a) * .03, -.02), (cos(a) * r_ * .97, sin(a) * r_ * .97, -.002), .030, 'CabIn', .014, .004)
        v.lathe([(-.045, .03), (-.03, .058), (.0, .055), (.008, .04), (.010, 0)], 'CabIn', 20, axis='z'); v.box((0, 0, .010), (.032, .022, .006), 'Yellow', .002, seg=1); v.cyl((-r_ * .7, r_ * .72, 0), (-r_ * .7, r_ * .72, .05), .018, 'Dark', 12, .005); O.append(v.done())
        n.cyl((0, ly + .10 * k, .42 * k), (0, ly - .04 * k, lz - .04), .032, 'Dark', 14); n.tube([(-.05, ly - .01, lz - .06), (-.19 * k, ly - .03, lz - .035)], .010, 'Dark', 6)
        for i, px in enumerate((-.15, .03, .19)): n.box((px * k, ly + .16 * k, .15 * k), (.085 * k, .025, .17 * k), 'Rubber', .008, ('X', -.62)); n.cyl((px * k, ly + .18 * k, .08), (px * k, ly + .17 * k, .14 * k), .012, 'Steel', 8, 0)
    else:
        hebel('JoyL', -.37); hebel('JoyR', .37); knoepfe(.37 * k, sy + .13 * k, .08 + .592 * k, 3, .042); knoepfe(-.37 * k, sy + .13 * k, .08 + .592 * k, 3, .042)
        n.prism([(y1 - .06, .08), (y1 - .06, sf + .02), (y1 - .15, sf + .06), (y1 - .24, sf + .02), (y1 - .20, .08)], -X + .06, X - .06, 'CabIn', .025, seg=2)
        tafel('TafelA', (-.02, y1 - .20, sf + .125 * k), (.34 * k, .12 * k), -.42); tafel('TafelB', (X * .62, y1 - .26, sf + .20 * k), (.22 * k, .15 * k), -.25, -.42); n.tube([(X * .62, y1 - .16, sf), (X * .62, y1 - .22, sf + .16)], .016, 'Dark')
        for px in (-.13, .13): n.box((px * k, y1 - .27, .16), (.10, .025, .18), 'Rubber', .008, ('X', -.6))
        n.box((X - .11, y0 + d * .28, ss * .58), (.12, d * .36, ss * .80), 'CabIn', .03); knoepfe(X - .11, y0 + d * .28, ss * .99, 6, .06)
    # Funk, Feuerloescher, Becher
    n.box((X * .2, y0 + .13, T - .13), (.28, .13, .08), 'Dark', .012); n.box((X * .2 - .03, y0 + .20, T - .13), (.12, .006, .035), 'GlowAmber', 0, seg=1)
    n.cyl((-X + .15, y0 + .16, .09), (-X + .15, y0 + .16, .40), .052, 'ReflRed', 16, .02); n.cyl((-X + .15, y0 + .16, .40), (-X + .15, y0 + .16, .47), .02, 'Dark', 10)
    IN = n.done(); print('AUGE', tuple(round(q, 3) for q in AUGE)); O.append(leer('Auge', AUGE)); return [KAB, GL, IN] + O

def leer(name, p, h=1.0, roll=0.0):
    """Leerer Knoten als Marke: Lage, dazu Schrifthoehe (Skalierung) und Neigung fuer Schilder"""
    o = bpy.data.objects.new(name, None); o.location = p; o.scale = (h, h, h); o.rotation_euler = (roll, 0, 0); bpy.context.collection.objects.link(o); return o
