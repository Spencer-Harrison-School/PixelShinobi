"""Build the three static, Y-up glTF costume studies. Requires numpy and trimesh."""
from pathlib import Path
from math import sin, cos, pi
import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals

OUT = Path(__file__).parent
NAMES = ["dusk_courier", "cinder_kite", "reed_oracle"]


def build(k):
    scene = trimesh.Scene()
    cloth, edge, scarf, pants, light = [
        ("314968", "bd9861", "783e44", "333951", "ffe397"),
        ("bd4c42", "ffd493", "403854", "36334b", "ffbe78"),
        ("527866", "e0c681", "c99959", "374858", "b6ffda"),
    ][k]
    ink, leather, wrap = "212237", "4a3741", "958782"

    head_piece = False

    def mesh(name, verts, faces, color):
        verts = np.array(verts, dtype=float)
        y = verts[:,1].copy()
        if head_piece:
            # Compact skull, pitched forward over the collar.
            verts[:,0] = verts[:,0]*.63 - .038
            verts[:,2] = verts[:,2]*.70 + .050
            verts[:,1] = 2.69 + (y-1.85)*.79 - verts[:,2]*.14
        else:
            # Place the boot, knee, hip and shoulder at separate anatomical landmarks.
            verts[:,1] = np.interp(y,[0,.19,.34,.79,1.26,1.85,2.04],
                                      [0,.188,.695,1.20,1.76,2.69,2.84])
            verts[:,0] *= .81
            verts[:,2] *= .85

        m = trimesh.Trimesh(verts, faces, process=False)
        rgb = list(bytes.fromhex(color))
        mat = PBRMaterial(name=color, baseColorFactor=rgb+[255],
                          metallicFactor=0., roughnessFactor=.94, doubleSided=True)
        if color == light:
            mat.emissiveFactor = np.array(rgb)/400
        m.visual = TextureVisuals(material=mat)
        scene.add_geometry(m, geom_name=name, node_name=name)

    def surface(name, rings, color, closed=True, caps=True):
        n = len(rings[0])
        faces = []
        for row in range(len(rings)-1):
            for i in range(n if closed else n-1):
                a, b = row*n+i, row*n+(i+1)%n
                faces.extend([[a,b,b+n],[a,b+n,a+n]])
        if closed and caps:
            top = (len(rings)-1)*n
            for i in range(1,n-1):
                faces.extend([[0,i+1,i],[top,top+i,top+i+1]])
        mesh(name,np.concatenate(rings),faces,color)

    def loft(name, rows, color, fold=0, n=32):
        # Each horizontal ring has its own center for pose, taper and swept tips.
        rings = []
        for j,(x,y,z,w,d) in enumerate(rows):
            ring = []
            for i in range(n):
                a = 2*pi*i/n
                ripple = 1+fold*(cos(8*a+j*.18)+.4*sin(5*a-j*.23))
                ring.append([x+w*sin(a)*ripple,y,z+d*cos(a)*ripple])
            rings.append(ring)
        surface(name,rings,color)

    def band(name,x,y,z,w,d,h,color):
        loft(name,[(x,y,z,w,d),(x,y+h,z,w*.99,d*.99)],color)

    def tail(name, rows, color):
        # A raised center crease gives each hanging panel a readable fold.
        rings = [[[x-w,y,z],[x,y-.018,z+.047],[x+w,y+.038,z-.012]] for x,y,z,w in rows]
        surface(name,rings,color,False)

    for s in (-1,1):
        side = "L" if s<0 else "R"
        x = s*(.305 if k!=1 else .395)
        z = [.19,.29,.13][k]*s
        loft(side+" split-toe boot",[(x,.015,z+.09,.166,.235),(x,.08,z+.115,.18,.25),
             (x,.17,z+.06,.158,.20),(x,.25,z,.13,.13)],leather)
        band(side+" sole",x,.02,z+.10,.177,.25,.045,ink)
        loft(side+" tapered gaiter",[(x,.182,z,.108,.12),(x,.238,z,.111,.125),
             (x,.298,z,.144,.143),(x,.35,z,.136,.14)],wrap)
        for j in range(5):
            y = .203 + j*.027
            radius = .116+j*.007
            binding = []
            for h in [0,.0055]:
                binding.append([[x+radius*sin(a),y+h+.009*sin(a),
                                 z+(radius+.009)*cos(a)] for a in np.arange(32)*2*pi/32])
            surface(side+f" spiral binding {j}",binding,leather,caps=False)
        loft(side+" pleated trousers",[(x,.34,z,.13,.14),(x+s*.035,.395,z,.228,.229),
            (x+s*.055,.54,z,.316,.292),(x+s*.045,.79,z-.02,.327,.323),
            (x,.985,z-.03,.303,.28),(x*.79,1.17,z*.6,.255,.242),
            (x*.65,1.30,0,.19,.19)],pants,.092)
        band(side+" gathered cuff",x,.324,z,.153,.156,.055,ink)
        arm = s*(.60 if k!=1 else .55)
        loft(side+" sleeve",[(arm,.99,.066,.11,.12),(arm,1.16,.044,.153,.16),
             (s*.50,1.46,0,.167,.185),(s*.32,1.66,0,.15,.17)],pants)
        band(side+" glove cuff",arm,.98,.075,.117,.123,.09,wrap)
        loft(side+" mitten",[(arm,.872,.10,.066,.073),(arm,.93,.11,.103,.113),
             (arm,1.02,.08,.092,.10)],leather)
    loft("undershirt",[(0,1.06,0,.355,.25),(0,1.31,0,.42,.28),(0,1.65,0,.45,.25),
         (0,1.79,0,.24,.20)],ink)
    band("woven obi",0,1.17,0,.419,.295,.14,scarf)

    def cloak(a,t,offset=0):
        sw = sin(a)
        drop = [.11*cos(3*a+.2),.27*sw+.08*cos(2*a),.15*cos(4*a)-.14*cos(a)][k]
        y = (1-t)*1.85+t*(1.14+drop)
        fullness = sin(t*pi*.85)
        fold = .034*cos(10*a+.65*t)*t
        w = .265+.47*t+.17*fullness+offset+fold
        d = .235+.16*t+.082*fullness+offset+fold
        return [sin(a)*w,y,cos(a)*d]
    angles = np.arange(80)*2*pi/80
    def layer(name, levels, color, offset=0):
        surface(name,[[cloak(a,t,offset) for a in angles] for t in levels],color,caps=False)
    layer("draped mantle",[1,.84,.64,.37,.18,0],cloth)
    layer("woven hem",[.983,.955],edge,.006)
    layer("border field",[.95,.79],ink,.009)
    layer("border top piping",[.798,.782],edge,.013)
    # Repeated embroidered lozenges span the entire circumference.
    for i in range(20):
        a = i*2*pi/20
        if k==1:
            coords = [(a-.09,.928),(a+.012,.82),(a+.095,.82),(a-.003,.928)]
        elif k==2:
            coords = [(a-.11,.9),(a-.025,.82),(a+.11,.835),(a+.028,.902)]
        else:
            coords = [(a-.098,.87),(a,.813),(a+.098,.87),(a,.93)]
        mesh(f"hem embroidery {i}",[cloak(u,v,.018) for u,v in coords],[[0,1,2],[0,2,3]],edge)
    # A bias-wrapped shoulder scarf crosses the upper mantle on the diagonal.
    if k==0:
        for j in range(3):
            rows = []
            for h in [.15,0]:
                rows.append([cloak(a,.10+j*.077+h+.055*sin(a+.75*j),.030-.006*j)
                             for a in angles])
            surface(f"shoulder wrap {j}",rows,["713a40","81434a","68373e"][j],caps=False)
        tail("second scarf end",[(.018,1.81,.32,.09),(.042,1.46,.456,.10),
             (.063,1.04,.47,.118),(.033,.79,.48,.111)],scarf)
    if k==2:
        for s in (-1,1):
            tail(f"split train {s}",[(s*.27,1.52,-.32,.15),(s*.32,1.03,-.49,.20),
                 (s*.45,.56,-.60,.18),(s*.54,.42,-.60,.03)],cloth)
    if k!=2:
        reach = 1 if k==1 else -1
        tail("windward scarf",[(reach*.15,1.80,-.14,.113),(reach*.56,1.68,-.28,.107),
             (reach*.91,1.26,-.36,.096),(reach*1.13,1.07,-.40,.018)],scarf)
    if k==0:
        tail("long scarf blade",[(-.08,1.82,.28,.126),(-.10,1.54,.405,.12),
             (-.16,1.18,.465,.117),(-.24,.92,.46,.105),(-.27,.77,.447,.023)],scarf)

    if k==1:
        tail("crossbody stole",[(-.33,1.74,.23,.078),(-.14,1.56,.395,.075),
             (.12,1.36,.446,.08),(.39,1.17,.40,.06)],scarf)

    # Hood shell surrounds a recessed face aperture. Front edge peaks above the eyes.
    head_piece = True
    hood = ["29364a",scarf,cloth][k]
    rings = []
    for z,rx,ry,cy,shift in [(-.39,.07,.09,2.18,-.10),(-.28,.323,.34,2.12,-.04),
                              (-.07,.403,.415,2.10,0),(.14,.39,.395,2.095,0),
                              (.31,.324,.304,2.075,0),(.23,.292,.277,2.075,0)]:
        ring = []
        for a in angles[::4]:
            peak = max(0,cos(a))**5
            ring.append([shift+rx*sin(a),cy+ry*cos(a)+.05*peak+.10*sin(a),z+.16*peak])
        rings.append(ring)
    # Open the final face ring by connecting a dark inset lining separately.
    n = len(rings[0])
    for j in range(len(rings)-1):
        surface(f"hood shell {j}",[rings[j+1]+[rings[j+1][0]],rings[j]+[rings[j][0]]],
                ink if j==4 else hood,False)
    mesh("hood back",rings[0],[[0,i,i+1] for i in range(1,n-1)],hood)
    mesh("shadowed face",rings[-1],[[0,i,i+1] for i in range(1,n-1)],ink)
    for s in (-1,1):
        x = s*.128
        mesh(f"lantern eye {s}",[(x-s*.096,2.133,.32),(x+s*.092,2.192,.325),
             (x+s*.070,2.094,.32),(x-s*.036,2.054,.32)],[[0,1,2],[0,2,3]],light)
    head_piece = False
    for j in range(3):
        loft(f"wrapped cowl {j}",[(0,1.745+.059*j,.028,.324+.011*j,.274+.014*j),
            (0,1.80+.059*j,.035,.35+.012*j,.30+.014*j),
            (0,1.837+.059*j,.034,.329+.012*j,.286+.014*j)],scarf,.016)
    head_piece = True
    if k==2:
        loft("bent traveling hat",[(0,2.32,-.045,.54,.414),(0,2.362,-.06,.627,.465),
             (-.026,2.438,-.079,.53,.399),(-.08,2.59,-.101,.292,.251),
             (-.17,2.72,-.123,.146,.13),(-.292,2.76,-.123,.075,.069),
             (-.427,2.687,-.105,.013,.016)],cloth,.035)
        band("hat binding",0,2.347,-.056,.626,.463,.024,edge)
    if k==1:
        loft("headwrap knot",[(.27,2.33,-.16,.085,.07),(.39,2.42,-.18,.102,.086),
             (.47,2.50,-.22,.019,.018)],scarf)
        tail("headband pennant",[(.31,2.35,-.14,.07),(.55,2.37,-.22,.069),
             (.75,2.30,-.29,.055),(.86,2.32,-.32,.008)],cloth)
    path = OUT/(NAMES[k]+".glb")
    scene.export(path)
    print(path.name, len(scene.geometry), "parts")


if __name__ == "__main__":
    for variant in range(3):
        build(variant)



