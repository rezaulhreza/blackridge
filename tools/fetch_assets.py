"""Fetches CC0 assets from Poly Haven. Usage: python3 tools/fetch_assets.py"""
import json, os, sys, urllib.request, concurrent.futures as cf
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
UA = {'User-Agent': 'asset-fetch/1.0'}
MODELS = '''ammo_box bolt_action_rifle_7_62 old_military_crate wooden_military_crate concrete_road_barrier_02 covered_car Barrel_01 barrel_03
metal_jerrycan_green portable_generator portable_searchlight flood_lights vintage_radio_transceiver old_bed_frame painted_wooden_cabinet
painted_wooden_chair_01 painted_wooden_table painted_wooden_nightstand painted_wooden_sofa wooden_bookshelf_worn Television_01
modular_electricity_poles modular_chainlink_fence utility_box_01 power_box_01 street_lamp_02 old_tyre service_pistol metal_office_desk
metal_stool_01 trashbag cement_bag modular_industrial_pipes_01 medical_box rock_moss_set_01 rock_moss_set_02 boulder_01 tree_stump_01
dead_tree_trunk fern_02 shrub_03 shrub_04 weed_plant_02 dry_branches_medium_01 pine_sapling_small fir_sapling tool_cart hand_truck
overhead_crane metal_trash_can wooden_crate_02 plastic_crate_02 electric_stove WoodenTable_03 vintage_day_bed hanging_industrial_lamp
industrial_wall_lamp wooden_ladder metal_tool_chest wooden_picnic_table exterior_aircon_unit boombox old_gas_mask binoculars
security_camera_01 wheelchair_01'''.split()
TEX2K = 'forest_leaves_03 forest_ground_04 withered_grass leafy_grass brown_mud_03 brown_mud_leaves_01 muddy_tracks gravel_road'.split()
TEX1K = '''worn_asphalt concrete_floor_worn_001 damaged_concrete_floor red_brick_plaster_patch_02 worn_plaster_wall painted_plaster_wall
plastered_wall_04 red_brick_03 brick_wall_10 concrete_wall_008 concrete_block_wall precast_concrete_wall worn_corrugated_iron
corrugated_iron_02 rusty_corrugated_iron decrepit_wallpaper old_wooden_floor_01 weathered_planks wood_planks_grey grey_roof_tiles
clay_roof_tiles_02 rusty_metal_02 green_metal_rust rusty_painted_metal metal_plate old_linoleum_flooring_01 dirty_tiles concrete_debris
pine_bark plywood wood_peeling_paint_weathered hangar_concrete_floor rough_plaster_broken metal_grate_rusty'''.split()
HDRI = 'overcast_soil_puresky kloofendal_misty_morning_puresky kloppenheim_07_puresky'.split()

def get(url):
    for i in range(4):
        try: return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90).read()
        except Exception as e: err = e
    raise err
def save(url, path):
    if os.path.exists(path) and os.path.getsize(path): return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    d = get(url); open(path, 'wb').write(d)
def model(n):
    f = json.loads(get('https://api.polyhaven.com/files/' + n))['gltf']['1k']['gltf']
    base = os.path.join(ROOT, 'models', n)
    save(f['url'], os.path.join(base, n + '.gltf'))
    for rel, i in f['include'].items():
        p = os.path.normpath(os.path.join(base, rel))
        assert p.startswith(os.path.normpath(base)); save(i['url'], p)
    return n
def tex(n, res):
    f = json.loads(get('https://api.polyhaven.com/files/' + n))
    for key, out in (('Diffuse', 'diff'), ('nor_gl', 'nor'), ('arm', 'arm')):
        if key in f: save(f[key][res]['jpg']['url'], os.path.join(ROOT, 'tex', f'{n}_{out}.jpg'))
        else: print('missing', key, n, list(f))
    return n
def hdri(n):
    f = json.loads(get('https://api.polyhaven.com/files/' + n))
    save(f['hdri']['2k']['hdr']['url'], os.path.join(ROOT, 'sky', n + '.hdr')); return n
with cf.ThreadPoolExecutor(10) as ex:
    jobs = {ex.submit(model, m): m for m in MODELS}
    jobs |= {ex.submit(tex, t, '2k'): t for t in TEX2K}; jobs |= {ex.submit(tex, t, '1k'): t for t in TEX1K}
    jobs |= {ex.submit(hdri, h): h for h in HDRI}
    for j in cf.as_completed(jobs):
        try: j.result()
        except Exception as e: print('FAIL', jobs[j], repr(e))
print('done')
