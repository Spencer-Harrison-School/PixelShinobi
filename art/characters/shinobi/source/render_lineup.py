"""Render the exported GLBs with an orthographic software rasterizer (numpy, PIL, trimesh)."""
from pathlib import Path
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import trimesh
from build_models import OUT, NAMES

BG = (36,42,55)
FG = (242,230,205)
GOLD = (210,174,119)


def render(path, pitch, yaw, height, scale):
    scene = trimesh.load_scene(path)
    w = int(height*1.05)
    canvas = np.empty((height,w,3),dtype=np.uint8)
    canvas[:] = BG
    depth = np.full((height,w),-np.inf)
    az, el = np.radians([yaw,pitch])
    camera = np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)])
    right = np.array([np.cos(az),0,-np.sin(az)])
    up = np.cross(camera,right)
    key = np.array([-.49,.68,.55])
    def project(v):
        v = v-[0,1.66,0]
        return np.column_stack([v@right*scale+w/2,-(v@up)*scale+height/2,v@camera])
    for node in scene.graph.nodes_geometry:
        transform, name = scene.graph[node]
        m = scene.geometry[name]
        v = trimesh.transform_points(m.vertices,transform)
        p = project(v)
        mat = m.visual.material
        base = np.array(mat.baseColorFactor[:3],dtype=float)
        for f in m.faces:
            tri = p[f]
            a,b,c = tri
            normal = np.cross(v[f[1]]-v[f[0]],v[f[2]]-v[f[0]])
            normal /= max(1e-12,np.linalg.norm(normal))
            if normal@camera < 0:
                normal *= -1
            l = normal@key
            band = np.searchsorted([-.28,.06,.35,.64,.85],l)
            rgb = base * [.57,.72,.86,1.,1.12,1.24][band]+np.array([4,5,11])*(1-band/5)
            if mat.emissiveFactor is not None and np.max(mat.emissiveFactor)>0:
                rgb = base*1.1
            x0,y0 = np.maximum([0,0],np.floor(tri[:,:2].min(axis=0)).astype(int))
            x1,y1 = np.minimum([w-1,height-1],np.ceil(tri[:,:2].max(axis=0)).astype(int))
            if x1<x0 or y1<y0:
                continue
            den = (b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
            if abs(den)<1e-9:
                continue
            yy,xx = np.ogrid[y0:y1+1,x0:x1+1]
            dx,dy = xx+.5-c[0], yy+.5-c[1]
            u = ((b[1]-c[1])*dx+(c[0]-b[0])*dy)/den
            t = ((c[1]-a[1])*dx+(a[0]-c[0])*dy)/den
            z = c[2]+u*(a[2]-c[2])+t*(b[2]-c[2])
            buf = depth[y0:y1+1,x0:x1+1]
            mask = (u>=0)&(t>=0)&(u+t<=1)&(z>buf)
            buf[mask]=z[mask]
            canvas[y0:y1+1,x0:x1+1][mask] = np.clip(rgb,0,255)
    mask = Image.fromarray(np.uint8(np.isfinite(depth))*255)
    base_img = Image.new("RGB",(w,height),BG)
    center = project(np.array([[0,.025,0]]))[0]
    x,y = center[:2]
    ImageDraw.Draw(base_img).ellipse((x-scale*.63,y-scale*.13,x+scale*.63,y+scale*.13),fill=(25,30,42))
    base_img.paste((23,25,40),(0,0,w,height),mask.filter(ImageFilter.MaxFilter(3)))
    base_img.paste(Image.fromarray(canvas),(0,0),mask)
    return base_img


def font(name,size):
    return ImageFont.truetype(str(Path(os.environ['WINDIR'])/'Fonts'/name),size)


def main():
    sheet = Image.new("RGB",(1260,830),BG)
    draw = ImageDraw.Draw(sheet)
    def label(x,y,value,size=20,color=FG,face="segoeui.ttf"):
        draw.text((x,y),value,font=font(face,size),fill=color)
    label(48,27,"PIXEL MAGES    /    COSTUME STUDIES",17,GOLD,"consola.ttf")
    label(46,50,"Fighter mages",48,FG,"georgia.ttf")
    draw.line((48,124,1212,124),fill=(83,87,92))
    for k,(title,desc) in enumerate(zip(["Dusk Courier","Cinder Kite","Reed Oracle"],
            ["Bordered poncho  /  trailing scarf","Bias-cut cloak  /  knotted headwrap","Split train  /  bent traveling hat"])):
        cx = 230+400*k
        path = OUT/(NAMES[k]+".glb")
        hero = render(path,9,-23,260,69).resize((410,392),Image.Resampling.NEAREST)
        sheet.paste(hero,(cx-205,128))
        label(cx-166,518,title,31,FG,"georgia.ttf")
        label(cx-166,561,desc,17)
        for j,angle in enumerate([16,160]):
            tiny = render(path,35,angle,50,13).resize((126,120),Image.Resampling.NEAREST)
            sheet.paste(tiny,(cx-145+j*157,626))
        label(cx-119,747,"FRONT",15,GOLD,"consola.ttf")
        label(cx+40,747,"BACK",15,GOLD,"consola.ttf")
    draw.line((48,606,1212,606),fill=(83,87,92))
    label(48,791,"35° ORTHOGRAPHIC   /   GAME-SCALE STUDIES, ENLARGED",15,GOLD,"consola.ttf")
    sheet.save(OUT/"fighter_lineup.png")


if __name__=="__main__":
    main()



