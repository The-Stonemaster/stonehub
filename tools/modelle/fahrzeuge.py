"""Baut die Modelle der Kipper, Radlader und Raupen: python3 fahrzeuge.py <id> <ziel.glb>
Braucht nur das Python-Paket bpy. Alle Masse kommen aus gg_defs.gd; der Ursprung liegt wie in der Fahrphysik
(Raeder: Achshoehe, Ketten: Unterkante). Bewegliche Teile stehen mit ihrem Drehpunkt in der Datei."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from teile import *
import masse

def spanne(f, n=60):
    v = [f(i / n) for i in range(n + 1)]; return min(v), max(v)

# ------------------------------------------------------------------------------------------------ Radlader
def lader(D):
    R, W, TX = D['wheel_r'], D['wheel_w'], D['track'] / 2; ya, yb = [-a for a in D['axles']]; s = R / .78
    AP = Vector(D['arm_pivot']); al = D['arm_len']; bw, bd = D['bucket_w'], D['bucket_d']; at = D['cab_at']; cw, cd, ch = D['cab'][0], abs(D['cab'][1]), D['cab'][2]
    xi = TX - W / 2 # Innenkante der Reifen
    grp = kabine(at, D['cab'], 'lader', 'b')
    # --- Hinterwagen
    h = Part('Hinten'); yc0 = at[1] - cd / 2; yh = yc0 - .04; ye = yb - R * 1.42; zb = at[2]; zh = max(zb + .62 * ch * .62, R * 1.62)
    for q in (-1, 1): h.prism([(-.10 * s, -.30 * s), (-.10 * s, .42 * s), (yb - .9 * s, .46 * s), (yb - .9 * s, -.12 * s), (yb + .35 * s, -.30 * s)], q * .34 * s - .035 * s, q * .34 * s + .035 * s, 'Paint2', .012)
    h.box((0, (yb - .3 * s) / 2, .10 * s), (.62 * s, abs(yb) + .7 * s, .34 * s), 'Paint2', .03)
    for z in (-.26, .36): h.box((0, -.05 * s, z * s), (.56 * s, .34 * s, .05 * s), 'Paint2', .012); h.cyl((0, .0, (z - .05) * s), (0, .0, (z + .07) * s), .075 * s, 'Steel', 16)
    achse(h, xi + .02, yb, 0, .19 * s)
    # Rahmenkasten unter der Kabine mit Tank und Trittstufen
    kx = min(cw / 2, xi + .04); h.prism([(at[1] + cd / 2 - .02, zb - .22 * s), (at[1] + cd / 2 - .02, zb - .01), (yh, zb - .01), (yh, zb - .34 * s)], -cw / 2 + .02, cw / 2 - .02, 'Paint2', .025)
    yk = (at[1] + cd / 2 + yb + R * 1.1) / 2 if yb + R * 1.1 < at[1] + cd / 2 else at[1]; ln = max(.42 * s, min(.95 * s, at[1] + cd / 2 - (yb + R * 1.08)))
    for q in (-1, 1):
        xk = TX - .02 * s; h.box((q * (xk - .10 * s), yk, -.02 * s), (.40 * s, ln, .56 * s), 'Paint' if q > 0 else 'Paint2', .035, seg=2); leiter(h, q * (xk + .12 * s), yk, -.40 * s, .28 * s, ln * .72, 3)
        h.box((q * (xk - .06 * s), yk, .30 * s), (.52 * s, ln * 1.02, .035 * s), 'Dark', .008); lamellen(h, (q * (xk - .06 * s), yk, .322 * s), .42 * s, ln * .8, 5, 'z', 'Rail', .012)
        griff(h, [(q * (xk + .13 * s), yk + ln * .46, .32 * s), (q * (xk + .16 * s), yk + ln * .46, .6 * s), (q * (cw / 2 + .10), at[1] + cd * .42, zb + ch * .30), (q * (cw / 2 + .02), at[1] + cd * .42, zb + ch * .36)], .017 * s)
        # Kotfluegel hinten: Bogen aus Kunststoff
        kotfluegel(h, q * (xi - .04 * s), q * (TX + W / 2 + .05 * s), yb, 0, R * 1.17, 28, 168, .035 * s, 'Dark', .09 * s)
        h.box((q * (TX), yb - R * 1.18, .10 * s), (W * .9, .02, .34 * s), 'Rubber', .004, seg=1)
    # Motorhaube: nach hinten abfallend, mit Lueftungsgittern, Wartungsklappen und Kuehlergrill
    hx = min(xi - .05 * s, cw / 2); zu = .40 * s
    haube(h, [(yh, zu), (yh, zh), (yb - R * .55, zh - .06 * s), (ye + .16 * s, zh - .26 * s), (ye + .02 * s, zh - .52 * s), (ye + .02 * s, zu)], hx, 'Paint', .055 * s)
    for q in (-1, 1):
        X = q * (hx + .003); L = yh - ye; fuge(h, X, [(yh - .10 * L, zu + .05 * s), (yh - .10 * L, zh - .13 * s), (yh - .53 * L, zh - .14 * s), (yh - .53 * L, zu + .05 * s)], .012 * s); fuge(h, X, [(yh - .56 * L, zu + .05 * s), (yh - .56 * L, zh - .16 * s), (yh - .86 * L, zh - .40 * s), (yh - .86 * L, zu + .05 * s)], .012 * s)
        lamellen(h, (X, yh - .31 * L, zu + .30 * s), .36 * L, .34 * s, 7); lamellen(h, (X, yh - .70 * L, zu + .25 * s), .20 * L, .26 * s, 5)
        for y in (.16, .47): h.box((X + q * .008, yh - y * L, zu + .12 * s), (.022, .09 * s, .035 * s), 'Dark', .006, seg=1)
    h.box((0, ye - .002, zu + (zh - .55 * s - zu) * .45), (hx * 1.62, .05, max(.2 * s, (zh - .62 * s - zu) * .9)), 'Dark', .02); lamellen(h, (0, ye - .03, zu + (zh - .55 * s - zu) * .45), hx * 1.5, max(.18 * s, (zh - .66 * s - zu) * .85), 6, 'y', 'Rail')
    h.box((0, yh - (yh - ye) * .30, zh - .012 * s), (hx * 1.15, (yh - ye) * .34, .03), 'Dark', .010); lamellen(h, (0, yh - (yh - ye) * .30, zh + .008 * s), hx * 1.0, (yh - ye) * .30, 8, 'z', 'Rail', .014)
    # Gegengewicht
    h.prism([(ye + .34 * s, -.10 * s), (ye + .34 * s, zu + .02), (ye - .10 * s, zu + .02), (ye - .17 * s, zu - .10 * s), (ye - .17 * s, .06 * s), (ye - .06 * s, -.10 * s)], -(TX + W * .30), TX + W * .30, 'Paint', .05 * s, seg=3)
    for q in (-1, 1):
        rueckleuchte(h, (q * TX * .78, ye - .178 * s, .24 * s), s); lampe(h, (q * hx * .72, ye + .015 * s, zh - .44 * s), -1, .14 * s, .09 * s)
        for i in range(4): x = q * (TX * .42 - i * .11 * s); h.poly([(x, ye - .173 * s, .10 * s), (x + .11 * s, ye - .173 * s, .10 * s), (x + .16 * s, ye - .173 * s, .20 * s), (x + .05 * s, ye - .173 * s, .20 * s)][::1], 'ReflRed' if i % 2 else 'ReflWhite')
        gelaender(h, [(q * (hx - .04), yh - .06, zh - .02), (q * (hx - .04), yb - R * .5, zh - .06 * s)], .26 * s, .014 * s, 'Rail')
    h.cyl((0, ye - .16 * s, .18 * s), (0, ye - .24 * s, .18 * s), .06 * s, 'Steel', 16); h.box((0, ye - .182 * s, .33 * s), (.42 * s, .02, .11 * s), 'White', .006, seg=1)
    auspuff(h, hx * .52, yh - (yh - ye) * .60, zh - .12 * s, zh + .55 * s, .055 * s); vorabscheider(h, -hx * .50, yh - (yh - ye) * .58, zh - .12 * s, zh + .16 * s, .10 * s)
    grp.append(h.done())
    # --- Vorderwagen
    f = Part('Vorn'); yf = ya + .10 * s; px = .27 * s; ax = min(xi - .10 * s, .56 * s) # ax: Mitte der Hubarme
    f.box((0, ya * .62, .06 * s), (.50 * s, ya * 1.0, .40 * s), 'Paint2', .03); achse(f, xi + .02, ya, 0, .19 * s)
    for z in (-.17, .27): f.box((0, .06 * s, z * s), (.40 * s, .42 * s, .05 * s), 'Paint2', .012)
    top = AP.z + .13 * s
    for q in (-1, 1): # Lagerbock: Platten beiderseits der Arme
        for o in (-.105, .105): x = q * ax + o * s; f.prism([(.18 * s, -.02 * s), (ya + .30 * s, -.02 * s), (ya + .30 * s, .26 * s), (AP.y + .36 * s, .52 * s), (AP.y + .17 * s, AP.z - .02), (AP.y + .11 * s, top), (AP.y - .11 * s, top), (AP.y - .18 * s, AP.z - .06), (AP.y - .24 * s, .45 * s)], x - .022 * s, x + .022 * s, 'Paint', .008)
        f.box((q * ax, AP.y + .02 * s, .20 * s), (.20 * s, .52 * s, .30 * s), 'Paint', .012); f.cyl((q * (ax - .15 * s), AP.y, AP.z), (q * (ax + .15 * s), AP.y, AP.z), .055 * s, 'Steel', 16); f.bolts([(q * (ax + .128 * s), AP.y + cos(a) * .075 * s, AP.z + sin(a) * .075 * s) for a in (.6, 2.7, 4.7)], (q, 0, 0), .014 * s, .010 * s)
        kotfluegel(f, q * (xi - .02 * s), q * (TX + W / 2 + .04 * s), ya, 0, R * 1.15, 52, 158, .03 * s, 'Dark', .07 * s); f.beam((q * .30 * s, ya - .30 * s, .30 * s), (q * (xi + .06 * s), ya - .36 * s, R * 1.02), .06 * s, 'Paint2')
        # Scheinwerfer auf Haltern, Blinker
        lx, ly_, lz_ = q * (TX + W * .12), ya - R * .30, R * 1.13; f.tube([(lx, ly_, lz_ - .02), (lx, ly_, lz_ + .20 * s)], .020 * s, 'Dark'); lampe(f, (lx, ly_ + .02, lz_ + .30 * s), 1, .20 * s, .17 * s, t=.10 * s); f.box((lx + q * .135 * s, ly_ + .02, lz_ + .30 * s), (.05 * s, .07 * s, .13 * s), 'Beacon', .010); gx = lx; f.tube([(gx - .12 * s, ly_ + .09 * s, lz_ + .19 * s), (gx - .12 * s, ly_ + .09 * s, lz_ + .41 * s)], .007, 'Rail', 6); f.tube([(gx + .12 * s, ly_ + .09 * s, lz_ + .19 * s), (gx + .12 * s, ly_ + .09 * s, lz_ + .41 * s)], .007, 'Rail', 6)
    f.box((0, AP.y - .02 * s, AP.z - .30 * s), (2 * ax - .12 * s, .14 * s, .34 * s), 'Paint', .02); f.cyl((-ax, AP.y + .02 * s, .62 * s), (ax, AP.y + .02 * s, .62 * s), .07 * s, 'Paint', 16)
    f.box((0, AP.y - .10 * s, AP.z - .24 * s), (.40 * s, .20 * s, .26 * s), 'Dark', .025)
    for i in range(5): x = (i - 2) * .075 * s; f.tube(spline([(x, AP.y - .18 * s, AP.z - .28 * s), (x, AP.y - .32 * s, AP.z - .36 * s), (x * .8, AP.y - .34 * s, .55 * s), (x * .6, .05, .34 * s)], 5), .017 * s, 'Rubber')
    TF = Vector((0, AP.y - .02 * s, AP.z + .10 * s)); [f.prism([(TF.y - .10 * s, AP.z - .20 * s), (TF.y + .10 * s, AP.z - .20 * s), (TF.y + .06 * s, TF.z + .06 * s), (TF.y - .06 * s, TF.z + .06 * s)], q * .10 * s - .016 * s, q * .10 * s + .016 * s, 'Paint', .006) for q in (-1, 1)]; f.cyl((-.14 * s, TF.y, TF.z), (.14 * s, TF.y, TF.z), .035 * s, 'Steel', 12)
    grp.append(f.done())
    # --- Hubgeruest: zwei geschwungene Arme, Querrohr, Umlenkhebel (Z-Kinematik)
    a = Part('Arm', AP); cl = [(-.02 * al, 0, .035 * al), (.10 * al, .018 * al, .050 * al), (.30 * al, .055 * al, .070 * al), (.50 * al, .068 * al, .076 * al), (.68 * al, .045 * al, .066 * al), (.85 * al, .012 * al, .050 * al), (1.0 * al, 0, .036 * al), (1.02 * al, 0, .026 * al)]
    ol = limb(cl); C = (.56 * al, .095 * al); bx = bw * .30
    for q in (-1, 1):
        a.prism(ol, q * ax - .045 * s, q * ax + .045 * s, 'Paint', .010)
        up, lo = ol[:len(cl)], ol[len(cl):][::-1]
        for ln_ in (up, lo):
            for p0, p1 in zip(ln_[1:-2], ln_[2:-1]): dx, dz = p1[0] - p0[0], p1[1] - p0[1]; a.box((q * ax, (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2), (.125 * s, math.hypot(dx, dz) + .01, .018 * s), 'Paint', .004, ('X', math.atan2(dz, dx)), 1)
        for y, r in ((0, .085), (al, .075)): a.cyl((q * ax - .075 * s, y, 0), (q * ax + .075 * s, y, 0), r * s, 'Paint', 22)
        a.cyl((q * ax - .085 * s, .47 * al, -.005 * al), (q * ax + .085 * s, .47 * al, -.005 * al), .060 * s, 'Steel', 16); a.tube([(q * (ax - .075 * s), p[0], p[1] + .02 * s) for p in up[1:6]], .014 * s, 'Steel', 6)
    a.cyl((-ax, .64 * al, .055 * al), (ax, .64 * al, .055 * al), .052 * al, 'Paint', 24)
    for q in (-1, 1): a.prism([(.66 * al, .02 * al), (.66 * al, .09 * al), (C[0] + .035 * al, C[1] + .045 * al), (C[0] - .035 * al, C[1] + .045 * al), (C[0] - .04 * al, C[1] - .03 * al)], q * .115 * s - .018 * s, q * .115 * s + .018 * s, 'Paint', .006)
    a.cyl((-.16 * s, C[0], C[1]), (.16 * s, C[0], C[1]), .045 * s, 'Steel', 14)
    grp.append(a.done())
    K = lader_z(D); rb, rt, ll = K['rb'], K['rt'], K['ll']
    u = Part('Umlenk'); u.prism([(-.045 * s, -rb), (.045 * s, -rb), (.095 * s, -.1 * rb), (.075 * s, .3 * rt), (.045 * s, rt), (-.045 * s, rt), (-.065 * s, .3 * rt), (-.05 * s, -.1 * rb)], -.075 * s, .075 * s, 'Paint', .014)
    for z in (-rb, 0, rt): u.cyl((-.095 * s, 0, z), (.095 * s, 0, z), .065 * s, 'Paint', 18); u.cyl((-.125 * s, 0, z), (.125 * s, 0, z), .032 * s, 'Steel', 12)
    grp.append(u.done()); u = Part('Lenker'); u.prism([(0, -.05 * s), (ll, -.05 * s), (ll, .05 * s), (0, .05 * s)], -.05 * s, .05 * s, 'Paint', .012); [u.cyl((-.075 * s, y, 0), (.075 * s, y, 0), .065 * s, 'Paint', 16) for y in (0, ll)]; grp.append(u.done())
    # --- Schaufel: Profil wie in der Erdphysik (Boden bei -0.15 bd, Tiefe bd)
    b = Part('Schaufel', AP + Vector((0, al, 0))); w = bw / 2
    PR = [(q.x * bd, q.y * bd) for q in spline([(p[0], p[1], 0) for p in ((1.0, -.150), (.62, -.150), (.34, -.142), (.185, -.095), (.115, .03), (.095, .24), (.115, .46), (.165, .64), (.26, .76))], 4)]; MID = (.5 * bd, .3 * bd); AUS = offset(PR, -.03 * s, MID)
    b.prism(PR + AUS[::-1], -w, w, 'Bucket', 0)
    seite = PR + [(1.0 * bd, -.10 * bd)]
    for q in (-1, 1):
        b.prism([(1.0 * bd, -.17 * bd)] + AUS[2:] + [PR[-1], (.60 * bd, .38 * bd), (.99 * bd, -.06 * bd)], q * w - .016 * s, q * w + .016 * s, 'Bucket', .004, seg=1)
        b.prism([(.26 * bd, .765 * bd), (.62 * bd, .39 * bd), (1.01 * bd, -.06 * bd), (.96 * bd, -.10 * bd), (.57 * bd, .33 * bd), (.20 * bd, .70 * bd)], q * w - .028 * s, q * w + .028 * s, 'Steel', .006, seg=1)
        b.prism([(1.10 * bd, -.165 * bd), (1.02 * bd, -.03 * bd), (.80 * bd, -.03 * bd), (.80 * bd, -.165 * bd)], q * (w + .024 * s) - .014 * s, q * (w + .024 * s) + .014 * s, 'Steel', .004, seg=1); b.bolts([(q * (w + .038 * s), y * bd, -.10 * bd) for y in (.86, .95)], (q, 0, 0), .020 * s, .014 * s, 'Dark')
        for o in (-.09, .09): b.prism([(-.10 * bd, -.03 * bd), (-.07 * bd, .10 * bd), (.06 * bd, .52 * bd), (.14 * bd, .60 * bd), (.09 * bd, .30 * bd), (.10 * bd, .03 * bd), (.18 * bd, -.11 * bd), (.0, -.09 * bd)], q * ax + o * s - .020 * s, q * ax + o * s + .020 * s, 'Bucket', .006)
        b.cyl((q * ax - .12 * s, 0, 0), (q * ax + .12 * s, 0, 0), .045 * s, 'Steel', 14)
        b.prism([(-.03 * bd, .20 * bd), (-.11 * bd, .40 * bd), (-.04 * bd, .50 * bd), (.14 * bd, .62 * bd), (.10 * bd, .40 * bd), (.09 * bd, .20 * bd)], q * .10 * s - .018 * s, q * .10 * s + .018 * s, 'Bucket', .006)
    LG = K['lug']; b.cyl((-.13 * s, LG[0], LG[1]), (.13 * s, LG[0], LG[1]), .036 * s, 'Steel', 14)
    b.prism([(1.10 * bd, -.166 * bd), (1.10 * bd, -.158 * bd), (.90 * bd, -.135 * bd), (.80 * bd, -.135 * bd), (.80 * bd, -.166 * bd)], -w, w, 'Steel', .003, seg=1); b.bolts([(-w + bw * (i + .5) / 10, .86 * bd, -.135 * bd) for i in range(10)], (0, 0, 1), .018 * s, .008 * s, 'Dark')
    b.prism([(.20 * bd, .74 * bd), (.27 * bd, .72 * bd), (.34 * bd, .84 * bd), (.31 * bd, .87 * bd), (.18 * bd, .80 * bd)], -w, w, 'Bucket', .006); b.cyl((-w, .12 * bd, .66 * bd), (w, .12 * bd, .66 * bd), .035 * s, 'Bucket', 14)
    for x in (-.36, -.12, .12, .36): b.prism([p for p in AUS[8:26]] + [p for p in offset(PR, -.055 * s, MID)[8:26]][::-1], x * bw - .035 * s, x * bw + .035 * s, 'Bucket', .004, seg=1)
    grp.append(b.done())
    grp += zylinder('Hub', K['hub'][0] * .95, .072 * s); grp += zylinder('Kipp', K['kipp'][0] * .95, .082 * s); grp += zylinder('Lenk', .40 * s, .040 * s); grp.append(rad('Rad', R, W, 'Paint', 20)); print('Laengen', K)
    grp += [leer('PAuspuff', (hx * .52, yh - (yh - ye) * .60 - .1 * s, zh + .72 * s)), leer('Logo', (ax + .048 * s, AP.y + .245 * al, AP.z + .052 * al), .034 * al, .19), leer('TypHeck', (0, ye - .196 * s, .33 * s), .062 * s)]; return grp

def lader_z(D):
    """Gelenkpunkte der Z-Kinematik wie in GGVehicleArt._pose_loader; prueft die Zylinderhuebe"""
    s = D['wheel_r'] / .78; AP = D['arm_pivot']; al = D['arm_len']; bd = D['bucket_d']; lug = (-.06 * bd, .42 * bd); rho = math.hypot(*lug); C = (.56 * al, .095 * al); dc = math.hypot(al - C[0], C[1]); hi, lo = 1.03 * (dc + rho), .93 * (dc - rho)
    rb = (hi - lo) / 2; ll = (hi + lo) / 2; rt = .62 * rb; amin = -math.asin((AP[2] + D['wheel_r'] - .15 * bd + .02) / al); A = []; H = []
    rot = lambda p, a: (p[0] * cos(a) - p[1] * sin(a), p[0] * sin(a) + p[1] * cos(a))
    for i in range(41):
        arm = amin + (.82 - amin) * i / 40; q = rot((.47 * al, -.005 * al), arm); H.append(math.hypot(q[0] + AP[1] - .20 * s, q[1] + AP[2] - .16 * s))
        for j in range(41):
            t = -1.05 + 1.77 * j / 40 - arm; L = rot(lug, t); L = (al + L[0], L[1]); dx, dz = L[0] - C[0], L[1] - C[1]; d = math.hypot(dx, dz); u = (rb * rb - ll * ll + d * d) / (2 * d); hh = math.sqrt(max(0, rb * rb - u * u)); ux, uz = dx / d, dz / d
            J = (ux * u + uz * hh, uz * u - ux * hh); T = (C[0] - J[0] / rb * rt, C[1] - J[1] / rb * rt); F = rot((-.02 * s, .10 * s), -arm); A.append(math.hypot(T[0] - F[0], T[1] - F[1]))
    return {'rb': rb, 'rt': rt, 'll': ll, 'lug': lug, 'hub': (min(H), max(H)), 'kipp': (min(A), max(A))}

# ------------------------------------------------------------------------------------------------ Planierraupe
def raupe(D, id):
    G, TL, TW, TH = D['track_gauge'] / 2, D['track_len'], D['track_w'], D['track_h']; k = TH / .85; bx, bl, bh = D['body'][0] / 2, abs(D['body'][1]), D['body'][2]; by = D['body_y']; at = D['cab_at']; cw, cd, ch = D['cab'][0], abs(D['cab'][1]), D['cab'][2]
    BW, BH, BZ = D['blade_w'], D['blade_h'], -D['blade_z']; s = BW / 3.6; grp = kabine(at, D['cab'], 'raupe', 'b')
    u = Part('Rumpf'); r = TH / 2 - .075 * k; ym = TL / 2 - TH / 2; zm = TH / 2; xi = G - TW / 2
    # Laufwerk
    for q in (-1, 1):
        x = q * G; w = TW * .30
        u.prism([(-ym * .72, zm - .13 * k), (ym * .80, zm - .13 * k), (ym * .92, zm), (ym * .80, zm + .13 * k), (-ym * .72, zm + .13 * k)], x - w, x + w, 'Paint', .025 * k); u.box((x + q * w, 0, zm), (.03 * k, ym * 1.1, .14 * k), 'Paint2', .008)
        n = max(5, round(2 * ym / (.36 * k)))
        for i in range(n):
            y = -ym * .84 + i * ym * 1.68 / (n - 1); z = TH / 2 - r + .13 * k; u.cyl((x - TW * .33, y, z), (x + TW * .33, y, z), .088 * k, 'Dark', 16)
            for o in (-.22, .22): u.cyl((x + o * TW - .02 * k, y, z), (x + o * TW + .02 * k, y, z), .115 * k, 'Dark', 18, .006)
            u.cyl((x + q * TW * .33, y, z), (x + q * TW * .37, y, z), .045 * k, 'Steel', 12, .004)
        u.prism([(-ym * .80, zm - .11 * k), (ym * .80, zm - .11 * k), (ym * .76, zm - .25 * k), (-ym * .76, zm - .25 * k)], x + q * TW * .355 - .012, x + q * TW * .355 + .012, 'Paint', .006, seg=1)
        for y in (-.35, .4): u.cyl((x - TW * .22, y * ym, zm + r - .12 * k), (x + TW * .22, y * ym, zm + r - .12 * k), .06 * k, 'Dark', 14); u.box((x, y * ym, zm + .17 * k), (.08 * k, .10 * k, .12 * k), 'Paint', .01)
        # Leitrad vorn, Turas hinten mit Zaehnen und Endantrieb
        u.cyl((x - .06 * k, ym, zm), (x + .06 * k, ym, zm), r - .055 * k, 'Dark', 32, .02 * k); u.lathe([(-TW * .30, .13 * k), (-TW * .30, .17 * k), (-.07 * k, .2 * k), (.07 * k, .2 * k), (TW * .30, .17 * k), (TW * .30, .13 * k), (TW * .30, 0)], 'Paint', 24, (x, ym, zm)) if q > 0 else u.lathe([(TW * .30, .13 * k), (TW * .30, .17 * k), (.07 * k, .2 * k), (-.07 * k, .2 * k), (-TW * .30, .17 * k), (-TW * .30, .13 * k), (-TW * .30, 0)], 'Paint', 24, (x, ym, zm))
        nz = 23; g = []
        for i in range(nz * 2):
            for o in (-.3, .3): a = (i + o) * tau / (nz * 2); rr = r - .01 * k if i % 2 else r - .065 * k; g.append((-ym + cos(a) * rr, zm + sin(a) * rr))
        u.prism(g, x - .035 * k, x + .035 * k, 'Steel', 0); xo = x + q * TW * .36
        u.cyl((x - TW * .30, -ym, zm), (x + TW * .30, -ym, zm), .19 * k, 'Paint', 26, .015); u.cyl((min(x, xo), -ym, zm), (max(x, xo), -ym, zm), .15 * k, 'Paint2', 24, .012); u.bolts([(xo, -ym + cos(a) * .115 * k, zm + sin(a) * .115 * k) for a in [i * tau / 10 for i in range(10)]], (q, 0, 0), .014 * k, .012 * k)
        u.bolts([(x + q * TW * .30, -ym + cos(a) * .17 * k, zm + sin(a) * .17 * k) for a in [i * tau / 14 for i in range(14)]], (q, 0, 0), .012 * k, .010 * k)
        # Kettenabdeckung mit Trittflaechen
        zf = TH + .10 * k; u.box((x, -.12 * TL, zf), (TW * 1.04, TL * .86, .035 * k), 'Paint2', .010); lamellen(u, (x, -.12 * TL, zf + .022 * k), TW * .8, TL * .74, max(7, int(TL * 4)), 'z', 'Rail', .012)
        u.prism([(TL * .31, zf - .018 * k), (TL * .31, zf + .018 * k), (TL * .45, zf - .08 * k), (TL * .45, zf - .115 * k)], x - TW * .52, x + TW * .52, 'Paint2', .008); u.box((x + q * TW * .52, -.12 * TL, zf - .05 * k), (.02, TL * .84, .12 * k), 'Paint', .006)
        for y in (-.30, .22): u.beam((q * bx * .55, y * TL, by + .10), (q * (xi + .06), y * TL, zf - .03), .07 * k, 'Paint2')
        leiter(u, q * (G + TW / 2 + .035 * k), at[1] + cd * .22, zm + .02 * k, zf, .34 * max(k, .85), 1, axis='y')
        # Aufstieg, Werkzeugkasten beziehungsweise Tank neben der Kabine
        zk = at[2] - .02; xk = (cw / 2 + G + TW * .30) / 2; wk = G + TW * .30 - cw / 2 + .10; u.box((q * xk, at[1] - cd * .30, (zf + zk + .12 * s) / 2), (wk, cd * .56, zk + .12 * s - zf), 'Paint', .045 * s, seg=3); fuge(u, q * (xk + wk / 2 + .002), [(at[1] - cd * .52, zf + .06), (at[1] - cd * .52, zk + .04 * s), (at[1] - cd * .08, zk + .04 * s), (at[1] - cd * .08, zf + .06)]); u.box((q * (xk + wk / 2 + .008), at[1] - cd * .12, (zf + zk) / 2), (.02, .04, .10 * s), 'Dark', .005, seg=1); u.box((q * xk, at[1] - cd * .30, zk + .125 * s), (wk * .8, cd * .46, .012), 'Dark', .003, seg=1)
        if zk - zf > .3: u.box((q * xk, at[1] + cd * .16, (zf + zk) / 2 - .02), (wk * .9, .26 * s, .03), 'Rail', .006, seg=1); u.beam((q * (cw / 2), at[1] + cd * .16, (zf + zk) / 2 - .05), (q * (xk + wk * .3), at[1] + cd * .16, (zf + zk) / 2 - .05), .035, 'Dark')
        griff(u, [(q * (xk + wk * .46), at[1] - .02, zf + .05), (q * (xk + wk * .46), at[1] + .02, zk + .20 * s), (q * (xk + wk * .46), at[1] - cd * .14, zk + .42 * s), (q * (xk + wk * .46), at[1] - cd * .46, zk + .42 * s), (q * (xk + wk * .46), at[1] - cd * .5, zk + .10 * s)], .017 * max(s, .8), 'Yellow')
        u.cyl((q * (xk), at[1] - cd * .30, zk + .13 * s), (q * xk, at[1] - cd * .30, zk + .19 * s), .055 * s, 'Dark', 14)
        # Bolzenlager der Schubarme
        u.cyl((q * (G + TW * .30), -.06 * TL, zm), (q * (G + TW / 2 + .17 * s), -.06 * TL, zm), .085 * s, 'Dark', 18); u.cyl((q * (G + TW / 2 + .15 * s), -.06 * TL, zm), (q * (G + TW / 2 + .19 * s), -.06 * TL, zm), .11 * s, 'Paint', 20)
    # Wanne, Querbalken, Rumpf
    u.prism([(-TL * .52, by * .55), (TL * .42, by * .55), (TL * .55, by * .85), (TL * .55, by + .16), (-TL * .56, by + .16), (-TL * .56, by * .75)], -xi + .05, xi - .05, 'Paint2', .04 * s); u.beam((-G, .22 * TL, zm + .06 * k), (G, .22 * TL, zm + .06 * k), .15 * k, 'Paint2')
    hy1 = min(BZ - .62 * s, TL * .5 + .28 * s); hy0 = at[1] + cd / 2 + .02; hx = min(bx * .74, xi + TW * .15); zt = min(at[2] + ch * .37, by + bh); zt1 = zt - .13 * s
    haube(u, [(hy0, by + .10), (hy0, zt), (hy1 - .18 * s, zt1), (hy1, zt1 - .16 * s), (hy1, by + .02), (hy1 - .1 * s, by - .10 * s), (hy0 + .3 * s, by - .05 * s)], hx, 'Paint', .055 * s)
    L = hy1 - hy0; Z = by + .14; H = zt1 - .10 * s - Z
    for q in (-1, 1):
        X = q * (hx + .003); fuge(u, X, [(hy0 + .07 * L, Z), (hy0 + .07 * L, Z + H * .70), (hy0 + .50 * L, Z + H * .70), (hy0 + .50 * L, Z)]); fuge(u, X, [(hy0 + .53 * L, Z), (hy0 + .53 * L, Z + H * .70), (hy0 + .92 * L, Z + H * .70), (hy0 + .92 * L, Z)]); lamellen(u, (X, hy0 + .285 * L, Z + H * .37), .34 * L, H * .52, 7); lamellen(u, (X, hy0 + .725 * L, Z + H * .37), .30 * L, H * .52, 7)
        for y in (.12, .45, .57, .88): u.box((X + q * .007, hy0 + y * L, Z + H * .06), (.02, .07 * s, .035 * s), 'Dark', .005, seg=1)
        # Hubzylinderlager am Kuehlerrahmen, Scheinwerfer
        u.box((q * (hx + .05 * s), hy1 - .16 * s, zt1 - .24 * s), (.16 * s, .22 * s, .24 * s), 'Paint2', .02); u.cyl((q * (hx + .02), hy1 - .16 * s, zt1 - .24 * s), (q * (hx + .30 * s), hy1 - .16 * s, zt1 - .24 * s), .045 * s, 'Steel', 14)
        lampe(u, (q * hx * .70, hy1 - .13 * s, zt1 + .085 * s), 1, .17 * s, .11 * s); u.box((q * hx * .70, hy1 - .14 * s, zt1 + .01), (.05, .05, .08 * s), 'Dark', .006, seg=1)
        u.tube(spline([(q * (hx + .02), hy1 - .5 * s, zt1 - .32 * s), (q * (hx + .09 * s), hy1 - .42 * s, zt1 - .22 * s), (q * (hx + .12 * s), hy1 - .28 * s, zt1 - .20 * s)], 5), .018 * s, 'Rubber')
    u.box((0, hy1 + .004, (by + zt1) / 2 - .06 * s), (hx * 1.66, .05, (zt1 - by) * .72), 'Dark', .02); 
    for i in range(9): u.box((-hx * .72 + i * hx * .18, hy1 + .032, (by + zt1) / 2 - .06 * s), (.022 * s, .03, (zt1 - by) * .66), 'Paint2', .005, seg=1)
    for z in (.3, .7): u.box((0, hy1 + .040, by + (zt1 - by) * z - .06 * s), (hx * 1.6, .025, .03 * s), 'Paint2', .005, seg=1)
    lamellen(u, (0, hy0 + L * .34, zt - .05 * s + .012), hx * 1.0, L * .28, 7, 'z', 'Dark', .03)
    ex = hx * .52; auspuff(u, ex, hy0 + L * .62, zt - .15 * s, zt + .52 * s, .050 * s); vorabscheider(u, -hx * .48, hy0 + L * .60, zt - .15 * s, zt + .13 * s, .095 * s)
    # Heck: Tank, Kuehler, Zughaken oder Aufreisser
    yr = at[1] - cd / 2 - .02; ye = min(yr - .42 * s, -TL * .56); zr = at[2] + ch * .30
    haube(u, [(yr, by + .05), (yr, zr), (ye + .16 * s, zr - .03 * s), (ye, zr - .17 * s), (ye, by + .02), (ye + .12 * s, by - .06 * s)], bx * .80, 'Paint', .06 * s); u.box((0, ye - .002, (by + zr) / 2), (bx * 1.05, .035, (zr - by) * .50), 'Dark', .015); lamellen(u, (0, ye - .02, (by + zr) / 2), bx * .95, (zr - by) * .44, 6, 'y', 'Rail')
    u.box((0, (yr + at[1] + cd / 2) / 2, (by + at[2]) / 2 + .04), (cw * .94, cd, at[2] - by + .02), 'Paint', .03); u.cyl((-bx * .45, (ye + yr) / 2, zr - .02), (-bx * .45, (ye + yr) / 2, zr + .06 * s), .07 * s, 'Dark', 16)
    for q in (-1, 1): rueckleuchte(u, (q * bx * .64, ye - .01, zr - .30 * s), s * .7); lampe(u, (q * bx * .62, ye + .10 * s, zr + .05 * s), -1, .14 * s, .09 * s)
    zd = by * .72
    if id == 'r7': u.box((0, -TL * .57, zd), (.30, .34, .10), 'Paint2', .02); [u.box((0, -TL * .57 - .26, zd + o), (.16, .26, .03), 'Steel', .008) for o in (-.06, .06)]; u.cyl((0, -TL * .57 - .30, zd - .10), (0, -TL * .57 - .30, zd + .14), .022, 'Steel', 12)
    else: # Aufreisser: Parallelogramm, Querbalken, Zaehne
        yb_ = -TL * .56; n = 3 if id == 'r45' else 2
        for q in (-1, 1):
            for z in (.0, .34): u.prism([(yb_ + .10, zd + (z + .05) * s), (yb_ - .72 * s, zd + (z + .19) * s), (yb_ - .72 * s, zd + (z + .09) * s), (yb_ + .10, zd + (z - .05) * s)], q * .46 * s - .045 * s, q * .46 * s + .045 * s, 'Paint', .012)
            u.cyl((q * .20 * s, yb_, zd + .30 * s), (q * .20 * s, yb_ - .40 * s, zd + .24 * s), .06 * s, 'Paint', 16); u.cyl((q * .20 * s, yb_ - .40 * s, zd + .24 * s), (q * .20 * s, yb_ - .74 * s, zd + .19 * s), .035 * s, 'Chrome', 14, .003)
            for z in (.14, .48): u.cyl((q * .38 * s, yb_ - .72 * s, zd + z * s), (q * .54 * s, yb_ - .72 * s, zd + z * s), .055 * s, 'Steel', 14)
        ybk = yb_ - .84 * s; u.box((0, ybk, zd + .28 * s), (1.70 * s, .24 * s, .34 * s), 'Paint', .03)
        for i in range(n):
            x = (i - (n - 1) / 2) * (1.36 * s / max(1, n - 1)); u.box((x, ybk - .02, zd + .28 * s), (.17 * s, .36 * s, .44 * s), 'Paint2', .02); u.prism([(ybk + .07 * s, zd + .62 * s), (ybk - .09 * s, zd + .62 * s), (ybk - .11 * s, .30 * s), (ybk + .03 * s, .13 * s), (ybk + .20 * s, .07 * s), (ybk + .12 * s, .30 * s)], x - .04 * s, x + .04 * s, 'Dark', .010)
            u.prism([(ybk - .10 * s, .30 * s), (ybk + .02 * s, .11 * s), (ybk + .24 * s, .045 * s), (ybk + .11 * s, .22 * s), (ybk + .06 * s, .32 * s)], x - .06 * s, x + .06 * s, 'Steel', .008); u.cyl((x - .11 * s, ybk, zd + .36 * s), (x + .11 * s, ybk, zd + .36 * s), .03 * s, 'Steel', 12)
    u.box((0, ye - .03, zr - .50 * s), (.42 * s, .02, .11 * s), 'White', .005, seg=1)
    grp.append(u.done())
    # Kettenglied (Bolzenebene z = 0), Teilung .185 k
    t = Part('Glied'); t.box((0, 0, -.03 * k), (TW, .178 * k, .020 * k), 'Track', .004, seg=1); t.prism([(-.072 * k, -.038 * k), (-.040 * k, -.038 * k), (-.050 * k, -.076 * k), (-.064 * k, -.076 * k)], -TW * .49, TW * .49, 'Track', 0)
    for o in (-.075, .075): t.box((o * k, 0, .012 * k), (.045 * k, .195 * k, .07 * k), 'Track', .006, seg=1)
    for o in (-1, 1): t.bolts([(o * .16 * k, y * k, -.040 * k) for y in (0, .045)], (0, 0, -1), .013 * k, .008 * k)
    sh = t.done(); grp.append(sh)
    # --- Schild: gewoelbt, Schneide geschraubt, Eckmesser, Ueberlaufschutz, Rippen hinten. Ursprung Mitte Unterkante
    b = Part('Schild', (0, BZ, .2)); w = BW / 2; f = lambda i: ((-.20 * sin(pi * min(1, i * 1.06)) + .05 * i) * BH, i * BH); FR = [f(i / 12) for i in range(13)]; RU = [(y - .035 * s, z) for y, z in FR]
    b.prism(FR + RU[::-1], -w, w, 'Paint', 0); b.prism([(FR[0][0] + .030 * s, .0), (FR[2][0] + .018 * s, .17 * BH), (FR[2][0] - .01, .17 * BH), (FR[0][0] - .012, .0)], -w + .24 * s, w - .24 * s, 'Steel', .004, seg=1)
    b.bolts([(-w + .32 * s + i * (BW - .64 * s) / 13, (FR[1][0] + FR[2][0]) / 2 + .026 * s, .125 * BH) for i in range(14)], (0, 1, .3), .020 * s, .010 * s, 'Dark')
    b.prism([(FR[-1][0] + .012, BH), (FR[-1][0] + .05 * s, BH * 1.07), (FR[-1][0] - .12 * s, BH * 1.07), (FR[-1][0] - .17 * s, BH * .93), (FR[-1][0] - .035 * s, BH * .93)], -w * .97, w * .97, 'Paint', .010)
    for q in (-1, 1):
        b.prism([(FR[0][0] + .05 * s, -.02 * s), (FR[2][0] + .035 * s, .19 * BH), (FR[2][0] - .03 * s, .19 * BH), (FR[0][0] - .02 * s, -.02 * s)], min(q * (w + .02), q * (w - .25 * s)), max(q * (w + .02), q * (w - .25 * s)), 'Steel', .006, seg=1)
        b.prism([(FR[0][0] + .02, .02 * BH)] + [(p[0] + .02, p[1]) for p in FR[1:]] + [(FR[-1][0] - .16 * s, BH), (-.36 * BH, BH * .55), (-.30 * BH, BH * .12)], q * w - .022 * s, q * w + .022 * s, 'Paint', .006, seg=1)
        for x in (.22, .58): b.prism([(RU[1][0], RU[1][1])] + RU[2:12] + [(RU[-1][0] - .12 * s, BH * .93), (-.40 * BH, BH * .6), (-.36 * BH, BH * .18)], q * x * w * 1.25 - .02 * s, q * x * w * 1.25 + .02 * s, 'Paint', .006, seg=1)
        # Lager fuer Schubarm, Strebe und Hubzylinder
        xa = G + TW / 2 + .10 * s
        for o in (-.10, .10): b.prism([(-.16 * BH, .12 * BH), (-.16 * BH, .36 * BH), (-.42 * BH, .33 * BH), (-.46 * BH, .25 * BH), (-.42 * BH, .17 * BH)], q * xa + o * s - .02 * s, q * xa + o * s + .02 * s, 'Paint2', .006); b.prism([(-.16 * BH, .62 * BH), (-.10 * BH, .92 * BH), (-.36 * BH, .82 * BH), (-.38 * BH, .72 * BH)], q * xa + o * s * .8 - .016 * s, q * xa + o * s * .8 + .016 * s, 'Paint2', .006)
        xh = min(hx + .22 * s, w * .8)
        for o in (-.07, .07): b.prism([(-.18 * BH, .42 * BH), (-.18 * BH, .68 * BH), (-.40 * BH, .60 * BH), (-.40 * BH, .50 * BH)], q * xh + o * s - .016 * s, q * xh + o * s + .016 * s, 'Paint2', .006)
    b.cyl((-w * .98, -.29 * BH, .30 * BH), (w * .98, -.29 * BH, .30 * BH), .06 * s, 'Paint', 18); b.box((0, -.27 * BH, .74 * BH), (BW * .96, .06 * s, .12 * BH), 'Paint', .012)
    grp.append(b.done())
    # Schubarm entlang +y, Laenge in Ruhe
    La = math.hypot(BZ - .44 * BH + .06 * TL, .2 + .25 * BH - zm); a = Part('Schubarm'); a.prism([(-.10 * s, -.09 * s), (La * .8, -.11 * s), (La, -.06 * s), (La, .06 * s), (La * .8, .11 * s), (-.10 * s, .09 * s)], -.07 * s, .07 * s, 'Paint', .016); a.cyl((-.10 * s, La, 0), (.10 * s, La, 0), .05 * s, 'Steel', 14); a.cyl((-.085 * s, La * .56, .10 * s), (.085 * s, La * .56, .10 * s), .085 * s, 'Paint', 18)
    for q in (-1, 1): a.box((q * .075 * s, La * .42, 0), (.012, La * .5, .07 * s), 'Paint2', .004, seg=1)
    grp.append(a.done())
    hub = lambda i: math.hypot(BZ - .40 * BH - (hy1 - .16 * s), D['blade_lift'][0] + (D['blade_lift'][1] - D['blade_lift'][0]) * i + .55 * BH - (zt1 - .24 * s)); h0, h1 = spanne(hub); print('Hub', h0, h1, 'Arm', La, 'hy1', hy1, 'zt1', zt1, 'hx', hx, 'Auspuff', (ex, hy0 + L * .62, zt + .68 * s))
    grp += zylinder('Hub', h0 * .92, .060 * s); grp += zylinder('Strebe', La * .26, .060 * s)
    for n, p in (('PHub', (min(hx + .22 * s, w * .8), hy1 - .16 * s, zt1 - .24 * s)), ('PAuspuff', (ex, hy0 + L * .62 - .1 * s, zt + .70 * s))): grp.append(leer(n, p))
    grp += [leer('Logo', (hx + .006, hy0 + L * .35, Z + H * .84), min(.13 * s, L * .62 / 7.7)), leer('TypHeck', (0, ye - .043, zr - .50 * s), .062 * s)]
    return grp

from kipper import kipper

if __name__ == '__main__':
    id, ziel = sys.argv[1:3]; reset(); D = masse.load()[id]
    grp = {'lader': lambda: lader(D), 'raupe': lambda: raupe(D, id), 'kipper': lambda: kipper(D, id)}[D['type']]()
    M = [o for o in grp if o.type == 'MESH']; lose = {'Rad', 'RadHinten', 'Glied', 'Umlenk', 'Lenker', 'Arm', 'Schaufel', 'Schild', 'Schubarm', 'Mulde', 'Klappe'}
    bpy.context.view_layer.update(); fest = [o for o in M if o.name not in lose and not o.name.endswith(('Rohr', 'Stange1', 'Stange2'))]
    ab = [(o, o.location.copy()) for o in M if o not in fest]
    for i, (o, _) in enumerate(ab): o.location = (30 + 12 * i, 0, 0) # einzeln backen, damit nichts von der Ruhelage abhaengt
    bpy.context.view_layer.update(); bake_ao(fest)
    for o, _ in ab: bake_ao([o], dist=.5 if o.name in ('Schaufel', 'Rad', 'RadHinten', 'Glied') else .9, floor=.35)
    for o, p in ab: o.location = p
    export(ziel)
