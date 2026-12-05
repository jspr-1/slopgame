"""Generate the original street-study meshes and 15 parcel layouts. Run in Blender."""
import json
import math
import sys
from pathlib import Path
import bpy
import bmesh

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import Geo, V, FRONT, window, door, railing
from build import make_object, bounds, ROOT

OUT = Path(ROOT) / "assets/buildings/residential/street"
meshes = {}


def part(name):
    meshes[name] = Geo()
    return meshes[name]


def box_part(name, material):
    g = part(name)
    g.box(material, -.5, .5, 0, 1, -.5, .5)


def facade(name, kind):
    g = part(name)
    entry = kind == "entry"
    shop = kind == "display"
    width = 1.24 if entry else 2.34 if shop else 1.45
    sill = .06 if entry else .42 if shop else .72
    head = 2.47
    half = width / 2
    g.wall("wall", FRONT, -1.5, 1.5, 0, 3, [(-half, half, sill, head)])
    if entry:
        door(g, FRONT, 0, sill, width, head-sill, inset=.17)
        g.box("stone", -.77, .77, 0, sill, -.18, .24)
    else:
        window(g, FRONT, 0, sill, width, head-sill, 2 if shop else 1, 2, inset=.16)
    for x in (-half-.055, half+.055):
        g.box("stone", x-.055, x+.055, sill-.04, head+.1, -.025, .09)
    g.box("stone", -half-.15, half+.15, head, head+.16, -.025, .15)
    g.box("stone", -half-.19, half+.19, head+.16, head+.22, -.025, .19)
    if kind in ("entry", "display"):
        # A quarter-ellipse canopy with closed cheeks and a continuous rolled lip.
        span = half+.24
        section = [(0,2.77)]
        for i in range(1,13):
            a = i * math.pi/24
            section.append((.68*math.sin(a), 2.46+.31*math.cos(a)))
        section.extend([(.68,2.38),(0,2.38)])
        left = [V(-span,y,z) for z,y in section]
        right = [V(span,y,z) for z,y in section]
        for i in range(len(left)):
            j=(i+1)%len(left)
            g.quad("awning",left[i],left[j],right[j],right[i])
        g.poly("awning",left[::-1])
        g.poly("awning",right)
    if kind == "shutter":
        for side in (-1,1):
            x=side*(half+.26)
            g.box("door",x-.145,x+.145,sill,head,-.015,.075)
            for i in range(5):
                y=sill+.23+i*.29
                g.box("timber",x-.115,x+.115,y,y+.035,.075,.093)
    if kind == "balcony":
        g.box("stone",-1.27,1.27,.33,.50,-.03,.82)
        railing(g,FRONT,-1.23,1.23,.50,.77,.85,.21)
        for x in (-1.23,1.23):
            g.box("metal",x-.025,x+.025,1.30,1.35,0,.79)
            for z in (.08,.29,.50,.71):
                g.box("metal",x-.014,x+.014,.5,1.30,z-.014,z+.014)
        for x in (-.90,.90):
            g.box("stone",x-.09,x+.09,.15,.33,0,.49)


def make_parts():
    for name in ("window","shutter","entry","display","balcony"):
        facade(name,name)
    part("blank").wall("wall",FRONT,-1.5,1.5,0,3,[])
    for name,slot in (("base","plinth"),("band","stone"),("cap","roof"),
                      ("deck","paving"),("screen","timber"),("lawn","grass")):
        box_part(name,slot)
    g=part("gable")
    for z,reverse in ((.5,False),(-.5,True)):
        corners=[V(-.5,0,z),V(.5,0,z),V(0,1,z)]
        g.poly("wall",corners[::-1] if reverse else corners)
    for sign in (-1,1):
        a,b=sorted((0,sign*.5))
        p=lambda x,z,dy: V(x,1-2*abs(x)+dy,z)
        g.quad("roof",p(a,.5,.035),p(b,.5,.035),p(b,-.5,.035),p(a,-.5,.035))
        for z in (-.5,.5):
            face=[p(a,z,0),p(b,z,0),p(b,z,.035),p(a,z,.035)]
            g.poly("stone",face if z>0 else face[::-1])
        x=sign*.5
        face=[p(x,.5,0),p(x,-.5,0),p(x,-.5,.035),p(x,.5,.035)]
        g.poly("roof",face if sign>0 else face[::-1])
    g.quad("roof",V(-.5,0,-.5),V(.5,0,-.5),V(.5,0,.5),V(-.5,0,.5))
    # A stone-rimmed attic light sits on the front slope's gable wall.
    for i in range(24):
        def rim(j, radius, depth):
            a = j * math.tau / 24
            return V(radius*.33*math.cos(a),.34+radius*math.sin(a),depth)
        g.quad("stone",rim(i,.15,.515),rim(i+1,.15,.515),rim(i+1,.10,.515),rim(i,.10,.515))
        g.quad("stone",rim(i,.15,.50),rim(i+1,.15,.50),rim(i+1,.15,.515),rim(i,.15,.515))
    g.poly("glass",[rim(j,.102,.513) for j in range(24)])
    g=part("seat")
    g.box("timber",-.78,.78,.42,.50,-.22,.22)
    for x in (-.58,.58):
        g.box("metal",x-.06,x+.06,0,.42,-.19,.19)
    g=part("pear")
    g.cyl("bark",0,0,0,2.4,.15,12,r1=.075)
    for i in range(6):
        a=i*2.40
        g.blob("leaf",.34*math.cos(a),2.20+.22*i,.34*math.sin(a),
               .71,.74,.66,12,8,.06,103+i)
    g=part("parapet")
    g.box("stone",-.5,.5,0,.23,-.5,.5)
    g.box("metal",-.5,.5,.75,.80,-.24,.24)
    for x in (-.46,-.23,0,.23,.46):
        g.box("metal",x-.012,x+.012,.23,.75,-.16,.16)
    # Cornice brackets run below the projecting masonry cap.
    g=part("corbels")
    for x in (-1.12,-.56,0,.56,1.12):
        g.box("stone",x-.095,x+.095,0,.16,-.02,.16)
        g.box("stone",x-.12,x+.12,.16,.22,-.02,.22)
    g=part("barn")
    g.wall("wall",FRONT,-1.5,1.5,0,3,[(-1.12,1.12,.03,2.52)])
    door(g,FRONT,0,.03,2.24,2.49,double=True,glazed_top=False,leaf="timber")
    g.box("stone",-1.27,1.27,2.52,2.72,-.03,.15)
    g.box("stone",-1.2,1.2,0,.04,-.2,.22)
    g=part("corner")
    for i in range(6):
        w=.34 if i%2 else .48
        y=i*.50+.012
        g.box("stone",-w/2,w/2,y,y+.477,-w/2,w/2)


class House:
    def __init__(self,family,tier):
        self.family=family
        self.tier=tier
        self.items=[]
        self.solids=[]
        self.doors=[]

    def put(self,name,x,y,z,w=1,h=1,d=1,angle=0):
        self.items.append([name,*[round(v,4) for v in (x,y,z,w,h,d,angle)]])

    def block(self,x,z,n,m,floors,roof="flat",entry=True,base_y=0,skip=(),plinth=.26):
        w,d=3*n,3*m
        y=base_y
        self.solids.append([x-w/2,y,z-d/2,w,3*floors+plinth,d])
        self.put("base",x,y,z,w+.14,plinth,d+.14)
        y+=plinth
        for floor in range(floors):
            level=y+3*floor
            for side,(count,angle) in enumerate(((n,0),(m,90),(n,180),(m,-90))):
                perpendicular=(d if side%2==0 else w)/2
                a=math.radians(angle)
                for col in range(count):
                    u=3*(col-(count-1)/2)
                    px=x+u*math.cos(a)+perpendicular*math.sin(a)
                    pz=z-u*math.sin(a)+perpendicular*math.cos(a)
                    kind="window"
                    if side in skip:
                        continue
                    if side==0 and floor==0 and col==(count-1)//2 and entry and base_y==0:
                        kind="entry"
                        self.doors.append([px,pz+.94])
                        self.put("deck",px,0,pz+.36,1.65,.255,.72)
                    elif self.family in ("bm","dt") and side==0 and floor==0:
                        kind="display"
                    elif self.family in ("dt","gc") and floor>0 and (col+side)%2==0 and self.tier:
                        kind="balcony"
                    if self.family=="vf" and not entry and side==0 and floor==0:
                        kind="barn"
                    self.put(kind,px,level,pz,angle=angle)
                    if self.family=="bm" and floor==floors-1:
                        self.put("corbels",px,level+2.72,pz,angle=angle)
            if self.family=="bm":
                for sx in (-1,1):
                    for sz in (-1,1):
                        self.put("corner",x+sx*(w/2-.10),level,z+sz*(d/2-.10))
        top=y+3*floors
        self.put("band",x,top-.10,z,w+.21,.16,d+.21)
        if roof=="gable":
            self.put("gable",x,top+.06,z,w+.22,w*.38,d+.22)
        else:
            self.put("band",x,top+.06,z,w+.39,.17,d+.39)
            self.put("cap",x,top+.23,z,w+.47,.14,d+.47)
        return top+.37


def layout(f,t):
    b=House(f,t)
    if f=="ng":
        b.block(-1.5,0,1,2,1+(t>0),"gable")
        b.block(1.5,-.35,1,2,1+(t==2),"gable",plinth=.31)
    elif f=="gc":
        for side in (-1,1):
            b.block(side*6,0,2,4,2+(t==2),entry=False)
        b.block(0,-4.5,2,1,2+(t==2),skip=(1,3),plinth=.30)
        b.put("lawn",0,0,1.3,4.6,.035,6.6)
        b.put("pear",1.3,.035,.8,.93,.93,.93)
        b.put("seat",1.3,.035,3.15)
    elif f=="bm":
        b.block(0,0,3,2,2+t)
    elif f=="vf":
        b.block(-2.6,-1,2,2+(t>0),1+(t==2),"gable")
        b.block(2.8,-2,1,2+t//2,1,"gable",entry=False)
        if t:
            b.put("deck",.9,0,1,2,.08,4)
    else:
        top=b.block(0,0,3,3,3+t)
        if t:
            b.block(0,-1.35,2,2,1,base_y=top,entry=False)
            for x in (-3,0,3):
                b.put("parapet",x,top,4.44,3,1,.13)
            for x in (-4.44,4.44):
                for z in (-3,0,3):
                    b.put("parapet",x,top,z,3,1,.13,90)
    return dict(items=b.items,solids=b.solids,doors=b.doors)


def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make_parts()
    metadata={}
    for name,geo in meshes.items():
        ob=make_object("street_"+name,geo,bpy.context.scene.collection)
        bm=bmesh.new()
        bm.from_mesh(ob.data)
        bm.normal_update()
        edges=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0)>math.radians(42)]
        if edges:
            bmesh.ops.bevel(bm,geom=edges,offset=.018,segments=3,affect="EDGES",clamp_overlap=True)
        if name=="pear":
            for face in bm.faces:
                face.smooth = ob.data.materials[face.material_index].name=="leaf"
        bm.to_mesh(ob.data)
        bm.free()
        lo,hi=bounds(geo)
        metadata[ob.name]=dict(kind="street",file="street/street.glb",aabb=list(lo)+list(hi))
    bpy.ops.export_scene.gltf(filepath=str(OUT/"street.glb"),export_format="GLB",export_animations=False)
    plans={f:[layout(f,t) for t in range(3)] for f in ("ng","gc","bm","vf","dt")}
    (OUT/"street.json").write_text(json.dumps(dict(modules=metadata,plans=plans),separators=(",",":")))


if __name__=="__main__":
    export()
