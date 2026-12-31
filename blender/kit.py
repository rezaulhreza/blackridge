"""Shared bpy helpers: hard-surface primitives, procedural worn materials, Cycles atlas bake, GLB export. Blender: +Y forward, +Z up, metres."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, noise
ROOT=os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')); OUT=ROOT+'/assets/built'; PRE=ROOT+'/shots'
print=__import__('functools').partial(print,flush=True)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=24
    try:
        p=bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type='METAL'; p.get_devices()
        for d in p.devices: d.use=True
        s.cycles.device='GPU'; print('GPU',[d.name for d in p.devices if d.use])
    except Exception as e: print('cpu bake',e)
def link(me,name,mat=None):
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def act(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
def bev(o,w,seg=2,ang=35):
    if w<=0: return o
    m=o.modifiers.new('b','BEVEL'); m.width=w; m.segments=seg; m.limit_method='ANGLE'; m.angle_limit=math.radians(ang); m.harden_normals=False; return o
def apply(o):
    act(o)
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    return o
def box(name,c,s,mat,b=.003,rot=(0,0,0),seg=2):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o=link(me,name,mat); me.transform(Matrix.Diagonal((*s,1))); o.rotation_euler=[math.radians(a) for a in rot]; o.location=c; return bev(o,b,seg)
def cyl(name,a,b,r,mat,n=20,r2=None,bv=.0,caps=True):
    a,b=Vector(a),Vector(b); d=b-a; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=caps,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=d.length)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=link(me,name,mat); o.matrix_world=Matrix.Translation((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4(); return bev(o,bv,2,50)
def prof(name,pts,w,mat,b=.003,x=0,seg=2):
    """Side profile (y,z) extruded across X, centred on x."""
    bm=bmesh.new(); v=[bm.verts.new((-w/2,p[0],p[1])) for p in pts]; f=bm.faces.new(v); r=bmesh.ops.extrude_face_region(bm,geom=[f])
    bmesh.ops.translate(bm,verts=[g for g in r['geom'] if isinstance(g,bmesh.types.BMVert)],vec=(w,0,0)); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=link(me,name,mat); o.location.x=x; return bev(o,b,seg)
def plan(name,pts,z0,h,mat,b=.003):
    bm=bmesh.new(); v=[bm.verts.new((p[0],p[1],z0)) for p in pts]; f=bm.faces.new(v); r=bmesh.ops.extrude_face_region(bm,geom=[f]); bmesh.ops.translate(bm,verts=[g for g in r['geom'] if isinstance(g,bmesh.types.BMVert)],vec=(0,0,h)); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return bev(link(me,name,mat),b)
def loft(name,rings,mat,cap=True,closed=True):
    bm=bmesh.new(); R=[[bm.verts.new(p) for p in r] for r in rings]; n=len(R[0])
    for a,b in zip(R,R[1:]):
        for i in range(n if closed else n-1): j=(i+1)%n; bm.faces.new((a[i],a[j],b[j],b[i]))
    if cap: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); return link(me,name,mat)
def sweep(name,pts,r,mat,n=8,cyclic=False):
    c=bpy.data.curves.new(name,'CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=max(1,n//4); s=c.splines.new('POLY'); s.points.add(len(pts)-1); s.use_cyclic_u=cyclic; c.use_fill_caps=True
    for p,q in zip(s.points,pts): p.co=(*q,1)
    o=bpy.data.objects.new(name,c); bpy.context.scene.collection.objects.link(o); act(o); bpy.ops.object.convert(target='MESH'); o=bpy.context.view_layer.objects.active; o.data.materials.clear(); o.data.materials.append(mat); return o
def cut(o,cutters):
    apply_loc(o)
    for c in cutters if isinstance(cutters,list) else [cutters]:
        apply(c); m=o.modifiers.new('c','BOOLEAN'); m.operation='DIFFERENCE'; m.object=c; m.solver='EXACT'
        b=[x for x in o.modifiers if x.type=='BEVEL']; act(o)
        while o.modifiers[0].name!=m.name: bpy.ops.object.modifier_move_up(modifier=m.name)
        bpy.ops.object.modifier_apply(modifier=m.name); bpy.data.objects.remove(c)
    return o
def apply_loc(o): act(o); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); return o
def mirror(o):
    apply(o); apply_loc(o); d=o.copy(); d.data=o.data.copy(); bpy.context.scene.collection.objects.link(d); d.data.transform(Matrix.Diagonal((-1,1,1,1))); d.data.flip_normals(); return d
def join(objs,name,smooth=38):
    for o in objs: apply(o); apply_loc(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    if len(objs)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; o.name=name; o.data.name=name; act(o); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
    m=o.modifiers.new('wn','WEIGHTED_NORMAL'); m.keep_sharp=True; bpy.ops.object.modifier_apply(modifier='wn'); return o
# ---------- worn procedural material
def mat(name,col,rough=.5,metal=0.,wear=0.,wcol=(.5,.5,.5),wmetal=1.,dirt=.4,dcol=(.05,.04,.03),grain=200.,bump=.15,var=.12,rust=0.,wr=.004,emit=None,cells=0.,camo=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; N=m.node_tree; n=N.nodes; L=N.links; P=n['Principled BSDF']
    def nd(t,**k):
        x=n.new(t)
        for a,v in k.items():
            if a in x.inputs: x.inputs[a].default_value=v
            else: setattr(x,a,v)
        return x
    def mth(op,a,b=None,c=True):
        x=nd('ShaderNodeMath',operation=op,use_clamp=c)
        for i,v in enumerate((a,b)):
            if v is None: continue
            if isinstance(v,(int,float)): x.inputs[i].default_value=v
            else: L.new(v,x.inputs[i])
        return x.outputs[0]
    def mix(f,a,b):
        x=nd('ShaderNodeMix',data_type='RGBA')
        for s,v in ((x.inputs[0],f),(x.inputs[6],a),(x.inputs[7],b)):
            if isinstance(v,(int,float)): s.default_value=v
            elif isinstance(v,tuple): s.default_value=(*v,1)
            else: L.new(v,s)
        return x.outputs[2]
    def ramp(v,a,b): x=nd('ShaderNodeMapRange'); x.inputs[1].default_value=a; x.inputs[2].default_value=b; x.interpolation_type='SMOOTHSTEP'; L.new(v,x.inputs[0]); return x.outputs[0]
    tc=nd('ShaderNodeTexCoord').outputs['Object']
    def ns(scale,det=5,rg=.6): x=nd('ShaderNodeTexNoise',Scale=scale,Detail=det,Roughness=rg); L.new(tc,x.inputs['Vector']); return x.outputs['Fac']
    big=ns(grain*.02);mid=ns(grain*.12);fine=ns(grain,3)
    c=mix(ramp(big,.3,.7),tuple(x*(1-var) for x in col),tuple(min(1,x*(1+var)) for x in col))
    if camo:
        for k,cc in enumerate(camo):
            x=nd('ShaderNodeTexNoise',Scale=grain*.05*(1+k*.35),Detail=3); mp=nd('ShaderNodeMapping'); mp.inputs[1].default_value=(k*7.3,k*3.1,k*5.7); L.new(tc,mp.inputs[0]); L.new(mp.outputs[0],x.inputs['Vector']); c=mix(ramp(x.outputs['Fac'],.55+.02*k,.57+.02*k),c,cc)
    r=mth('ADD',rough-.1,mth('MULTIPLY',mid,.2)); me=metal
    ao=nd('ShaderNodeAmbientOcclusion',samples=4); ao.inputs['Distance'].default_value=wr*14; aov=ao.outputs['AO']
    if rust>0:
        f=ramp(mth('ADD',mid,mth('MULTIPLY',big,.5)),1.02-rust*.6,1.12-rust*.6); f2=ns(grain*.4); rc=mix(ramp(f2,.35,.65),(.020,.010,.007),(.088,.036,.017)); c=mix(f,c,rc); r=mix_f(N,f,r,.88); me=mix_f(N,f,me,.15)
    if wear>0:
        bv=nd('ShaderNodeBevel',samples=4); bv.inputs['Radius'].default_value=wr; g=nd('ShaderNodeNewGeometry'); dp=nd('ShaderNodeVectorMath',operation='DOT_PRODUCT'); L.new(bv.outputs[0],dp.inputs[0]); L.new(g.outputs['Normal'],dp.inputs[1])
        e=mth('SUBTRACT',1.,dp.outputs['Value']); e=mth('MULTIPLY',e,mth('MULTIPLY',ramp(mid,.40,.68),aov)); e=ramp(e,.12/max(wear,.01)*.25,.12/max(wear,.01)*.25+.10)
        c=mix(e,c,wcol); r=mix_f(N,e,r,.36); me=mix_f(N,e,me,wmetal)
    if dirt>0:
        d=mth('MULTIPLY',mth('SUBTRACT',1.,ramp(aov,.25,.95)),ramp(mid,.2,.7)); d=mth('MULTIPLY',d,dirt*1.6); c=mix(d,c,dcol); r=mix_f(N,d,r,.92); me=mix_f(N,d,me,0.)
    for v,s in ((c,'Base Color'),(r,'Roughness'),(me,'Metallic')):
        if isinstance(v,(int,float)): P.inputs[s].default_value=v
        else: L.new(v,P.inputs[s])
    b=nd('ShaderNodeBump',Strength=bump); b.inputs['Distance'].default_value=wr*.25; L.new(fine,b.inputs['Height']); L.new(b.outputs[0],P.inputs['Normal'])
    if cells>0:
        w=nd('ShaderNodeTexVoronoi',Scale=cells); L.new(tc,w.inputs['Vector']); b2=nd('ShaderNodeBump',Strength=.5); b2.inputs['Distance'].default_value=wr*.4; L.new(w.outputs['Distance'],b2.inputs['Height']); L.new(b.outputs[0],b2.inputs['Normal']); L.new(b2.outputs[0],P.inputs['Normal'])
    if emit: P.inputs['Emission Color'].default_value=(*emit,1); P.inputs['Emission Strength'].default_value=1
    m['bake']=1; return m
def mix_f(N,f,a,b):
    x=N.nodes.new('ShaderNodeMix'); x.data_type='FLOAT'; N.links.new(f,x.inputs[0])
    for i,v in ((2,a),(3,b)):
        if isinstance(v,(int,float)): x.inputs[i].default_value=v
        else: N.links.new(v,x.inputs[i])
    return x.outputs[0]
def keep(name,col,rough=.1,metal=0.,alpha=1.):
    """Material exported by name and replaced in the engine (glass, lens, emitters)."""
    m=bpy.data.materials.new(name); m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value=(*col,1); p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal; p.inputs['Alpha'].default_value=alpha; return m
# ---------- bake all objects to one atlas
def bake(objs,name,res=2048,margin=.003):
    bk=[]
    for o in objs: # split off engine materials
        if any('bake' in (m or {}) for m in o.data.materials): bk.append(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in bk: o.select_set(True)
    bpy.context.view_layer.objects.active=bk[0]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=margin,area_weight=.3); bpy.ops.uv.pack_islands(margin=margin,rotate=True); bpy.ops.object.mode_set(mode='OBJECT')
    s=bpy.context.scene; ims={}; print('uv done',len(bk))
    mats={m for o in bk for m in o.data.materials if m and 'bake' in m}
    def run(kind,typ,cs,setup=None,undo=None):
        print('bake',kind); im=bpy.data.images.new(f'{name}_{kind}',res,res); im.colorspace_settings.name=cs; ims[kind]=im
        for m in {m for o in bk for m in o.data.materials if m}:
            t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=im; m.node_tree.nodes.active=t; t.name='BT'
        st=[setup(m) for m in mats] if setup else []
        s.render.bake.margin=6; s.render.bake.use_clear=True
        kw={'pass_filter':{'COLOR'}} if typ=='DIFFUSE' else {}
        bpy.ops.object.bake(type=typ,**kw)
        for u in st: u()
        for m in {m for o in bk for m in o.data.materials if m}: m.node_tree.nodes.remove(m.node_tree.nodes['BT'])
    def emit_from(sock):
        def f(m):
            N=m.node_tree; P=N.nodes['Principled BSDF']; O=[x for x in N.nodes if x.type=='OUTPUT_MATERIAL'][0]; E=N.nodes.new('ShaderNodeEmission'); i=P.inputs[sock]
            if i.is_linked: N.links.new(i.links[0].from_socket,E.inputs[0])
            else: v=i.default_value; E.inputs[0].default_value=(v,v,v,1) if isinstance(v,float) else v
            N.links.new(E.outputs[0],O.inputs[0])
            def u(): N.links.new(P.outputs[0],O.inputs[0]); N.nodes.remove(E)
            return u
        return f
    s.cycles.samples=5; run('col','EMIT','sRGB',emit_from('Base Color')); run('rough','EMIT','Non-Color',emit_from('Roughness')); run('metal','EMIT','Non-Color',emit_from('Metallic')); run('nor','NORMAL','Non-Color')
    s.cycles.samples=20; s.world=s.world or bpy.data.worlds.new('w'); s.world.light_settings.distance=.35*max(max(o.dimensions) for o in bk)*.25; run('ao','AO','Non-Color')
    import numpy as np
    g=lambda k: np.array(ims[k].pixels[:],dtype='f4').reshape(res,res,4)
    orm=np.ones((res,res,4),'f4'); orm[...,0]=g('ao')[...,0]; orm[...,1]=g('rough')[...,0]; orm[...,2]=g('metal')[...,0]; oi=bpy.data.images.new(name+'_orm',res,res); oi.colorspace_settings.name='Non-Color'; oi.pixels=orm.ravel()
    M=bpy.data.materials.new(name+'_baked'); M.use_nodes=True; N=M.node_tree; P=N.nodes['Principled BSDF']; L=N.links
    def tex(im): t=N.nodes.new('ShaderNodeTexImage'); t.image=im; return t
    L.new(tex(ims['col']).outputs[0],P.inputs['Base Color']); sp=N.nodes.new('ShaderNodeSeparateColor'); L.new(tex(oi).outputs[0],sp.inputs[0]); L.new(sp.outputs[1],P.inputs['Roughness']); L.new(sp.outputs[2],P.inputs['Metallic']); nm=N.nodes.new('ShaderNodeNormalMap'); L.new(tex(ims['nor']).outputs[0],nm.inputs[1]); L.new(nm.outputs[0],P.inputs['Normal'])
    gl=bpy.data.node_groups.get('glTF Material Output') or bpy.data.node_groups.new('glTF Material Output','ShaderNodeTree')
    if not gl.interface.items_tree: gl.interface.new_socket('Occlusion',in_out='INPUT',socket_type='NodeSocketFloat')
    gn=N.nodes.new('ShaderNodeGroup'); gn.node_tree=gl; L.new(sp.outputs[0],gn.inputs['Occlusion'])
    for im in (ims['col'],oi,ims['nor']): im.pack()
    for o in bk:
        for i,m in enumerate(o.data.materials):
            if m and 'bake' in m: o.data.materials[i]=M
        act(o); bpy.ops.object.material_slot_remove_unused()
    return M
def export(name,objs=None,save=True,fmt='JPEG'):
    if save: bpy.ops.wm.save_as_mainfile(filepath=f'{ROOT}/blender/src/{name}.blend',compress=True)
    for o in objs or bpy.context.scene.objects:
        if o.type=='MESH': m=o.modifiers.new('tri','TRIANGULATE'); m.keep_custom_normals=True
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs or bpy.context.scene.objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb',use_selection=True,export_apply=True,export_tangents=True,export_image_format=fmt,export_jpeg_quality=92,export_yup=True)
    print('EXPORTED',name,sum(len(p.vertices)-2 for o in (objs or bpy.context.scene.objects) if o.type=='MESH' for p in o.data.polygons),'tris')
def preview(name,loc,target,lens=50,res=(1000,560)):
    s=bpy.context.scene; c=bpy.data.cameras.new('c'); c.lens=lens; c.clip_start=.01; o=bpy.data.objects.new('c',c); s.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); s.camera=o
    w=s.world or bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True
    if 'Background' not in w.node_tree.nodes: w.node_tree.nodes.new('ShaderNodeBackground')
    try:
        e=w.node_tree.nodes.new('ShaderNodeTexEnvironment'); e.image=bpy.data.images.load(ROOT+'/assets/sky/overcast_soil_puresky.hdr'); w.node_tree.links.new(e.outputs[0],w.node_tree.nodes['Background'].inputs[0])
    except Exception as x: print(x)
    l=bpy.data.lights.new('l','SUN'); l.energy=3; l.angle=.2; lo=bpy.data.objects.new('l',l); lo.rotation_euler=(.8,.3,.6); s.collection.objects.link(lo)
    s.cycles.samples=20; s.cycles.use_denoising=True; s.render.resolution_x,s.render.resolution_y=res; s.render.filepath=f'{PRE}/bl_{name}.png'; bpy.ops.render.render(write_still=True)
