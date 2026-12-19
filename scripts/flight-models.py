# SPDX-License-Identifier: GPL-2.0-or-later
"""Blender offline shipyard. +X points forward, +Z is dorsal. Run as documented in FlightArt.md."""
import bpy
import json
import math
import struct
from math import cos, sin, pi, sqrt, tau
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path

root = Path(__file__).resolve().parents[1]
dest = root / 'SpaceTraderMac/Resources/FlightArt'
dest.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.context.preferences.filepaths.file_preview_type = 'NONE'
# The renderer uses these IDs for material-specific reflectance, emission and wear.
(paint, graphite, metal, stripe, glass, jet, amber, black, red, jade, bronze, chrome,
 blue, violet, ruby, green, warm, ceramic, skin, eye) = range(20)
palette = ['c4beb2','404855','858d93','dc821e','182937','59caff','ffa446','181a21','873024','21716a',
           'a0704c','d7e4ea','5e9eff','9669ff','ed3821','45debb','ffda95','ece8db','31434a','db7020']
materials = []
for code in palette:
    mat = bpy.data.materials.new('Surface ' + code)
    mat.diffuse_color = (*[(c/255)**2.2 for c in bytes.fromhex(code)],1)
    materials.append(mat)
sides = (-1,1)
verts, faces, codes, coords, sockets = [], [], [], [], []


def attach(name, x, y, z, scale):
    if isinstance(scale, (int,float)):
        scale = [scale]*3
    sockets.append(dict(name=name, origin=[x,y,z], scale=scale))


def shell(rings, mat, fine=False):
    """Loft an arbitrary section. Unroll the skin along the rings for continuous panel coordinates."""
    base, n = len(verts), len(rings[0])
    rings = [[Vector(p) for p in row] for row in rings]
    centers = [sum(row, Vector())/n for row in rings]
    flip = (rings[0][0]-centers[0]).cross(rings[0][1]-centers[0]).dot(centers[-1]-centers[0]) < 0
    if flip:
        for row in rings:
            row.reverse()
    for row in rings:
        verts.extend(row)
    def add(ids, color, uv):
        faces.append(ids)
        codes.append((color, fine))
        coords.extend(uv)
    colors = [mat]*(len(rings)-1) if isinstance(mat, int) else mat
    assert len(colors)==len(rings)-1
    add(list(range(base+n-1,base-1,-1)), colors[0], [(0,0)]*n)
    # Mean developed circumference avoids breaks along tapered surfaces.
    path = [0.]
    for i in range(n):
        path.append(path[-1]+sum((row[(i+1)%n]-row[i]).length for row in rings)/len(rings))
    u = 0
    for j,color in enumerate(colors):
        nxt = u + sum((a-b).length for a,b in zip(rings[j],rings[j+1]))/n
        for i in range(n):
            a,b = base+j*n+i,base+j*n+(i+1)%n
            add([a,b,b+n,a+n],color,[(u,path[i]),(u,path[i+1]),(nxt,path[i+1]),(nxt,path[i])])
        u = nxt
    end = base+(len(rings)-1)*n
    add(list(range(end,end+n)),colors[-1],[(0,0)]*n)


def signed(x, e):
    return math.copysign(abs(x)**e, x)


def pod(rows, mat=paint, exponent=.69, n=28, fine=False):
    # x, half-beam, half-height, optional vertical offset and lateral offset
    angles = [(signed(cos(tau*i/n),exponent),signed(sin(tau*i/n),exponent)) for i in range(n)]
    loops = []
    for row in rows:
        x,w,h,z,y = (*row,0,0)[:5]
        loops.append([(x,y+w*c,z+h*s) for c,s in angles])
    shell(loops,mat,fine)


def turn(start, end, profile, mat, n=20, fine=False):
    a,b = Vector(start),Vector(end)
    axis = (b-a).normalized()
    tangent = axis.orthogonal().normalized()
    bitangent = axis.cross(tangent)
    radial = [cos(tau*i/n)*tangent+sin(tau*i/n)*bitangent for i in range(n)]
    shell([[a.lerp(b,u)+r*d for d in radial] for u,r in profile],mat,fine)


def rod(a,b,r,m=metal,r2=None,n=10,fine=False):
    turn(a,b,[(0,r),(1,r if r2 is None else r2)],m,n,fine)


def rim(a,b,r,m=metal,n=24,fine=False):
    turn(a,b,[(0,.89*r),(.13,r),(.87,r),(1,.89*r)],m,n,fine)


def capsule(a,b,r,m=paint,n=24):
    fillet = min(.46,r/(Vector(b)-Vector(a)).length)
    profile = [(fillet*(1-cos(i*pi/12)),r*max(.025,sin(i*pi/12))) for i in range(7)]
    turn(a,b, profile+[(1-x,y) for x,y in reversed(profile)],m,n)


def conduit(points,r,m=metal,n=8,fine=True):
    path = [Vector(p) for p in points]
    rings=[]
    tangent=(path[1]-path[0]).orthogonal().normalized()
    for i,p in enumerate(path):
        axis=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
        cross=axis.cross(tangent).normalized()
        tangent=cross.cross(axis)
        rings.append([p+r*(cos(tau*j/n)*tangent+sin(tau*j/n)*cross) for j in range(n)])
    shell(rings,m,fine)


def foil(rows,sign,mat):
    # Spanwise loft, with a rolled leading edge and a narrow trailing edge.
    curve = [(-1,0),(-.91,.32),(-.33,.87),(.4,1),(.84,.7),(.98,.3),(1,.04),(.96,-.36),
             (.76,-.68),(.28,-.88),(-.45,-.62),(-.94,-.18)]
    shell([[(x+u*l,sign*y,z+v*h) for u,v in curve] for y,x,z,l,h in rows],mat)


def export(name):
    """Bake contact shadowing once per split normal. Coarse indices precede detail indices."""
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    uv=mesh.uv_layers.new()
    uv.data.foreach_set('uv',[f for pair in coords for f in pair])
    for m in materials:
        mesh.materials.append(m)
    for p,(color,_) in zip(mesh.polygons,codes):
        p.material_index=color
        p.use_smooth=True
    mesh.update()
    mesh.set_sharp_from_angle(angle=math.radians(47))
    mesh.calc_loop_triangles()
    tree=BVHTree.FromPolygons(verts,faces)
    sun=Vector((-.49,-.42,.81)).normalized()
    rays=[Vector((cos(i*2.39996)*sqrt(1-t),sin(i*2.39996)*sqrt(1-t),sqrt(t)))
          for i in range(16) for t in [(i+.5)/16]]
    indices=[[],[]]
    vertex_data=bytearray()
    normals=mesh.corner_normals
    cache,light={},{}
    for tri in mesh.loop_triangles:
        color,fine=codes[tri.polygon_index]
        for loop,idx in zip(tri.loops,tri.vertices):
            normal=normals[loop].vector
            packed=sum(round((v*.5+.5)*1023) << (10*i) for i,v in enumerate(normal))
            key=(idx,packed)
            xyz=verts[idx]
            surface=(*key,color,coords[loop])
            if surface not in cache:
                if key not in light:
                    start=xyz+normal*.0028
                    rotation=normal.to_track_quat('Z','Y')
                    blocked=0
                    for ray in rays:
                        d=tree.ray_cast(start,rotation@ray,.87)[3]
                        if d is not None:
                            blocked+=1-d/.87
                    direct=tree.ray_cast(start,sun)[0] is None
                    light[key]=(round(255*(1-blocked/len(rays))),255 if direct else 0)
                cache[surface]=len(cache)
                vertex_data.extend(struct.pack('<3fIBBBB2e',*xyz,packed,color,*light[key],0,*coords[loop]))
            indices[fine].append(cache[surface])
    bounds=[fn(p[j] for p in verts) for fn in (min,max) for j in range(3)]
    with (dest/(name+'.fmesh')).open('wb') as out:
        out.write(struct.pack('<4sIII6f',b'PMF2',len(cache),sum(map(len,indices)),len(indices[0]),*bounds))
        out.write(vertex_data)
        for batch in indices:
            out.write(struct.pack('<%dI'%len(batch),*batch))
        # Subdivide the large hull box so swept wings don't force an excessively distant camera.
        boxes=[]
        if name.startswith('Hull'):
            cells={}
            for p in verts:
                key=(int((p.x-bounds[0])*1.27),int((p.y-bounds[1])*1.18))
                cells.setdefault(key,[]).append(p)
            for points in cells.values():
                boxes.append([fn(p[j] for p in points) for fn in (min,max) for j in range(3)])
        out.write(json.dumps(dict(sockets=sockets,boxes=boxes),separators=(',',':')).encode())
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    i=len(bpy.data.objects)-1
    obj.location=(i%6*10,i//6*10,0)
    obj['sockets']=json.dumps(sockets)
    print(name,len(cache),'vertices',len(mesh.loop_triangles),'triangles',flush=True)
    for arr in [verts,faces,codes,coords,sockets]:
        arr.clear()


def drive(v):
    """Recessed magnetic nozzle, actuator petals, regeneration lines, thrust frame and intake cap."""
    length=[1.54,2.03,1.04][v]
    x=-length
    # Bell throat turns back inside the lip. Keep the recessed hot core visible from aft.
    profile=[(x+.34,.16),(x+.32,.42),(x+.24,.47),(x+.18,.5),(x+.04,.77),(x,.81),(x,.89),
             (x+.035,.93),(x+.14,.91),(-.44,.71),(-.32,.77),(-.25,.85),(.24,.87),(.43,1.01),
             (.54,1.02),(.58,1.01),(.64,1.02),(1.06,1.),(1.22,.95),(1.45,.83),(1.74,.48),(1.82,.22)]
    turn((0,0,0),(1,0,0),profile,[jet,blue,chrome,black,graphite,metal,metal,graphite,metal,bronze,black,
          graphite,metal,graphite,stripe,graphite,paint,paint,metal,graphite,black],48)
    rim((x+.28,0,0),(x+.21,0,0),.27,graphite,32)
    rim((x+.202,0,0),(x+.17,0,0),.177,jet,32)
    for i in range(18):
        a=tau*i/18
        rod((x+.289,.44*cos(a),.44*sin(a)),(x+.072,.741*cos(a),.741*sin(a)),.022,bronze,.008,n=6,fine=True)
    # Inlet dust screen, bearing cap and vanes.
    rim((1.384,0,0),(1.65,0,0),.787,graphite,40)
    rim((1.65,0,0),(1.691,0,0),.654,black,40)
    for j in range(24):
        a=tau*j/24
        rod((1.704,.62*cos(a),.62*sin(a)),(1.823,.23*cos(a+.19),.23*sin(a+.19)),.027,metal,n=6,fine=True)
    for i in range(24):
        a=tau*i/24
        def at(t,r):
            return (t,r*cos(a),r*sin(a))
        rod(at(x+.142,.939),at(-.35,.772),.026,metal if i%2 else bronze,n=6,fine=True)
        if i%3==0:
            rod(at(x+.068,.937),at(x+.216,.931),.044,metal,n=6,fine=True)
        # Segmented titanium petals and their hinge pins
        shell([[(u,r*cos(a+d),r*sin(a+d)) for d,r in [(-.115,b),(-.119,b+.041),(.119,b+.041),(.115,b)]]
               for u,b in [(x+.054,.916),(x+.23,.91),(-.42,.74)]],graphite if i%3 else metal,True)
        rod(at(-.46,.78),at(-.31,.81),.034,chrome,n=8,fine=True)
        if i%2==0:
            conduit([at(-.31,.77),at(-.17,.92),at(.21,.95),at(.38,1.)],.046,bronze if i%4 else metal)
            rod(at(.65,1.),at(1.22,.95),.025,graphite,n=6,fine=True)
        if v==1 and i%3==0:
            rod(at(.67,.99),at(1.57,.65),.124,metal,.056)
        if v==2 and i%4==0:
            capsule(at(-.29,.88),at(.59,.86),.17,ceramic,12)
    for j in range(6):
        u=x+.126+j*.11*(length-.58)
        radius=.968-(u-x-.12)*.186/(length-.55)
        conduit([(u,radius*cos(tau*q/56),radius*sin(tau*q/56)) for q in range(57)],.019,
                graphite if j%2 else bronze,6,True)
    for t,r in [(-.22,.9),(.06,.9),(.22,.9),(1.19,.985)]:
        rim((t,0,0),(t+.048,0,0),r,metal,40,True)
    export('Thruster%d'%v)


def cabin(v):
    """Pressure shell, inset wraparound glazing, mullions, seals, vision ports and chin sensors."""
    length,width,height=[(1.06,.69,.53),(1.29,.63,.417),(.9,.9,.437)][v]
    shape=[(-1,.36,.22,.03),(-.82,.69,.62,.09),(-.5,.95,.97,.11),(-.33,1,1,.12),
           (-.26,1,1,.12),(.04,.99,.96,.11),(.36,.9,.82,.08),(.67,.72,.62,.01),
           (.85,.57,.44,-.04),(.98,.34,.25,-.08),(1.02,.12,.13,-.08)]
    def point(row,a,b=1.):
        x,w,h,z=row
        return (x*length,width*w*signed(cos(a),.72)*b,height*(z+h*signed(sin(a),.72)*b))
    angles=[i*pi/20 for i in range(40)]
    pod([(x*length,w*width,h*height,z*height) for x,w,h,z in shape],
        [graphite,paint,ceramic,graphite,glass,glass,glass,graphite,paint,metal],.72,40)
    # Small shutters and a raised avionics spine run into the joint behind the canopy.
    for d in sides:
        for j in range(7):
            x=-.65*length+.041*j
            rod((x,d*.4*width,.86*height),(x,d*.59*width,.72*height),.016,black,n=6,fine=True)
        conduit([(-.73*length,d*.58*width,.22*height),(-.51*length,d*.71*width,.25*height),
                 (.16*length,d*.89*width,.23*height),(.88*length,d*.45*width,.013*height)],.032,metal)
    for i in [4,7]:
        path=[point(shape[i],a,1.01) for a in angles[:21]]
        conduit(path,.027,metal,8,False)
    for a in [0,.24,.95,pi-.95,pi-.24,pi/2,pi]:
        conduit([point(row,a,1.014) for row in shape[4:8]],.021 if v==1 else .03,graphite,8,False)
    for d in sides:
        y=d*width
        capsule((-.83*length,y*.69,.02),(.71*length,y*.72,-.06),.126,paint,16)
        rim((.46*length,y*.73,-.06),(.68*length,y*.73,-.06),.092,graphite)
        rod((.68*length,y*.73,-.06),(.7*length,y*.73,-.06),.054,red if d<0 else green)
        for i in range(6):
            x=(-.6+i*.11)*length
            rod((x,y*.89,.015),(x+.038,y*.89,.015),.027,metal,n=8,fine=True)
        if v==2:
            rod((-.63,y*.86,.15),(-.78,y*.86,.64),.024,metal,.01)
    rim((length*.93,0,-.05),(length*1.05,0,-.05),.123,graphite)
    rod((length*1.04,0,-.05),(length*1.066,0,-.05),.073,glass,n=24)
    export('Bridge%d'%v)


def radiator(v):
    """Paired folding heat exchangers with a common saddle."""
    pod([(-.72,.23,.05),(-.52,.49,.13),(.64,.46,.12),(.87,.15,.05)],metal)
    for d in sides:
        reach=[.72,1.04,.57][v]
        z=[.55,.2,.87][v]
        foil([(.21,.02,0,.59,.11),(reach,-.28,z,.41,.065),(reach+.03,-.28,z+.012,.395,.047)],d,[graphite,metal])
        for i in range(12):
            t=(i+.5)/12
            rod((-.52+1.1*t,d*.27,.09),(-.64+.74*t,d*reach,z+.05),.023,bronze if i%4==0 else black,n=6)
        rod((.1,d*.22,-.04),(.1,d*reach,z+.06),.046,metal)
        rod((-.68,d*reach,z),(.14,d*reach,z),.042,stripe)
    export('Radiator%d'%v)


def fitting_base(r=.29):
    for z,h,s,m in [(-.12,.14,1.12,graphite),(.015,.065,1.03,metal),(.08,.05,.92,black),
                    (.13,.033,.98,bronze),(.158,.06,.86,graphite)]:
        rim((0,0,z),(0,0,z+h),r*s,m,28)
    for i in range(10):
        x,y=r*cos(tau*i/10),r*sin(tau*i/10)
        rod((x,y,.034),(x,y,.085),.014,chrome,n=6,fine=True)


def weapon(i):
    fitting_base()
    light=[amber,blue,ruby,amber,blue,violet][i]
    for d in sides:
        y=d*.223
        rod((-.16,y*.6,.19),(-.04,y,.42),.073,metal,.11)
        rim((-.03,y*.72,.42),(-.03,y*1.27,.42),.116,graphite)
        rim((-.03,y*1.27,.42),(-.03,y*1.32,.42),.067,bronze)
    pod([(-.49,.11,.07,.39),(-.41,.2,.146,.41),(-.31,.24,.17,.415),
         (.094,.225,.159,.41),(.24,.168,.12,.41)], [graphite,metal,graphite,metal])
    if i<=2:
        length=[1.08,1.38,1.24][i]
        r=[.103,.071,.068][i]
        for j in range(i+1):
            z=.41+(j-i*.5)*.154
            for x0,x1,s,m in [(.11,.29,1.57,black),(.27,.36,1.4,metal),(.32,length,1,graphite),
                             (length-.18,length-.1,1.18,metal),(length-.08,length,1.19,bronze)]:
                rim((x0,0,z),(x1,0,z),s*r,m,16)
            rod((length,0,z),(length+.007,0,z),r*.72,light,n=16)
            for d in sides:
                rod((.3,d*r,z),(length-.11,d*r,z),r*.16,chrome,n=6,fine=True)
            for q in range(4):
                rim((.39+q*.058,0,z),(.407+q*.058,0,z),r*1.19,metal,16,True)
    else:
        r=[.17,.226,.255][i-3]
        for a,b,s,m in [(.1,.34,1.1,metal),(.28,.91,.84,light),(.86,.98,1.24,graphite),
                        (.97,1,1.16,bronze),(1,1.025,.87,glass),(1.025,1.03,.55,light)]:
            rim((a,0,.41),(b,0,.41),s*r,m)
        count=[6,12,16][i-3]
        for q in range(count):
            a=tau*q/count
            y,z=r*cos(a),.41+r*sin(a)
            rod((.24,y,z),(.95,y,z),.026,bronze if i==3 else graphite,n=8)
        for q in range(i-2):
            x=.37+q*.145
            rim((x,0,.41),(x+.04,0,.41),1.12*r,metal,24)
    for j in range(6):
        x=-.378+j*.053
        rod((x,-.17,.566),(x,.17,.566),.018,metal,n=6,fine=True)
    export('Weapon%d'%i)


def shield(i):
    fitting_base(.33)
    if i<2:
        rim((0,0,.17),(0,0,.27),.33,metal)
        capsule((0,0,.03),(0,0,.565),.296,chrome if i else glass,32)
        for j in range(12):
            x,y=.302*cos(tau*j/12),.302*sin(tau*j/12)
            rod((x,y,.17),(x,y,.302),.032,graphite)
            rod((x,y,.247),(x*1.096,y*1.096,.247),.018,blue)
            if i==0 and j%2==0:
                conduit([(x*cos(a),y*cos(a),.28+.293*sin(a)) for a in [k*pi/16 for k in range(8)]],.011,metal)
    else:
        rod((0,0,.14),(0,0,.67),.15,graphite,.056)
        for j in range(7):
            z=.24+.055*j
            rim((0,0,z),(0,0,z+.023),.162-.01*j,blue if j%2 else chrome)
        rim((0,0,.628),(0,0,.702),.248,metal)
        rim((0,0,.699),(0,0,.731),.121,violet)
    export('Shield%d'%i)


def gadget(i):
    fitting_base()
    if i==0:
        pod([(x,r,r*.85,.41) for x,r in [(-.57,.2),(-.5,.31),(-.46,.32),(.46,.32),(.5,.31),(.57,.2)]],
            [metal,graphite,stripe,graphite,metal],.42)
        for x in [-.41,-.19,.19,.41]:
            pod([(x+t,.332,.278,.41) for t in [-.023,.023]],graphite,.42,16)
    elif i==1:
        capsule((-.33,0,.33),(.33,0,.33),.203,paint)
        for d in sides:
            rim((0,d*.254,.47),(0,d*.254,.57),.204,metal)
            rim((0,d*.254,.57),(0,d*.254,.58),.14,glass)
            chain=[(.16,d*.1,.34),(.14,d*.39,.27),(.42,d*.38,.18),(.58,d*.25,.28)]
            for a,b in zip(chain,chain[1:]):
                rod(a,b,.04,metal)
                rim((a[0],a[1]-.048,a[2]),(a[0],a[1]+.048,a[2]),.076,graphite)
    elif i==2:
        rod((0,0,.12),(-.08,0,.39),.093,metal)
        turn((-.18,0,.31),(.11,0,.63),[(0,.093),(.3,.244),(.57,.383),(.64,.377),(.48,.274),(.22,.041)],
             [graphite,paint,chrome,glass,jade],40)
        rod((-.12,0,.41),(.19,0,.733),.024,metal)
        for d in sides:
            rod((0,d*.33,.528),(.19,0,.733),.009,chrome)
    elif i==3:
        for a,b,r,m in [(-.47,-.35,.094,black),(-.36,.16,.135,metal),(.1,.37,.182,graphite),
                        (.35,.448,.209,metal),(.441,.467,.163,glass),(.464,.483,.094,violet)]:
            rim((a,0,.36),(b,0,.36),r,m)
        for j in range(5):
            rim((j*.05-.27,0,.36),(j*.05-.25,0,.36),.151,graphite)
    else:
        capsule((-.51,0,.41),(.51,0,.41),.271,glass if i==4 else metal)
        for x in [-.31,-.19,.19,.31]:
            rim((x,0,.41),(x+.041,0,.41),.285,graphite)
        for j in range(8):
            a=tau*j/8
            y,z=.27*cos(a),.41+.27*sin(a)
            rod((-.311,y,z),(.349,y,z),.014,green if i==4 else bronze)
    export('Gadget%d'%i)


for v in range(3):
    drive(v)
    cabin(v)
    radiator(v)
    shield(v)
for v in range(6):
    weapon(v)
    gadget(v)


def hold(x,y,z,l,w,h,color=paint):
    """Chamfered intermodal pressure canister with corner castings and latching ribs."""
    pod([(x+l*u,yw*w,zh*h,z,y) for u,yw,zh in [(-.5,.7,.72),(-.483,.91,.93),(-.45,1,1),
         (-.41,1,1),(-.395,.93,.93),(.395,.93,.93),(.41,1,1),(.45,1,1),(.483,.91,.93),(.5,.7,.72)]],
        [metal,graphite,metal,black,color,black,metal,graphite,metal],.43,20)
    for d in sides:
        for s in sides:
            yy,zz=y+d*w*.83,z+s*h*.8
            rod((x-l*.46,yy,zz),(x+l*.46,yy,zz),.034,graphite,n=8)
        for j in range(9):
            t=x+l*(j-4)*.084
            rod((t,y+d*.93*w,z-.71*h),(t,y+d*.93*w,z+.71*h),.013,metal,n=6,fine=True)
    for j in range(3):
        u=x+.24*(j-1)*l
        pod([(t,.957*w,.957*h,z,y) for t in (u-.024,u+.024)],graphite,.43,20,True)


def airlock(x,y,z,r,d):
    for a,b,w,m in [(-.46,.05,1.12,graphite),(.04,.124,1.02,metal),(.12,.14,.91,black),
                    (.132,.152,.78,ceramic),(.151,.19,.4,graphite),(.19,.21,.26,glass)]:
        rim((x,y+d*a*r,z),(x,y+d*b*r,z),w*r,m,24)
    for j in range(12):
        a=tau*j/12
        u,v=x+r*.944*cos(a),z+r*.944*sin(a)
        rod((u,y+d*.107*r,v),(u,y+d*.159*r,v),r*.053,chrome,n=6,fine=True)


def spine(x0,x1,y,z,d,r):
    """Armoured supply lines with isolation collars and a bank of heat vents."""
    for j in range(3):
        u=y-d*j*.038
        h=z+j*.083
        conduit([(x0,u-d*.24,h),(x0+.14,u,h),(x1-.16,u,h),(x1,u-d*.24,h)],
                r,[metal,bronze,graphite][j],8,False)
    for i in range(6):
        t=x0+.16+(x1-x0-.32)*i/5
        rod((t,y+d*.009,z-.037),(t,y-d*.082,z+.202),r*1.35,graphite,n=6,fine=True)
    for i in range(17):
        t=x0+.14+(x1-x0-.34)*i/16
        rod((t,y-d*.042,z+.173),(t-.064,y-d*.17,z+.337),.028,black,n=6,fine=True)


def fin(x,y,z,height,rake,d,m):
    foil([(abs(y),x,z,.72,.098),(abs(y)+.09,x-.09,z+.18*height,.65,.084),
          (abs(y)+.32,x-rake,z+.91*height,.29,.05),(abs(y)+.34,x-rake-.03,z+height,.25,.032)],d,[graphite,m,stripe])
    rod((x-rake-.23,d*(abs(y)+.34),z+height),(x-rake+.07,d*(abs(y)+.34),z+height),.023,metal,n=8)


def pylon(d,x,y,z,r,root,tip=0,rise=0):
    mid=(x+root)/2
    rows=[(.23,root,0,1.39,.27),(.55*y,mid+.1,z*.47,.98,.22),(.89*y,x+.11,z,.67,.17),
          (y,x,z,.53,.12)]
    if tip:
        rows.extend([(y+.72*tip,x-.56,z+rise*.44,.38,.078),(y+.93*tip,x-.87,z+rise*.79,.25,.04),
                     (y+tip,x-.91,z+rise,.2,.025)])
        rod((x-1.16,d*(y+tip),z+rise),(x-.78,d*(y+tip),z+rise),.048,graphite,.024)
        rod((x-.8,d*(y+tip),z+rise),(x-.67,d*(y+tip),z+rise),.028,ruby if d<0 else green,.018)
    foil(rows,d,[paint,paint,graphite]+([paint,stripe,ceramic] if tip else []))
    # Load-bearing rear spar and a thinner coolant return.
    for j in range(2):
        delta=j*.13
        conduit([(root-.73+delta,d*.29,-.09),(mid-.45+delta,d*y*.55,z*.52-.19),
                 (x-.22+delta,d*y*.92,z-.09)],.088 if j==0 else .046,metal if j==0 else bronze,10,False)
    attach('Thruster',x,d*y,z,r)



def plate_skin(k, rows, exponent, base):
    """Conformal access doors, overlapping ceramic fairings, recessed systems and redocking gear.
    Develop the skin over the varying cross sections, including its upward/downward bow offset.
    """
    def at(x,t,d,offset):
        for a,b in zip(rows,rows[1:]):
            if a[0]-.0001<=x<=b[0]+.0001:
                f=(x-a[0])/(b[0]-a[0])
                w=a[1]*(1-f)+b[1]*f
                h=a[2]*(1-f)+b[2]*f
                z=(a[3] if len(a)>3 else 0)*(1-f)+(b[3] if len(b)>3 else 0)*f
                return (x,d*(w+offset)*signed(cos(t),exponent),z+(h+offset)*signed(sin(t),exponent))
        raise ValueError(x)
    def panel(a,b,l,h,d,m,raise_by=.053):
        delta=min(.027,(b-a)*.18)
        stations=sorted(set([a,a+delta,b-delta,b]+[row[0] for row in rows if a+delta<row[0]<b-delta]))
        loops=[]
        for x in stations:
            bevel=.024 if x==a or x==b else 0
            radius=raise_by-bevel
            high,low=h-.5*bevel,l+.5*bevel
            ring=[(low,-.022),(low,radius-.014),(low+.013,radius)]
            ring.extend((low+(high-low)*j/5,radius) for j in range(1,5))
            ring.extend([(high-.013,radius),(high,radius-.014),(high,-.022)])
            loops.append([at(x,t,d,r) for t,r in ring])
        # Recessed root, rounded return at the rim.
        shell(loops,m)
    start=rows[1][0]
    end=rows[-2][0]
    if k==3:
        end=2.386
    span=end-start
    scale=min(.96,span/4.15)
    # Panel breaks align with the docking, flight and propulsion sections. Different course lengths
    # prevent the hull reading as a single ribbed tube.
    for d in sides:
        for course,(lo,hi,xs) in enumerate([
            (.47,1.14,[0,.11,.36,.49,.77,.91,1]),
            (-.31,.166,[0,.23,.45,.67,.83,1]),
            (-.99,-.42,[0,.08,.32,.61,.72,.91,1]),
            (-1.48,-1.07,[0,.26,.46,.78,1])]):
            for j,(a,b) in enumerate(zip(xs,xs[1:])):
                x0=start+a*span+.013
                x1=start+b*span-.016
                if course==1 and j in (1,3):
                    continue
                color=base
                if j==0 or (course==3 and j%2==0):
                    color=metal
                elif course==2:
                    color=graphite if j in (1,4) else metal
                elif course==0 and j==3:
                    color=ceramic if base==paint else metal
                elif course==1 and j==2 and k in (1,4,6,7,9):
                    color=stripe
                panel(x0,x1,lo,hi,d,color,.065 if course!=1 else .038)
        # Exposed service galleries on each flank with armored end stops, louvers and recessed pipes.
        for left,right in [(.06,.41),(.46,.703),(.74,.928)]:
            a=start+left*span
            b=start+right*span
            panel(a,b,.193,.424,d,black,.051)
            for i in range(2):
                t=.245+.105*i
                path=[at(a+(b-a)*j/10,t,d,.059) for j in range(11)]
                conduit(path,.017 if i else .022,bronze if i==1 else metal)
            for i in range(7):
                t=a+.047+i*(b-a-.12)/8
                rod(at(t,.188,d,.071),at(t+.027,.43,d,.073),.016,graphite,n=6,fine=True)
        # Ventral access panels and the two structural landing skids.
        leg=at(start+.36*span,-1.026,d,.028)
        foot=at(start+.59*span,-1.084,d,.043)
        rod(leg,foot,.054,black,.062)
        rod(leg,at(start+.44*span,-1.02,d,.061),.066,metal,.051)
        # Multi-aperture attitude control cluster near the bow.
        x=start+span*.907
        px,py,pz=at(x,-.145,d,.063)
        pod([(px+dx,w*scale,h*scale,pz,py-d*.063) for dx,w,h in [(-.22*scale,.046,.062),
             (-.12*scale,.159,.094),(.09*scale,.14,.089),(.16*scale,.043,.042)]],
            [metal,graphite,metal],.62,16)
        for q in range(3):
            t=px+(q-1)*.064*scale
            rim((t,py,pz),(t,py+d*.131*scale,pz),.034*scale,metal,14,True)
            rod((t,py+d*.128*scale,pz),(t,py+d*.137*scale,pz),.022*scale,black,n=12,fine=True)
        # Glazed strips of protected navigation optics. Recesses are aligned with the local hull curvature.
        for j in range(6):
            x=start+span*(.77+.017*j)
            panel(x,x+span*.012,.59,.685,d,glass if j%3 else warm,.089)
        if k not in (12,13,15,16):
            # Three radically different secondary hull packages share the same root.
            x=start+span*.49
            p=at(x,.918,d,.023)
            attach('Outrigger',*p,(scale,scale*d,scale))
        # Antenna forest near the quarterdeck, separate from the weapon rails.
        x=start+.22*span
        p=at(x,1.19,d,.038)
        for j in range(2):
            a=(p[0]+j*.093,p[1],p[2]-.053)
            b=(a[0]-.088,a[1]+d*.034,a[2]+(.154+.131*j)*scale)
            rod(a,b,.016,chrome,.006,8,True)
    # Service sockets, split heat sinks and the grappling ring on exposed thrust bulkheads.
    x,w,h=rows[0][:3]
    r=min(w,h)
    if k in (1,5,6,7,8,9,11,12,13,15,16):
        for a,b,s,m in [(.034,-.059,.697,graphite),(-.06,-.09,.604,metal),(-.09,-.098,.482,black),
                        (-.099,-.117,.412,bronze),(-.118,-.121,.358,graphite)]:
            rim((x+a,0,0),(x+b,0,0),s*r,m,28)
        for i in range(12):
            a=tau*i/12
            y,z=.528*r*cos(a),.528*r*sin(a)
            rod((x-.087,y,z),(x-.111,y,z),r*.041,black,n=6,fine=True)
        for d in sides:
            for j in range(6):
                z=(j-2.5)*h*.189
                rod((x-.047,d*w*.51,z),(x-.057,d*w*.82,z),.035,black,n=8)
                rod((x-.076,d*w*.51,z),(x-.083,d*w*.82,z),.011,metal,n=6,fine=True)
    # The recessed docking port is coaxial with the forebody.
    last=rows[-1]
    x,y,z=last[0],0,(last[3] if len(last)>3 else 0)
    size=min(last[1],last[2])
    if size>.069:
        for a,b,r,m in [(-.03,.014,.94,metal),(.014,.028,.77,black),(.026,.039,.62,graphite),(.038,.05,.32,glass)]:
            rim((x+a,y,z),(x+b,y,z),size*r,m,20)


def outrigger(v):
    # A heat sink on a ram, a split stabilizer, or a conformal sensor fairing.
    pod([(-.81,.069,.065),(-.64,.147,.112),(.36,.12,.104),(.6,.047,.065)], [metal,graphite,metal])
    if v==0:
        for j in range(10):
            x=-.59+.082*j
            rod((x,.028,.052),(x-.084,.165,.18),.026,metal,n=6)
        rod((-.714,.188,.176),(.142,.188,.176),.031,bronze)
        capsule((-.512,.13,.017),(.49,.13,.017),.072,paint)
    elif v==1:
        foil([(.023,-.12,0,.509,.095),(.234,-.23,.12,.438,.093),(.969,-.966,.42,.228,.038),
              (1.066,-1.12,.51,.14,.025)],1,[graphite,metal,stripe])
        rod((-1.46,1.066,.51),(-.808,1.066,.51),.049,metal,.017)
        rod((-.26,.09,.017),(-1.24,.995,.454),.035,black)
    else:
        capsule((-.86,.107,.086),(.493,.107,.086),.155,metal)
        for j in [-.53,-.43,.161]:
            rim((j,.107,.086),(j+.056,.107,.086),.17,graphite)
        rod((.389,.13,.077),(.866,.16,.091),.091,paint,.027)
        rod((.852,.16,.091),(1.026,.16,.091),.025,chrome,.009)
    export('Outrigger%d'%v)


for v in range(3):
    outrigger(v)



def hull(k):
    # Individual longitudinal sections control the waist, cross section, sheer and bow of each class.
    rows={
        0:[(-1.65,.54,.52),(-1.24,.87,.89),(-.44,1.01,.94),(.42,.96,.83),(.93,.81,.68,-.04),
           (1.47,.55,.48,-.15),(1.72,.21,.21,-.21),(1.76,.075,.081,-.23)],
        1:[(-2.48,.43,.36),(-2.22,.61,.5),(-1.36,.62,.57),(-.41,.54,.48),(.7,.64,.59),
           (1.36,.69,.56),(1.84,.64,.48,-.04),(2.29,.43,.33,-.09),(2.64,.22,.17,-.16),(2.7,.136,.11,-.17)],
        2:[(-2.36,.35,.46),(-2.11,.78,.85),(-1.65,.95,1.01),(-.96,.99,1.04),(-.28,.8,.78),(.29,.54,.49),
           (1.32,.63,.49),(1.91,.74,.55),(2.36,.67,.48),(2.81,.39,.29),(2.94,.13,.12)],
        3:[(-2.49,.55,.37),(-2,.67,.58),(-1.47,.64,.61),(-.23,.51,.45),(.92,.47,.42),
           (1.85,.35,.32),(2.38,.22,.205),(3.87,.065,.067),(4.16,.018,.018)],
        4:[(-2.71,.63,.69),(-2.31,1.16,1.05),(-1.43,1.33,1.15),(-.19,1.31,1.09),(.88,1.19,.87),
           (1.75,1.06,.84),(2.27,.86,.78),(2.63,.57,.57),(2.77,.19,.27)],
        5:[(-2.78,.73,.45),(-2.42,1.37,.75),(-1.77,1.61,.81),(.91,1.64,.77),(1.56,1.47,.67),
           (2.14,1.04,.58),(2.68,.75,.54),(2.98,.47,.31),(3.08,.18,.19)],
        6:[(-2.95,.96,.5),(-2.57,1.24,.72),(-1.8,1.13,.69),(-.54,.49,.39),(.31,.45,.35),
           (1.37,.74,.51),(2.26,.69,.43,-.11),(3.25,.29,.18,-.29),(3.57,.08,.08,-.32)],
        7:[(-2.8,.46,.42),(-2.51,.78,.77),(-.61,.8,.73),(.87,.64,.51),(1.49,.71,.59,.04),
           (2.05,.86,.69,.1),(2.76,.65,.46,.15),(3.13,.22,.25,.18)],
        8:[(-3.1,1.04,.91),(-2.86,1.22,1.04),(-2.33,1.23,1.05),(-1.94,.82,.78),(1.74,.82,.78),
           (2.22,1.33,.91),(2.91,1.37,.87),(3.41,1.16,.69),(3.69,.89,.62),(3.77,.82,.48)],
        9:[(-2.96,.85,.39),(-2.56,1.31,.69),(-1.71,1.64,.88),(-.62,1.25,.69),(.28,.73,.54),
           (.86,.84,.61),(1.57,1.02,.63),(2.19,.98,.52,-.04),(3.31,.42,.26,-.24),(3.77,.086,.087,-.31)],
        11:[(-3.45,.092,.074),(-2.99,.24,.26),(-.83,.32,.3),(.12,.49,.4),(.96,.62,.56),
            (1.8,.56,.48),(2.26,.28,.24),(2.33,.12,.13)],
        12:[(-2.49,.14,.22),(-1.85,.66,.75),(-.9,.73,.89),(.33,.54,.47),(.9,.38,.28),
            (1.51,.96,.49),(2.05,.78,.36),(2.48,.2,.2)],
        13:[(-2.64,.61,.38),(-2.44,1.16,.65),(-1.45,1.67,.93),(.29,1.8,1),(1.52,1.61,.88),
            (2.51,1.16,.61),(2.88,.64,.36),(3,.18,.13)],
        15:[(-2.75,.59,.48),(-2.36,.82,.66),(-1.64,.84,.67),(1.29,.84,.67),(1.79,.77,.62),
            (2.32,.63,.52),(2.79,.32,.34),(2.92,.1,.15)],
        16:[(-2.34,.48,.42),(-1.88,1.12,.71),(-.85,1.39,.69),(.41,1.28,.51),(1.69,.95,.46),
            (2.46,.54,.32),(2.69,.26,.17)]
    }[k]
    base=jade if k==12 else graphite if k in (6,9,13,16) else paint
    mats=[base]*(len(rows)-1)
    mats[0]=metal
    mats[-1]=graphite
    if k in (1,3,4,6,7,9,11,12):
        mats[1]=graphite
    exponent=.44 if k in (5,8,15) else .94 if k in (0,2,4,12,13) else .68
    pod(rows,[graphite if m==base else m for m in mats],exponent,40)
    plate_skin(k,rows,exponent,base)
    # Bridge scale falls as the hull grows. An access hatch is always human scale.
    bridge={
        0:(.69,.59,.91),1:(1.48,.437,.74),2:(2.03,.39,.68),3:(.69,.36,.57),
        4:(1.96,.64,.61),5:(2.26,.52,.53),6:(1.48,.38,.52),7:(2.02,.66,.55),
        8:(2.86,.775,.435),9:(1.71,.52,.412),11:(1.28,.408,.62),13:(1.41,.72,.535),
        16:(1.16,.41,.434)
    }.get(k)
    if bridge:
        x,z,r=bridge
        attach('Bridge',x,0,z,r)
    # Aft mounting beams, wing planforms, nacelle positions, and mechanical sculpture.
    for d in sides:
        if k==0: # Flea, a single pressure cell with saddle tanks and a central tug motor.
            capsule((-1.63,d*.86,-.12),(.91,d*.86,-.12),.344,metal)
            for x in [-1.07,-.85,.24]:
                rim((x,d*.86,-.12),(x+.075,d*.86,-.12),.365,stripe if x<-.9 else graphite)
            airlock(.19,d*.954,.22,.222,d)
            rod((-.5,d*.92,-.31),(-1.15,d*1.34,-.79),.12,graphite,.058)
            capsule((-1.49,d*1.34,-.79),(-.63,d*1.34,-.79),.094,metal)
        if k==1: # Gnat, stub booms on a narrow service keel.
            pylon(d,-1.64,1.34,.09,.456,-.51,.52,.36)
            fin(-1.52,.44,.36,.721,.52,d,paint)
            capsule((-1.54,d*.607,-.07),(.75,d*.612,-.09),.214,graphite)
            spine(-1.35,.58,d*.782,-.08,d,.031)
            airlock(1.03,d*.656,-.08,.18,d)
            rod((1.73,d*.46,-.17),(2.69,d*.44,-.16),.079,metal,.04)
        if k==2: # Firefly, luminous reactor jacket and forward flight deck.
            pylon(d,-.92,1.55,-.18,.368,.01,1.02,.63)
            for j in range(8):
                x=-1.97+j*.18
                y=sqrt(max(0,1-((x+1.25)/1.5)**2))
                rod((x,d*y*.93,.17),(x+.103,d*y*.93,.17),.087,warm)
            spine(.12,1.62,d*.622,-.13,d,.029)
            airlock(1.99,d*.73,-.07,.172,d)
        if k==3: # Mosquito, needle bow and deep swept fins.
            pylon(d,-1.94,1.17,.126,.47,-.23,1.71,-.44)
            fin(-1.95,.45,.45,.83,.86,d,graphite)
            capsule((-.84,d*.496,.044),(2.32,d*.29,-.08),.131,metal)
            rod((1.48,d*.23,.06),(3.68,d*.151,.044),.058,graphite,.017)
            spine(-2.07,-.48,d*.65,-.16,d,.026)
        if k==4:
            pylon(d,-1.98,1.64,-.31,.56,-.31,.28,.42)
            for j in range(3):
                x=-1.65+j*.62
                rim((x,0,0),(x+.124,0,0),1.205,graphite,40)
            capsule((-1.84,d*1.22,.1),(1.19,d*1.05,.09),.404,stripe)
            airlock(1.58,d*1.051,-.07,.164,d)
            spine(-1.83,.92,d*1.196,.51,d,.031)
        if k==5: # Beetle, wide cargo cradle under a divided carapace.
            pylon(d,-2.34,1.59,.2,.481,-1.36)
            for j in range(3):
                hold(-1.38+j*1.245,d*1.41,-.245,1.19,.502,.548,paint if j else stripe)
            pod([(x,w,h,z,d*.813) for x,w,h,z in [(-2.07,.414,.23,.45),(-1.51,.801,.414,.55),
                (.53,.87,.434,.55),(1.36,.73,.31,.56),(2.02,.21,.16,.42)]],ceramic,.83)
            airlock(2.36,d*.912,0,.149,d)
        if k==6: # Hornet, twin stingers and a pinched central spine.
            pylon(d,-2.47,1.58,-.02,.572,-.72,1.62,.59)
            fin(-2.19,.83,.43,.93,.75,d,stripe)
            foil([(.32,1.15,.03,.82,.14),(1.19,1.91,.1,.45,.079),(1.36,2.88,.17,.31,.021)],d,[metal,stripe])
            rod((1.76,d*1.12,.07),(3.33,d*1.45,.2),.116,graphite,.023)
            spine(-1.18,.72,d*.55,-.18,d,.037)
        if k==7: # Grasshopper, articulated jump spars, tankage carried outboard.
            pylon(d,-1.86,2.29,-.42,.483,.39,.53,.39)
            conduit([(.63,d*.51,.17),(.26,d*1.68,.74),(-1.54,d*2.3,-.39)],.148,graphite,16,False)
            capsule((.15,d*1.67,.693),(.55,d*1.69,.708),.183,metal)
            capsule((-2.48,d*.86,0),(.86,d*.76,0),.294,metal)
            for x in [-1.8,-.58,.27]:
                rim((x,d*.82,0),(x+.12,d*.82,0),.339,stripe)
            airlock(1.82,d*.809,.1,.136,d)
        if k==8: # Termite, heavy lugs and a segmented train of six freight pallets.
            for s in sides:
                attach('Thruster',-2.96,d*.744,s*.51,.491)
            for j in range(3):
                hold(-1.389+j*1.36,d*1.125,.033,1.307,.63,.87,[metal,paint,stripe][j])
            for s in sides:
                rod((-2.65,d*.822,s*.84),(2.49,d*.822,s*.84),.091,graphite)
                rod((-2.37,d*.911,s*.84),(2.21,d*.911,s*.84),.039,bronze)
            airlock(2.56,d*1.352,.03,.116,d)
        if k==9: # Wasp, broad delta, layered cheeks, four independent propulsion units.
            pylon(d,-1.9,1.926,.016,.612,.24,1.066,-.52)
            attach('Thruster',-2.683,d*.47,-.05,.466)
            fin(-2.1,1.025,.444,1.04,.676,d,paint)
            pod([(x,w,h,z,d*y) for x,w,h,z,y in [(-2.48,.215,.34,.21,1.35),(-1.48,.56,.423,.34,1.24),
                 (.191,.48,.316,.219,1.14),(1.56,.326,.277,.06,.95),(3.25,.042,.079,-.31,.64)]],
                [metal,paint,paint,stripe])
            spine(.14,1.7,d*1.05,-.22,d,.022)


        if k==11: # Dragonfly, two pairs of slender conductive vanes.
            for j in sides:
                foil([(.25,.39+j*.49,.03,.47,.071),(1.17,.42+j*.86,.086,.608,.059),
                      (2.61,.36+j*1.13,.18,.446,.043),(3.46,.28+j*1.36,.47,.173,.018),
                      (3.51,.28+j*1.37,.48,.047,.011)],d,[metal,glass,jade,metal])
                for q in range(6):
                    t=.31+q*.484
                    rod((.31+j*(.47+.27*t),d*t,.068+.042*t),(.48+j*(.66+.27*t),d*(t+.45),.1+.06*t),
                        .022,chrome,.012,n=6,fine=True)
            attach('Thruster',-.73,d*.391,0,.274)
        if k==12:
            # Forward grasping blades and compound optics. No human canopy.
            capsule((1.36,d*.65,.21),(2.08,d*.61,.28),.312,glass)
            for j in range(4):
                x=-1.89+.623*j
                foil([(.41,x,.03,.56,.28),(1.21,x-.5,.45,.37,.16),(1.54,x-.91,.07,.089,.034)],d,[jade,bronze])
            conduit([(.06,d*.45,.1),(.81,d*1.51,.33),(1.67,d*1.87,.37)],.198,jade,20,False)
            pod([(x,w,h,z,d*y) for x,w,h,z,y in [(1.34,.14,.19,.29,1.75),(1.71,.268,.322,.38,1.85),
                 (2.76,.13,.212,.14,1.58),(3.26,.018,.023,-.29,.92)]],[graphite,jade,chrome])
            attach('Thruster',-1.856,d*.53,.04,.349)
        if k==13:
            # Scarab: thick overlapping armor, no shield field.
            for j in range(5):
                x=-1.81+j*.866
                y=1.46-.34*(j==4)
                foil([(.016,x,.852,.58,.239),(y*.58,x-.092,.765,.584,.241),
                     (y,x-.367,.353,.687,.293),(1.31*y,x-.677,-.134,.61,.146)],
                     d,[bronze if j==3 else paint,metal,graphite])
            attach('Thruster',-2.34,d*.724,-.17,.53)
        if k==15:
            spine(-1.86,1.34,d*.849,-.19,d,.024)
            for j in range(9):
                t=-2.03+j*.397
                rod((t,d*.581,-.514),(t,d*.581,.49),.065,metal)
        if k==16:
            pylon(d,-1.73,1.416,-.16,.426,.09)
            for j in range(4):
                x=-1.26+j*.588
                foil([(.771,x,0,.49,.213),(1.46,x+.091,-.13,.359,.18),(1.96,x-.361,-.54,.139,.041)],d,[metal,red])
            conduit([(.76,d*.93,-.09),(1.597,d*1.97,-.18),(2.37,d*1.87,-.23)],.196,metal,16,False)
            for s in sides:
                pod([(x,w,h,z,d*y) for x,w,h,z,y in [(2.1,.19,.23,-.22,1.94),(2.58,.196,.27,-.25,1.83+s*.21),
                     (3.24,.137,.13,-.19,1.62+s*.27),(3.67,.018,.032,-.05,1.37+s*.104)]],[graphite,red,metal])
    if k in (0,1,2,3,4,6,7,11):
        x,r={0:(-1.53,.64),1:(-2.27,.405),2:(-2.15,.623),3:(-2.31,.477),
             4:(-2.5,.631),6:(-2.69,.57),7:(-2.51,.565),11:(-3.04,.226)}[k]
        attach('Thruster',x,0,0,r)
    if k==16:
        def tail(t):
            return (-1.97-1.096*sin(t)+.68*t,0,.35+1.07*(1-cos(t))-.053*t)
        for i in range(12):
            a=i*.296
            turn(tail(a),tail(a+.31),[(0,.318-i*.012),(.74,.308-i*.012),(.87,.284-i*.012),(1,.261-i*.012)],
                 [metal,red,graphite],20)
        a,b=tail(3.56),(2.02,0,1.38)
        rod(a,b,.224,graphite,.023,24)
        rim(a,tail(3.88),.254,red)
    if k==15:
        return # The custom assembler derives every socket from the live design.
    # Per-class service deck. Sample the actual envelope where the saddle meets the skin.
    def deck(x,sign):
        for a,b in zip(rows,rows[1:]):
            if a[0]<=x<=b[0]:
                def height(r):
                    return sign*r[2]+(r[3] if len(r)>3 else 0)
                return height(a)+(height(b)-height(a))*(x-a[0])/(b[0]-a[0])
        return 0
    r=[.79,.69,.64,.635,.586,.52,.543,.531,.493,.502,0,.524,.539,.515,0,0,.49][k]
    if k not in (12,13,16):
        t=-1.53 if k!=0 else -.73
        attach('Radiator',t,0,deck(t,1)-.039,r)
    # Empty pads remain capped. The artist can place nonstandard hardpoints on other parts.
    nw,ns,ng=[(0,0,0),(1,0,1),(1,1,1),(2,1,1),(1,2,2),(0,1,1),(3,2,1),(2,2,3),
              (1,3,2),(3,2,2),(),(2,3,2),(3,1,3),(2,0,0),(),(),(2,2,2)][k]
    for i in range(nw):
        x=1.51 if k not in (3,11) else 1.05
        y=0 if nw==1 or i==2 else (1-2*i)*r*.516
        if i==2:
            x+=.283
        z=deck(x,-1)-(.176 if i==2 else -.064 if y else 0)
        if k==9:
            z-=.11
        rod((x,y,z+.23),(x,y,z-.062),r*.31,graphite,r*.342,18)
        attach('Weapon',x,y,z-.044,(r,r,-r))
    for i in range(ns):
        x=-.79+i*r*.93
        if k==11:
            x-=.17
        z=deck(x,1)+(.09 if k==5 else 0)
        rim((x,0,z-.158),(x,0,z+.043),r*.402,metal)
        attach('Shield',x,0,z+.023,r)
    for i in range(ng):
        x=-1.72+i*r*1.33
        z=deck(x,-1)
        rim((x,0,z+.16),(x,0,z-.033),r*.376,graphite)
        attach('Gadget',x,0,z-.026,(r,r,-r))
    # Recessed ventral keel, marker lights, flush observation windows, docking collar.
    for d in sides:
        for j in range(5):
            x=rows[-4][0]+j*.117*r
            y=rows[-4][1]-.008
            rod((x,d*(y-.03),.08),(x+.04*r,d*(y+.02),.08),r*.039,warm if j%3 else glass,n=8,fine=True)


def monster():
    pod([(-1.259,.162,.217),(-.961,.83,.89),(-.436,1.131,1.14),(.28,1.316,1.28),
         (1.28,1.27,1.13),(2.06,1.09,.95),(2.58,.78,.71),(2.78,.114,.124)],skin,1.,44)
    for i in range(24):
        angle=tau*i/24
        path=[]
        for j in range(30):
            u=j/29
            a=angle+.46*sin(4*u+i*.72)
            r=.7+.53*sin(u*3.42+i*.736)*u+.372*u
            radius=.147*(1-u)**.82+.019
            x=-.38-u*(3.11+.62*sin(i*11.3))
            path.append([(x,cos(a)*r+radius*cos(tau*q/12),sin(a)*r+radius*sin(tau*q/12)) for q in range(12)])
        shell(path,skin if i%3 else jade)
        for j in range(8):
            a=angle+.24*sin(.43*j)
            p=(j*.258+.094,cos(a)*(1.24-.018*j),sin(a)*(1.22-.024*j))
            r=.128+.03*sin(j*.48+3.3*i)
            capsule(p,(p[0]+.64,p[1]*.82,p[2]*.84),r,skin,12)
    for d in sides:
        for j in range(4):
            x=1.36+j*.223
            y=d*(1.25-j*.077)
            z=-.18+.125*j
            capsule((x,y*.93,z),(x+.299,y,z+.08),.128,black)
            capsule((x+.022,y,z),(x+.176,y*1.064,z+.053),.051,eye)
        for j in range(6):
            a=.36*j
            conduit([(1.61,d*1.088,.21-a*.38),(2.27,d*.962,.03-a*.48),(2.856,d*.448,-.133-a*.314)],.05,skin,12,False)


def bottle():
    turn((0,0,0),(1,0,0),[(-2,.71),(-1.95,.86),(-1.79,.91),(.47,.91),(.76,.871),(.96,.74),
         (1.17,.46),(1.34,.331),(1.53,.31),(2.14,.31),(2.2,.371),(2.36,.371),(2.416,.318)],jade,56)
    rim((-1.37,0,0),(.189,0,0),.919,ceramic,48)
    rim((2.29,0,0),(2.59,0,0),.39,bronze,48)
    for x in [-1.28,-1.21,.04]:
        rod((x,0,0),(x+.036,0,0),.922,stripe,n=48)


# Custom shipbuilding components. Roots are below the pressure skin to tolerate changes of section.
rim((0,0,-.18),(0,0,.019),.377,graphite)
rim((0,0,.015),(0,0,.041),.328,metal)
rim((0,0,.04),(0,0,.052),.254,black)
rim((0,0,.052),(0,0,.063),.187,graphite)
for j in range(6):
    a=tau*j/6
    rod((.27*cos(a),.27*sin(a),.033),(.27*cos(a),.27*sin(a),.052),.016,bronze,n=6)
export('Socket')
foil([(0,0,.01,1.39,.202),(.42,-.071,.048,1.17,.142),(1.28,-.89,.21,.77,.094),
      (2.16,-1.94,.39,.32,.044),(2.46,-2.18,.57,.162,.024)],1,[metal,paint,graphite,stripe])
conduit([(-.91,0,.106),(-1.51,1.28,.26),(-2.24,2.13,.394)],.039,metal,8,False)
for i in range(8):
    x,y=-.71-i*.089,.38+i*.11
    rod((x,y,.191),(x+.39,y+.023,.18+i*.012),.014,graphite,n=6,fine=True)
rod((-2.4,2.46,.57),(-2.08,2.46,.57),.042,graphite,.018)
rod((-2.11,2.46,.57),(-2.034,2.46,.57),.021,warm)
export('Strake')
pod([(-.91,.12,.11),(-.68,.29,.231),(.59,.29,.231),(.79,.226,.164),(.89,.168,.089)],
    [metal,ceramic,graphite,metal],.69,24)
for d in sides:
    for i in range(6):
        x=-.555+.183*i
        rim((x,d*.241,.091),(x,d*.308,.091),.057,metal,12)
        rod((x,d*.307,.091),(x,d*.313,.091),.041,glass if i%3 else warm,n=12)
    rod((-.53,d*.21,.162),(.47,d*.21,.162),.022,metal)
export('Habitat')
hold(0,0,0,1.3,.5,.5,stripe)
export('Freight')
capsule((-1,0,0),(1,0,0),.395,metal)
for x in [-.53,.48]:
    rim((x,0,0),(x+.091,0,0),.423,graphite)
export('Reservoir')
pod([(-1,.18,.11),(-.79,.46,.214),(.61,.46,.24),(.99,.17,.088)],[metal,paint,graphite])
export('Plating')
for k in range(17):
    if k==10:
        monster()
    elif k==14:
        bottle()
    else:
        hull(k)
    export('Hull%02d'%k)
(root/'build/flight-check').mkdir(exist_ok=True,parents=True)
bpy.ops.wm.save_as_mainfile(filepath=str(root/'build/flight-check/Fleet.blend'))
