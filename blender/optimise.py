"""Decimates scan-density library models, and pre-fractures breakable furniture with matching interiors."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
def imp(n):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{ROOT}/assets/models/{n}/{n}.gltf'); return [o for o in bpy.context.scene.objects if o.type=='MESH']
def tris(os_): return sum(len(p.vertices)-2 for o in os_ for p in o.data.polygons)
for n,t in dict(dead_tree_trunk=5000,boulder_01=6000,old_bed_frame=12000,tree_stump_01=5000,concrete_road_barrier_02=5000,old_gas_mask=4200,rock_moss_set_01=15000,rock_moss_set_02=16000,vintage_radio_transceiver=9000,portable_generator=9000,wheelchair_01=12000,shrub_04=9000,tool_cart=8000,wooden_military_crate=7000,overhead_crane=26000).items():
    if os.path.exists(f'{OUT}/{n}.glb'): continue
    os_=imp(n); k=min(1,t/tris(os_))
    for o in os_: m=o.modifiers.new('d','DECIMATE'); m.ratio=k
    export(n,save=False)
def fracture(n,pieces,seed):
    if os.path.exists(f'{OUT}/{n}_frac.glb'): return
    random.seed(seed); os_=imp(n)
    for o in os_: act(o); bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in os_]; bpy.context.view_layer.objects.active=os_[0]
    if len(os_)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active
    if tris([o])>9000: m=o.modifiers.new('d','DECIMATE'); m.ratio=9000/tris([o]); apply(o)
    lo=Vector(map(min,zip(*[v.co for v in o.data.vertices]))); hi=Vector(map(max,zip(*[v.co for v in o.data.vertices]))); seeds=[Vector(random.uniform(a,b) for a,b in zip(lo,hi)) for _ in range(pieces)]; out=[]
    for i,s in enumerate(seeds):
        bm=bmesh.new(); bm.from_mesh(o.data)
        for t in seeds:
            if t is s: continue
            g=bm.verts[:]+bm.edges[:]+bm.faces[:]
            if not g: break
            r=bmesh.ops.bisect_plane(bm,geom=g,plane_co=(s+t)/2,plane_no=(t-s).normalized(),clear_outer=True); e=[x for x in r['geom_cut'] if isinstance(x,bmesh.types.BMEdge)]
            if e:
                try: bmesh.ops.holes_fill(bm,edges=e,sides=0)
                except Exception: pass
        if len(bm.verts)<8: bm.free(); continue
        me=bpy.data.meshes.new(f'p{i}'); bm.to_mesh(me); bm.free(); [me.materials.append(m) for m in o.data.materials]; c=sum((v.co for v in me.vertices),Vector())/len(me.vertices); me.transform(Matrix.Translation(-c)); p=link(me,f'p{i}'); p.location=c; out.append(p)
    export(n+'_frac',out,save=False)
for i,(n,k) in enumerate(dict(painted_wooden_chair_01=9,painted_wooden_table=11,painted_wooden_nightstand=8,wooden_crate_02=9,painted_wooden_cabinet=10,wooden_bookshelf_worn=12,Television_01=7,WoodenTable_03=10,metal_office_desk=8).items()): fracture(n,k,i)
print('OPT DONE')
