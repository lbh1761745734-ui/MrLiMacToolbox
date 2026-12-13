import bpy as B, bmesh, math, sys, os, time
from math import *
from mathutils import Vector as V
from pathlib import Path
S=B.context.scene
B.ops.wm.read_factory_settings(use_empty=True)
S=B.context.scene
S.render.engine='CYCLES'
S.cycles.device='CPU'
S.cycles.samples=int(os.getenv("SAMPLES","5"))
S.cycles.use_denoising=True
S.cycles.max_bounces=2
S.cycles.diffuse_bounces=1
S.cycles.glossy_bounces=2
S.cycles.use_adaptive_sampling=False
S.render.use_persistent_data=True
S.render.resolution_x=S.render.resolution_y=int(os.getenv('SIZE','448'))
S.render.resolution_percentage=100
S.render.image_settings.file_format='PNG'
S.render.image_settings.color_mode='RGBA'
S.render.image_settings.compression=30
S.render.film_transparent=True
S.render.use_stamp_filename=False
S.view_settings.view_transform='AgX'
S.view_settings.look='AgX - Medium High Contrast'
S.view_settings.exposure=0.12
S.world=B.data.worlds.new("Studio")
S.world.color=(.35,.365,.38)
C=S.collection.objects
B.ops.object.empty_add(type="PLAIN_AXES")
base=B.context.object
def mat(name,h,met=.5,rough=.23,coat=.18,emit=0):
 m=B.data.materials.new(name);m.use_nodes=True
 p=m.node_tree.nodes['Principled BSDF'].inputs
 c=tuple((int(h[i:i+2],16)/255.)**2.2 for i in (0,2,4))+(1,)
 p['Base Color'].default_value=c
 p['Metallic'].default_value=met;p['Roughness'].default_value=rough;p['Coat Weight'].default_value=coat
 p['Coat Roughness'].default_value=.17
 if emit:p['Emission Color'].default_value=c;p['Emission Strength'].default_value=emit
 if met>.31 and name not in ('Pupil','Black','Aluminium','Iris'):
  nn=m.node_tree.nodes;lk=m.node_tree.links
  noise=nn.new("ShaderNodeTexNoise");noise.inputs['Scale'].default_value=170;noise.inputs['Detail'].default_value=2.0
  vec=nn.new('ShaderNodeTexCoord')
  lk.new(vec.outputs['Object'],noise.inputs['Vector'])
  ramp=nn.new('ShaderNodeValToRGB')
  ramp.color_ramp.elements[0].position=.28;ramp.color_ramp.elements[0].color=(.13,.13,.13,1)
  ramp.color_ramp.elements[1].position=.73;ramp.color_ramp.elements[1].color=(.53,.53,.53,1)
  lk.new(noise.outputs['Fac'],ramp.inputs['Fac']);lk.new(ramp.outputs[0],p['Roughness'])
  bump=nn.new("ShaderNodeBump");bump.inputs['Strength'].default_value=.26;bump.inputs['Distance'].default_value=.0006
  lk.new(noise.outputs['Fac'],bump.inputs['Height']);lk.new(bump.outputs['Normal'],p['Normal'])
 return m
teal=mat("Atlantic enamel","0e5158",.52,.23,.249)
dark=mat("Edge shadow","092428",.48,.32)
brass=mat("Sunlit brass","df9b45",.86,.24)
gold=mat("Gold fillet","ffca72",.85,.22)
ochre=mat("Patina","88511e",.8,.3)
brown=mat("Burnished bronze","512813",.66,.32)
red=mat("Crimson","b11a0e",.48,.24,.38)
red2=mat("Lacquer","dd2c14",.53,.21,.41)
red3=mat("Crimson edge","6c1009",.51,.3)
cream=mat("Porcelain","ffe2a0",.29,.22,.29)
orange=mat("Copper","ed6410",.59,.24,.32)
yellow=mat("Iris","bc5406",.51,.31,.28,.1)
eye=mat("Pupil","120b09",.21,.25,.39)
black=mat("Black","151315",.39,.34)
silver=mat("Aluminium","b8adab",.72,.29)
highlight=mat("Light","fff5db",0,.23,.11,1.4)
X=V((1,0,0));Y=V((0,1,0));Z=V((0,0,1));N=-Y
def finish(o,m,smooth=True,b=0,n=None):
 o.parent=base
 if m:o.data.materials.append(m)
 if smooth:
  for p in o.data.polygons:p.use_smooth=True
 if n is not None:o.rotation_euler=V(n).to_track_quat('Z','Y').to_euler()
 if b>0:
  be=o.modifiers.new("Round","BEVEL");be.width=b;be.segments=3;be.harden_normals=True
  no=o.modifiers.new("Normals","WEIGHTED_NORMAL");no.keep_sharp=True
 return o
def mesh(v,f,m,s=True,b=0):
 d=B.data.meshes.new(m.name);d.from_pydata(v,[],f);d.update()
 bm=bmesh.new();bm.from_mesh(d);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(d);bm.free()
 o=B.data.objects.new(m.name,d);C.link(o)
 return finish(o,m,s,b)
def ball(p,r,m,n=None):
 B.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=25,location=p)
 o=B.context.object;o.scale=r if type(r)==tuple else (r,r,r)
 return finish(o,m,n=n)
def disc(p,n,r,t,m,b=0):
 B.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=t,location=p)
 return finish(B.context.object,m,False,b,n)
def tor(p,n,r,t,m):
 B.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=t,major_segments=64,minor_segments=10,location=p)
 return finish(B.context.object,m,n=n)
def line(pts,w,m,loop=False):
 d=B.data.curves.new(m.name,'CURVE');d.dimensions='3D';d.bevel_depth=w;d.bevel_resolution=2;d.use_fill_caps=True
 s=d.splines.new("POLY");s.points.add(len(pts)-1);s.points.foreach_set("co",[j for p in pts for j in (*p,1)]);s.use_cyclic_u=loop
 o=B.data.objects.new(m.name,d);C.link(o);return finish(o,m,False)
def cube(p,dim,m,b=0):
 B.ops.mesh.primitive_cube_add(size=1,location=p)
 o=B.context.object
 for v in o.data.vertices: v.co=V([a*b for a,b in zip(v.co,dim)])
 return finish(o,m,False,b)
def loft(rings,m,cap=True,s=True,b=0):
 n=len(rings[0]);v=sum(rings,[]);f=[]
 for j in range(len(rings)-1):
  for i in range(n):
   a=j*n+i;d=j*n+(i+1)%n;f.append((a,d,d+n,a+n))
 if cap:f.extend([tuple(range(n-1,-1,-1)),tuple(range(len(v)-n,len(v)))])
 return mesh(v,f,m,s,b)
def circ(p,rx,ry,k=80):
 return [V(p)+X*rx*sin(i*tau/k)-Y*ry*cos(i*tau/k) for i in range(k)]
def lat(prof,m):
 return loft([circ((0,0,z),r,r*.835) for z,r in prof],m)
def bolt(p,n,r):
 p=V(p);n=V(n).normalized()
 disc(p,n,r,.03,brown,.006)
 disc(p+n*.016,n,r*.85,.03,brass,.009)
 a=n.cross(Z+X*.46).normalized()*r*.63
 line([p+n*.033-a,p+n*.033+a],r*.131,brown)
def gear(p,n,r,num,m):
 p=V(p);u=V(n).cross(Z).normalized();w=.026
 rings=[]
 for off in [-w,w]:
  pts=[]
  for i in range(num*4):
   a=tau*i/(num*4);q=r*(1 if i%4 in(1,2) else .855)
   pts.append(p+n*off+q*(u*cos(a)+Z*sin(a)))
  rings.append(pts)
 loft(rings,m,True,False,.005)
 disc(p+n*.028,n,r*.69,.009,black)
 for a in range(5):
  d=(u*cos(a*tau/5)+Z*sin(a*tau/5))*r
  line((p+n*.034,p+n*.034+d*.74),r*.075,m)
 disc(p+n*.036,n,r*.195,.043,gold,.008)
 bolt(p+n*.052,n,r*.136)
def rounded(z,w,h,r,m=None):
 return [(sx*(w/2-r)+r*cos(a),sy*(h/2-r)+r*sin(a),z) for j,(sx,sy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]) for a in [(j+i/12)*pi/2 for i in range(13)]]
# notebook
for z,t,m in [(.072,.12,silver),(.132,.022,black),(.18,.073,silver)]:
 loft([rounded(i,3.84,2.64,.196) for i in [z-t/2,z+t/2]],m,True,False,min(.024,t*.29))
for i in range(3):
 cube((-1.92,.8-i*.27,.079),(.017,.14,.05),black,.012)
cube((0,1.314,.126),(3.25,.037,.08),dark,.018)
cube((0,-1.318,.117),(.52,.016,.055),black,.018)
# feet
for s in (-1,1):
 x=s*.575
 cube((x,-.068,.313),(.46,.61,.18),orange,.081)
 for j in [-1,1]:
  k=x+j*.155
  line([(k,-.16,.33),(k,-.377,.33),(k,-.444,.31),(k,-.49,.261)],.067,orange)
  ball((k,-.49,.265),(.067,.073,.054),orange)
  bolt((x+j*.232,-.16,.323),X*j,.046)
 cube((x,0,.49),(.242,.228,.286),orange,.04)
 disc((x,0,.576),Z,.175,.102,brass,.021)
lat([(.59,.59),(.603,.85),(.64,.98),(.694,1.057),(.78,1.12),(.973,1.194),(1.21,1.235),(1.53,1.245),(1.785,1.21),(2.036,1.14),(2.234,1.04),(2.295,.977)],teal)
for z,r in [(.72,1.089),(.695,1.068),(2.21,1.066)]:
 line(circ((0,0,z),r,r*.835),.012,brass,True)
for i in range(12):
 a=(i+.5)*tau/12
 bolt((1.126*sin(a),-.94*cos(a),.808),(sin(a),-cos(a),-.34),.047)
for j in [-1,1]:
 n=Y*j;p=n*1.018+Z*1.495
 disc(p-n*.101,n,.518,.172,brown,.031);disc(p-n*.039,n,.502,.103,brass,.012)
 tor(p+n*.018,n,.493,.014,gold)
 disc(p+n*.012,n,.402,.027,black)
 tor(p+n*.027,n,.415,.015,ochre)
 for i in range(6):
  a=tau*i/6
  bolt(p+n*.016+X*.451*sin(a)+Z*.451*cos(a),n,.032)
 if j<0:
  gear(p+X*(-.123)+Z*.097+n*.059,n,.256,26,brass)
  gear(p+X*.242-Z*.014+n*.059,n,.139,15,gold)
  gear(p+X*.037-Z*.241+n*.059,n,.137,14,ochre)
 else:
  for i in range(-2,3):
   w=sqrt(.335**2-(i*.112)**2)
   cube((0,1.068,1.495+i*.112),(2*w,.048,.057),brass,.019)
 for s in (-1,1):
  for k in range(3):
   pts=[]
   for i in range(27):
    ab=i/26;z=1.376+k*.116+.101*ab**1.7
    rad=1.245+(z-1.53)*(.03125 if z<1.53 else -.1372549)
    x=s*(.568+(.28+.031*k)*ab)
    pts.append((x,j*sqrt((rad+.008)**2-x*x)*.835,z))
   line(pts,.0118,brass)
# folded wings
for s in [-1,1]:
 for layer,(width,z0,z1,of,shift,m) in enumerate([(.683,.754,2.168,.0,.139,red3),(.621,.82,2.176,.061,.16,red),(.565,1.155,2.213,.127,.18,red2),(.552,1.56,2.237,.176,.222,red)]):
  rings=[]
  for i in range(27):
   t=(i+.002)/26.005;v=(sin(pi*t))**.57*(.617+.62*t)
   rings.append([(s*(1.118+of+.122*sin(pi*t)-.194*t*t+.153*v*cos(a)-.173*v*v*sin(a)**2),shift*(1-t)-.12*t+width*v*sin(a),z0+(z1-z0)*t+.068*v*sin(a)) for a in [tau*k/44 for k in range(44)]])
  loft(rings,m)
 bolt((s*1.34,-.364,1.988),(s,-.61,.18),.068)
# Clockwork key
for x,r,l,m in [(-1.38,.255,.137,brass),(-1.47,.21,.055,ochre),(-1.62,.097,.34,brass),(-1.803,.133,.113,gold)]:
 disc((x,-.042,1.745),X,r,l,m,.016)
for z in [1.437,2.053]:
 tor((-1.924,-.042,z),Y,.239,.086,brass)
cube((-1.921,-.042,1.745),(.278,.15,.268),brass,.043)
# head and crown
prof=[(2.206,1.066),(2.228,1.152),(2.268,1.192),(2.37,1.214),(2.558,1.231),(2.827,1.211),(3.019,1.164),(3.209,1.082),(3.39,.96),(3.506,.836),(3.592,.676),(3.645,.509),(3.68,.248),(3.685,.061)]
lat(prof,teal)
line(circ((0,0,2.244),1.182,.984),.018,brass,True)
for s in [-1,1]:
 # pointed ears
 rings=[]
 for i in range(23):
  f=i/22
  rings.append(circ((s*(.815+.302*f),-.036-.1*f,3.341+.594*f),.331*(1-f)**.775+.017,.33*(1-f)**.8+.013,40))
 loft(rings,teal)
 line([r[6*s] for r in rings],.013,brass)
 line([r[0] for r in rings],.01,brass)
 bolt((s*.699,-.455,3.51),(s*.38,-.69,.65),.051)
 for j in (-1,1):
  line([(s*rx*.94,j*.835*rx*.342,z) for z,rx in prof[:10]],.011,brass)
  bolt((s*1.148,j*.363,2.466),(s,j*.444,0),.053)
 # eyes
 n=V((s*.398,-.914,.068)).normalized();u=V((.914,s*.398,0)).normalized()
 p=V((s*.536,-.927,2.885))
 disc(p-n*.129,n,.626,.269,brown,.033)
 disc(p-n*.099,n,.607,.261,cream,.059)
 disc(p+n*.043,n,.469,.156,ochre,.026)
 tor(p+n*.11,n,.438,.044,brass)
 tor(p+n*.137,n,.391,.019,gold)
 disc(p+n*.123,n,.376,.059,brown,.023)
 ball(p+n*.154,(.342,.342,.056),yellow,n)
 tor(p+n*.159,n,.325,.026,ochre)
 for a in [tau*i/60 for i in range(60)]:
  d=u*cos(a)+Z*sin(a)
  line((p+n*.211+d*.177,p+n*.18+d*(.291+.022*sin(a*23))),.0055,brass if int(a*60/tau)%3==0 else ochre)
 ball(p+n*.205,(.197,.197,.064),eye,n)
 ball(p+n*.272-u*.065+Z*.072,(.037,.034,.013),highlight,n)
 # brow crest
 def brow(u):
  v=abs(u)
  t=sin(v*pi/2)
  x=1.098*t
  y=-1.315+.678*t*t
  z=2.931+.502*(1-(1-t)**3.16)+.024*t
  return V((x,y,z))
 def rad(v):return .027+.107*(sin(pi*abs(v)))**.81
 rings=[]
 for i in range(72):
  v=i/71;v=.5-.5*cos(pi*v)
  p=brow(v);p.x*=s
  r=rad(v)
  rings.append([p+Z*(r*cos(a))+Y*(r*.825*sin(a)) for a in [k*tau/24 for k in range(24)]])
 loft(rings,cream)
 line([r[14] for r in rings],.009,brass)
# moulded hood
def vertex(u,t):
 p=brow(u);p.x*=1 if u>0 else -1
 p.z+=rad(u)*.69;p.y-=rad(u)*.81
 q=V((.582*sin(pi*u/2),-.049,3.666-.094*u*u))
 a=t*pi*.5
 bend=max(0,(1-t*2.18))**3
 z0=3.108+.38*(sin(pi*u/2)**2)
 z=q.z-(q.z-z0)*(1-sin(a))+(p.z-z0)*bend+.054*abs(u)**.6*sin(pi*t)**.58
 y0=-1.359+.706*sin(pi*u/2)**2
 y=q.y+(y0-q.y)*cos(a)+(p.y-y0)*bend
 return V((q.x+(p.x-q.x)*cos(a),y,z))
sections=[[vertex(i/73-1,j/53) for j in range(54)] for i in range(147)]
topV=sum(sections,[])
topF=[]
for i in range(146):
 for j in range(53):
  a=i*54+j;topF.append((a,a+1,a+55,a+54))
hood=mesh(topV,topF,teal)
shell=hood.modifiers.new("Raised enamel","SOLIDIFY");shell.thickness=.009
line([section[0] for section in sections],.011,brass)
line(sections[0],.011,brass);line(sections[-1],.011,brass)
# inlaid moon
crescent=[]
for i in range(72):
 a=1.382+4.638*i/71
 thickness=.051*(sin(pi*(i+.003)/71.006)**.9)
 row=[]
 for k in range(12):
  b=k*tau/12;r=.137+cos(b)*thickness
  pos=vertex((.01+r*cos(a))*.684,.397+.685*r*sin(a))
  normal=V((0.,-.509,.861))
  row.append(pos+normal*(.023+.008*sin(b)))
 crescent.append(row)
loft(crescent,gold)
for s in (-1,1):
 for u,t in [(.768,.54)]:
  p=vertex(u*s,t)
  bolt(p,V((s*.59,-.49,.651)),.041)
# beak
loft([circ((0,y,z),rx,ry,40) for z,y,rx,ry in [(2.357,-1.262,.016,.015),(2.495,-1.238,.089,.076),(2.614,-1.201,.155,.164),(2.676,-1.172,.129,.155),(2.738,-1.132,.065,.107),(2.743,-1.118,.025,.037)]],orange)
# photo stage
def lamp(p,power,color,size,sy):
 d=B.data.lights.new("Softbox","AREA");d.energy=power;d.shape="RECTANGLE";d.size=size;d.size_y=sy;d.color=color
 o=B.data.objects.new("Light",d);C.link(o);o.location=p;o.rotation_euler=(V((0,0,1.98))-V(p)).to_track_quat('-Z','Y').to_euler()
lamp((-4,-4.2,7.8),491,(1,.84,.655),4.1,3.1)
lamp((5,-3.3,5.9),412,(.77,.896,1),2.4,3.5)
lamp((2,3.8,5.5),850,(1,.76,.52),3.2,4.5)
lamp((-4.6,3.2,3.6),500,(.6,.78,1),1.5,4.5)
lamp((1,-5,.89),67,(1,.769,.543),3.2,1.05)
cam=B.data.cameras.new("Portrait");cam.type='ORTHO';cam.ortho_scale=4.86
o=B.data.objects.new("Camera",cam);C.link(o);S.camera=o
o.location=(0,-12,4.74);o.rotation_euler=(V((0,0,1.85))-o.location).to_track_quat('-Z','Y').to_euler()
if os.getenv("BLEND"):B.ops.wm.save_as_mainfile(filepath=str(Path.cwd()/'kinetic.blend'))
frames=[int(a) for a in os.getenv("FRAMES","0 12 30").split()]
target=Path(os.getenv("DEST","proof"));target.mkdir(exist_ok=True)
for i in frames:
 t=time.time()
 base.rotation_euler.z=radians(17)+i*tau/60
 S.render.filepath=str(target.resolve()/f'{i:02}.png')
 B.ops.render.render(write_still=True)
 print("Done",i,"seconds",time.time()-t,flush=True)
