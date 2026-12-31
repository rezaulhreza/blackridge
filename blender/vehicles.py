import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
which=sys.argv[sys.argv.index('--')+1] if '--' in sys.argv else 'truck'
def tyre(c,R=.62,W=.36,rim=.30,flat=0.,RU=None,ST=None,s=1):
    n=36; pr=[(-W/2,rim),(-W/2-.01,R*.80),(-W/2+.03,R*.97),(-W*.2,R),(W*.2,R),(W/2-.03,R*.97),(W/2+.01,R*.80),(W/2,rim)]
    rg=[[(x+c[0],c[1]+r*math.cos(2*math.pi*i/n),c[2]+max(-R+flat,r*math.sin(2*math.pi*i/n)) if r>R*.7 else c[2]+r*math.sin(2*math.pi*i/n)) for i in range(n)] for x,r in pr]; t=loft('ty',rg,RU,cap=False); o=[t]
    for i in range(24):
        a=2*math.pi*i/24
        if math.sin(a)*R< -R+flat+.06: continue
        for sx in (-1,1): o.append(box('lug',(c[0]+sx*W*.24,c[1]+(R+.004)*math.cos(a),c[2]+(R+.004)*math.sin(a)),(W*.44,.055,.045),RU,.006,(math.degrees(a)-90+0,0,0),1))
    sd=s; o.append(loft('rim',[[(c[0]+sd*x,c[1]+r*math.cos(2*math.pi*i/24),c[2]+r*math.sin(2*math.pi*i/24)) for i in range(24)] for x,r in [(-W*.4,rim),(W*.46,rim+.012),(W*.42,rim-.03),(W*.10,rim-.07),(W*.06,.14),(W*.30,.12),(W*.34,.06)]],ST))
    for i in range(8): a=2*math.pi*i/8; o.append(cyl('nut',(c[0]+sd*W*.08,c[1]+.185*math.cos(a),c[2]+.185*math.sin(a)),(c[0]+sd*W*.17,c[1]+.185*math.cos(a),c[2]+.185*math.sin(a)),.017,ST,6))
    return o
reset()
if which=='truck': # burnt six-wheel cargo truck, 7.3 m
    BU=mat('burnt',(.036,.030,.027),.9,.25,wear=.3,wcol=(.24,.16,.11),wmetal=.4,dirt=.9,dcol=(.012,.011,.010),grain=26,bump=.7,var=.55,rust=.72,wr=.012); PA=mat('paint',(.075,.088,.050),.7,.1,wear=.8,wcol=(.20,.10,.05),wmetal=.3,dirt=1.,dcol=(.014,.012,.010),grain=22,bump=.5,var=.45,rust=.60,wr=.012); CH=mat('char',(.014,.013,.012),.95,0,dirt=.4,grain=60,bump=.8); ASH=mat('rubber',(.022,.021,.020),.95,0,dirt=.7,dcol=(.09,.085,.08),grain=60,bump=.6)
    O=[]
    for s in (-1,1): O.append(prof('rail',[(-3.55,.86),(3.1,.86),(3.35,.92),(3.35,1.06),(-3.55,1.10)],.09,BU,.01,x=s*.44))
    for y in (-3.4,-2.4,-1.4,-.4,.6,1.8,3.2): O.append(box('x',(0,y,.98),(.9,.10,.12),BU,.01))
    # cab: pillars and panels so windows are open
    y0,y1=.62,1.98; w=1.08
    for s in (-1,1):
        O+= [prof('door',[(y0,1.12),(y1,1.12),(y1,1.83),(y0,1.83)],.055,PA,.012,x=s*w),prof('dpan',[(y0+.16,1.20),(y1-.16,1.20),(y1-.16,1.72),(y0+.16,1.72)],.02,PA,.008,x=s*(w+.03)),box('ap',(s*w,1.90,2.12),(.06,.075,.66),PA,.012,(9,0,0)),box('bp',(s*w,.66,2.12),(.06,.085,.62),PA,.012),box('mp',(s*w,1.28,2.12),(.035,.04,.60),PA,.006),box('step',(s*1.02,1.30,.72),(.28,.62,.05),BU,.01),box('stb',(s*.74,1.10,.80),(.62,.05,.10),BU,.008,(0,s*8,0)),box('stb2',(s*.74,1.50,.80),(.62,.05,.10),BU,.008,(0,s*8,0)),box('hinge',(s*(w+.035),y1-.08,1.3),(.03,.05,.10),BU,.006),cyl('hand',(s*(w+.055),.80,1.70),(s*(w+.055),.98,1.70),.012,BU,8)]
        # fender
        fr=[(2.02,1.16),(2.05,1.38),(2.35,1.50),(2.95,1.50),(3.30,1.36),(3.42,1.05),(3.34,1.05),(3.22,1.30),(2.92,1.42),(2.38,1.42),(2.14,1.32),(2.10,1.16)]; O.append(prof('fend',fr,.44,PA,.014,x=s*.93))
        O+= [cyl('hl',(s*.93,3.36,1.26),(s*.93,3.49,1.26),.115,BU,22,bv=.01),cyl('hli',(s*.93,3.47,1.26),(s*.93,3.492,1.26),.092,CH,22),box('mir',(s*1.36,1.96,2.02),(.03,.20,.30),BU,.01),sweep('mira',[(s*w,1.92,1.86),(s*1.36,1.96,1.86),(s*1.36,1.96,2.20)],.012,BU)]
    roof=[(.55,2.40),(.62,2.50),(1.1,2.55),(1.80,2.50),(1.98,2.40)]; O.append(prof('roof',roof+[(1.90,2.38),(.62,2.38)],2.2,PA,.03,seg=3)); O+= [box('back',(0,.60,1.45),(2.14,.05,.70),PA,.01),box('dash',(0,1.86,1.62),(2.08,.26,.36),CH,.03),box('fire',(0,2.0,1.50),(2.12,.05,.78),PA,.01),box('wm',(0,1.90,2.12),(.05,.07,.62),PA,.01,(9,0,0)),box('floor',(0,1.3,1.10),(2.1,1.36,.05),BU,.005)]
    for sx in (-.52,.50): O+= [box('seat',(sx,1.02,1.36),(.62,.46,.05),BU,.01)]+[sweep('sp',[(sx-.28+i*.14,.80,1.40),(sx-.28+i*.14,.72,1.95)],.010,BU) for i in range(5)]+[sweep('sf',[(sx-.30,.80,1.38),(sx-.30,.70,1.98),(sx+.30,.70,1.98),(sx+.30,.80,1.38)],.018,BU)]
    O+= [sweep('wheel',[(-.52+.21*math.cos(a*math.pi/10),1.62+.10*math.sin(a*math.pi/10),1.86+.17*math.sin(a*math.pi/10)) for a in range(21)],.014,CH),cyl('col',(-.52,1.85,1.62),(-.52,1.62,1.86),.02,CH)]
    # bonnet with louvres, grille, bumper
    O+= [prof('bon',[(1.98,1.78),(2.05,1.86),(2.9,1.76),(3.26,1.62),(3.30,1.52),(3.24,1.50),(2.02,1.62)],1.24,PA,.04,seg=3)]+[box('bs',(s*.61,2.62,1.44),(.03,1.24,.36),PA,.008) for s in (-1,1)]
    for s in (-1,1): O+= [box('lv',(s*.632,2.25+i*.13,1.46),(.035,.045,.24),BU,.008,(0,0,s*20),1) for i in range(7)]
    O+= [box('gf',(0,3.29,1.28),(1.22,.05,.10),PA,.01)]+[box('g',(-.55+i*.11,3.30,1.30),(.035,.05,.44),BU,.006,seg=1) for i in range(11)]+[box('rad',(0,3.18,1.28),(1.10,.05,.50),CH,.0),prof('bump',[(3.42,.78),(3.52,.80),(3.52,1.02),(3.42,1.04)],2.42,BU,.015)]+[cyl('hook',(s*.44,3.50,.92),(s*.44,3.62,.92),.03,BU,10,bv=.005) for s in (-1,1)]+[box('eng',(0,2.6,1.18),(.60,.95,.46),CH,.05),cyl('air',(-.2,2.5,1.42),(.1,2.5,1.42),.15,CH,16,bv=.02)]
    # cargo bed: dropside slats, bent hoops
    O+= [box('bed',(0,-1.62,1.20),(2.42,3.86,.08),BU,.01)]+[box('bl',(0,-3.4+i*.6,1.13),(2.36,.08,.10),BU,.008) for i in range(7)]
    random.seed(3)
    for s in (-1,1):
        for i in range(6):
            y=-3.46+i*.735; O.append(box('st',(s*1.20,y,1.56),(.05,.07,.74),BU,.008,(0,random.uniform(-4,6)*s,0)))
        for k in range(4):
            if s==1 and k==3: continue
            O.append(box('sl',(s*1.215,-1.62,1.34+k*.155),(.035,3.80,.115),PA,.008,(random.uniform(-.6,.6),0,0)))
        O.append(box('ts',(s*.95,-3.56,1.0),(.30,.05,.38),BU,.01))
    for k in range(3): O.append(box('tg',(0,-3.57+.05*k,1.36+k*.17),(2.34,.035,.125),PA,.008,(8+k*3,0,0)))
    for i in range(5):
        y=-3.35+i*.86; sg=[0,.10,.45,.22,.05][i]; O.append(sweep('hoop',[(-1.2,y,1.3),(-1.21,y,2.25-sg*.5),(-1.02,y+sg*.2,2.72-sg),(-.4,y+sg*.4,2.92-sg*1.5),(.4,y+sg*.4,2.92-sg*1.4),(1.02,y+sg*.1,2.72-sg*.6),(1.21,y,2.25),(1.2,y,1.3)],.020,BU))
    O+= [cyl('tank',(-1.02,-.02,.86),(-1.02,.56,.86),.25,BU,20,bv=.03),box('bat',(1.0,.28,.84),(.36,.50,.34),BU,.02),cyl('spare',(-.55,.32,1.62),(.55,.32,1.62),.02,BU,8)]
    for y in (2.65,-1.15,-2.42): O.append(cyl('ax',(-1.0,y,.60),(1.0,y,.60),.065,BU,12)); O.append(cyl('dif',(-.16,y,.60),(.16,y,.60),.19,BU,16,bv=.06))
    for y in (-1.15,-2.42,2.65):
        for s in (-1,1): O+= [box('leaf',(s*.44,y,.74+i*.022),(.08,1.15-i*.16,.018),BU,.003,seg=1) for i in range(5)]
    T=[]
    for y,s,f in ((2.65,-1,.10),(2.65,1,.14),(-1.15,-1,.12),(-1.15,1,.05),(-2.42,-1,.16)): T+=tyre((s*.98,y,.60-f*.25),flat=f,RU=ASH,ST=BU,s=s)
    T+= [o for o in tyre((.98,-2.42,.55),R=.33,W=.22,rim=.30,RU=BU,ST=BU,s=1)]
    v=join(O+T,'truck'); bake([v],'truck',2048,.002); export('truck',[v]); preview('truck',(-6.2,7.4,3.0),(0,0,1.1),42); preview('truck_b',(6.5,-6.0,3.4),(0,-.4,1.1),42)
if which=='apc': # knocked-out eight-wheel carrier, 7.6 m
    PA=mat('paint',(.070,.082,.048),.62,.05,wear=.7,wcol=(.17,.13,.10),wmetal=.4,dirt=1.,dcol=(.055,.042,.030),grain=16,bump=.35,var=.22,rust=.22,wr=.014,camo=[(.045,.036,.024),(.018,.020,.017)]); DK=mat('dk',(.028,.028,.028),.7,.6,wear=.7,wcol=(.25,.2,.16),dirt=.8,grain=40,wr=.01); RU=mat('rubber',(.020,.020,.019),.93,0,dirt=1.,dcol=(.085,.066,.048),grain=50,bump=.5); GL=mat('gl',(.02,.03,.03),.12,0,dirt=.5,grain=30); SO=mat('soot',(.012,.011,.011),.96,0,dirt=.2,grain=30)
    O=[]
    def sec(y,wb,wm,wt,zb,zm,zt): return [(-wb,y,zb),(wb,y,zb),(wm,y,zm),(wt,y,zt),(-wt,y,zt),(-wm,y,zm)]
    O.append(bev(loft('hull',[sec(3.78,.55,.98,.86,1.02,1.18,1.26),sec(3.35,.72,1.30,1.02,.70,1.28,1.52),sec(2.35,.80,1.44,1.06,.55,1.36,1.98),sec(1.2,.80,1.45,1.08,.52,1.36,2.10),sec(-2.6,.80,1.45,1.08,.52,1.36,2.10),sec(-3.55,.80,1.40,1.02,.62,1.34,1.96),sec(-3.80,.70,1.30,.95,.85,1.32,1.72)],PA),.018,2,20))
    for s in (-1,1):
        O+= [prof('sp',[(3.3,1.26),(3.2,1.40),(-3.6,1.40),(-3.72,1.26)],.30,PA,.02,x=s*1.36),box('skd',(s*1.50,-.2,1.33),(.03,6.4,.12),PA,.01)]
        for k,y in enumerate((1.05,.0,-1.05,-2.1)): O+= [cyl('fp',(s*1.255,y,1.76),(s*1.31,y,1.73),.085,DK,18,bv=.01),cyl('fpi',(s*1.30,y,1.735),(s*1.33,y,1.722),.05,PA,14,bv=.006)]
        O+= [box('door',(s*1.285,-.62,1.66),(.05,.62,.66),PA,.02,(0,s*-26.5,0)),box('dr2',(s*1.305,-.62,1.64),(.05,.48,.52),PA,.02,(0,s*-26.5,0)),cyl('ex',(s*1.22,-2.55,1.86),(s*1.22,-3.50,1.80),.085,DK,16,bv=.01),sweep('rl',[(s*1.24,.62,1.86),(s*1.33,.62,1.86),(s*1.33,-.05,1.86),(s*1.24,-.05,1.86)],.013,DK),box('tool',(s*1.42,2.1,1.48),(.10,1.1,.05),DK,.01),cyl('hl',(s*.95,3.42,1.50),(s*.95,3.56,1.47),.10,DK,18,bv=.01),cyl('hlg',(s*.95,3.55,1.472),(s*.95,3.565,1.47),.082,GL,18),sweep('hg',[(s*.82,3.52,1.38),(s*.82,3.64,1.46),(s*.95,3.67,1.56),(s*1.08,3.64,1.46),(s*1.08,3.52,1.38)],.011,DK),box('jer',(s*1.32,-2.0,1.60),(.14,.36,.44),DK,.03,(0,s*-26,0))]
        O+= [box('ws',(s*.42,2.18,1.90),(.62,.05,.30),GL,.01,(-62,0,0)),box('wsf',(s*.42,2.25,1.99),(.70,.06,.05),PA,.012,(-62,0,0)),box('cov',(s*.42,1.96,2.13),(.68,.34,.035),PA,.012,(6,0,0)),cyl('hat',(s*.45,1.45,2.08),(s*.45,1.45,2.15),.29,PA,26,bv=.015)]
        for k in range(3): O.append(box('per',(s*(.15+.26*k),1.80+.0*k,2.15),(.15,.10,.09),DK,.012))
        O+= [box('rh',(s*.48,-1.55,2.12),(.72,.86,.05),PA,.015,(0,0,0)),box('rh2',(s*.48,-1.55,2.15),(.56,.70,.03),PA,.012),cyl('rhh',(s*.48-.05,-1.75,2.18),(s*.48+.05,-1.75,2.18),.012,DK,8)]
    for i in range(9): O.append(box('lou',(0,-2.45-i*.115,2.045-max(0,i-1)*.018),(1.5,.06,.045),DK,.008,(22,0,0),1))
    O+= [box('wave',(0,3.42,1.55),(1.9,.03,.55),PA,.01,(-48,0,0)),sweep('cab',[(-.6,3.80,1.15),(-.5,3.86,1.00),(0,3.90,.93),(.5,3.86,1.0),(.6,3.80,1.15)],.02,DK)]
    # turret, slewed and barrel drooped
    T=[]; oc=lambda r,z,n=10,ph=.31:[(r*math.cos(2*math.pi*i/n+ph),r*math.sin(2*math.pi*i/n+ph),z) for i in range(n)]
    T+= [bev(loft('tur',[oc(.86,0),oc(.84,.12),oc(.62,.50),oc(.50,.56)],PA),.014,2,18),cyl('th',(.12,-.12,.55),(.12,-.12,.61),.27,PA,24,bv=.014),box('man',(0,.72,.24),(.42,.34,.30),PA,.03),cyl('brl',(0,.80,.24),(0,2.75,.10),.036,DK,20,r2=.028),cyl('slv',(0,.80,.24),(0,1.35,.20),.060,DK,20,bv=.008),cyl('mb',(0,2.70,.104),(0,2.90,.09),.044,DK,18,bv=.004),cyl('co',(.16,.80,.25),(.16,1.42,.21),.020,DK,12),box('sgt',(-.38,.42,.52),(.22,.26,.22),PA,.02),box('sgg',(-.38,.555,.53),(.16,.02,.12),GL,.004)]
    for s in (-1,1): T+= [cyl('smk',(s*.72,.20+k*.14,.30+.0*k),(s*.86,.34+k*.14,.42),.045,DK,14,bv=.005) for k in range(3)]
    tur=join(T,'turret'); apply_loc(tur); tur.rotation_euler.z=math.radians(-34); tur.rotation_euler.x=math.radians(-2); tur.location=(0,.35,2.08); apply_loc(tur)
    W=[]
    for y,fl in ((2.55,.10),(1.10,.0),(-1.05,.12),(-2.50,.04)):
        for s in (-1,1):
            f=fl if s>0 else .12-fl; W+=tyre((s*1.22,y,.60-f*.3),R=.60,W=.34,rim=.27,flat=f,RU=RU,ST=PA,s=s)
        O.append(cyl('axle',(-1.1,y,.62),(1.1,y,.62),.08,DK,12))
    v=join(O+W+[tur],'apc'); bake([v],'apc',2048,.002); export('apc',[v]); preview('apc',(-6.0,7.6,3.2),(0,0,1.1),42); preview('apc_b',(6.6,-5.6,3.6),(0,0,1.1),42)
if which=='heli': # medium transport helicopter, 13 m fuselage, Hip/Super Puma class proportions
    PA=mat('paint',(.052,.060,.042),.58,.05,wear=.35,wcol=(.18,.18,.17),wmetal=.6,dirt=.7,dcol=(.022,.020,.017),grain=9,bump=.10,var=.14,rust=.0,wr=.012); DK=mat('dk',(.022,.022,.023),.6,.4,wear=.5,wcol=(.3,.3,.3),dirt=.5,grain=40,wr=.01); IN=mat('int',(.10,.11,.09),.8,0,dirt=.8,grain=20); RB=mat('rubber',(.02,.02,.02),.9,0,dirt=.6,grain=40); SE=mat('seat',(.13,.045,.025),.9,0,dirt=.5,grain=60); GL=keep('heli_glass',(.02,.03,.035),.05,.0)
    def ring(y,w,h,z,p=2.6,n=32,fl=0.): 
        o=[]
        for i in range(n): a=2*math.pi*i/n; c,s=math.cos(a),math.sin(a); x=w*math.copysign(abs(c)**(2/p),c); zz=h*math.copysign(abs(s)**(2/p),s); o.append((x,y,z+(zz if zz>-h*(1-fl) else -h*(1-fl))))
        return o
    F=[(5.35,.10,.10,1.32),(5.22,.42,.42,1.36),(4.85,.74,.72,1.45),(4.3,.98,.96,1.60),(3.6,1.14,1.12,1.74),(2.7,1.22,1.20,1.80),(1.0,1.24,1.22,1.80),(-1.6,1.24,1.22,1.80),(-2.5,1.12,1.10,1.92),(-3.3,.80,.84,2.14),(-4.1,.48,.54,2.36),(-6.0,.34,.40,2.50),(-8.2,.24,.30,2.62)]
    hull=loft('hull',[ring(*f,p=2.9) for f in F],PA); m=hull.modifiers.new('s','SUBSURF'); m.levels=1; apply(hull)
    # assign glazing on the nose, port and door openings by cut
    ds=[box('dc',(1.25,1.55,1.92),(1.1,1.55,1.62),PA,.0),box('dc2',(-1.25,1.55,1.92),(1.1,1.55,1.62),PA,.0),box('ic',(0,.55,1.90),(2.16,4.9,1.86),IN,.0)]
    hull.data.materials.append(IN); hull.data.materials.append(GL)
    # hollow cabin: interior box first, then doors
    cut(hull,[ds[2],ds[0],ds[1]])
    bm=bmesh.new(); bm.from_mesh(hull.data)
    for co,no in (((0,3.62,0),(0,1,0)),((0,0,1.66),(0,0,1)),((0,0,2.58),(0,0,1))): bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=co,plane_no=no)
    bm.to_mesh(hull.data); bm.free()
    for f in hull.data.polygons:
        c=f.center; 
        if c.y>3.62 and c.z>1.66 and c.z<2.58 and f.normal.z<.86 and abs(f.normal.x)+f.normal.y>.25 and f.area>1e-5: f.material_index=[i for i,mm in enumerate(hull.data.materials) if mm==GL][0]
    O=[hull]
    # canopy frames
    for x in (-.02,): O.append(sweep('fr',[(x,5.12,1.66),(x,4.86,2.02),(x,4.36,2.42),(x,3.62,2.80)],.035,PA))
    for s in (-1,1): O+= [sweep('fr2',[(s*.56,4.98,1.62),(s*.62,4.62,2.02),(s*.60,4.05,2.46),(s*.55,3.62,2.70)],.028,PA),sweep('fr3',[(s*.92,4.42,1.60),(s*1.03,4.02,1.98),(s*.93,3.62,2.44)],.028,PA)]
    O+= [box('flr',(0,.6,.93),(2.2,5.0,.05),IN,.0),box('bulk',(0,3.02,1.85),(2.15,.05,1.8),IN,.0),box('bulk2',(0,-1.86,1.88),(2.15,.05,1.8),IN,.0)]
    for s in (-1,1):
        O+= [box('sr',(s*1.262,.10,2.80),(.05,3.4,.06),DK,.01),box('dl',(s*1.275,-.28,1.92),(.05,1.62,1.60),PA,.04),cyl('dw',(s*1.28,-.28,2.20),(s*1.312,-.28,2.20),.24,GL,24),box('sill',(s*1.16,1.55,1.09),(.16,1.6,.05),DK,.01)]
        for k in range(3): O.append(cyl('w',(s*1.215,-1.1-.0*k-.62*k*.0+(-.0),2.18),(s*1.225,-1.1,2.18),.01,DK,6))
        O+= [box('bench',(s*.80,-.75,1.36),(.42,1.9,.05),SE,.015),box('bb',(s*1.0,-.75,1.72),(.05,1.9,.60),SE,.015)]
        # sponson fuel tank and main gear
        O+= [bev(loft('sp',[ring(2.15,.04,.05,1.05),ring(1.85,.24,.26,1.06),ring(1.2,.32,.34,1.06),ring(-1.0,.32,.34,1.06),ring(-1.9,.20,.22,1.12),ring(-2.2,.04,.05,1.16)],PA),0)]; O[-1].location.x=s*1.36
        O+= [cyl('leg',(s*1.18,-1.25,1.1),(s*1.72,-1.25,.42),.05,DK,14),cyl('st',(s*1.30,-1.25,1.55),(s*1.68,-1.25,.52),.035,DK,12),cyl('mw',(s*1.66,-1.25,.42),(s*1.90,-1.25,.42),.42,RB,28,bv=.06),cyl('mr',(s*1.64,-1.25,.42),(s*1.915,-1.25,.42),.19,PA,20,bv=.02)]
        # engines
        O+= [loft('eng',[ring(3.05,.18,.18,3.18),ring(2.95,.30,.30,3.20),ring(2.2,.36,.36,3.22),ring(.4,.38,.38,3.20),ring(-.6,.30,.32,3.14),ring(-1.0,.18,.2,3.1)],PA)]; O[-1].location.x=s*.42; O+= [cyl('int',(s*.42,3.00,3.18),(s*.42,3.075,3.18),.15,DK,20),cyl('exh',(s*.62,-.15,3.24),(s*1.02,-.45,3.30),.17,DK,18,r2=.19,bv=.01)]
        O+= [prof('stab',[(-7.0,2.62),(-7.55,2.62),(-7.6,2.66),(-7.0,2.68)],1.35,PA,.012,x=s*.86),cyl('nw',(s*.03,4.0,.33),(s*.20,4.0,.33),.30,RB,24,bv=.05),box('ant',(s*1.05,-2.9,1.55),(.02,.35,.02),DK,.004)]
    O+= [loft('dog',[ring(1.6,.30,.25,3.40),ring(1.0,.46,.36,3.44),ring(.2,.50,.42,3.46),ring(-.9,.44,.38,3.36),ring(-2.2,.26,.26,3.12),ring(-3.2,.06,.08,2.92)],PA),cyl('nl',(0,4.0,.4),(0,4.0,1.0),.055,DK,14),prof('fin',[(-7.7,2.45),(-8.35,2.45),(-9.15,4.35),(-8.65,4.42),(-8.20,3.4),(-7.4,2.88)],.16,PA,.03,seg=3),prof('skid',[(-6.7,2.15),(-7.6,1.75),(-7.7,1.80),(-6.9,2.28)],.05,DK,.01),cyl('mast',(0,.55,3.6),(0,.55,4.12),.12,DK,20),cyl('trm',(.10,-8.78,3.98),(.34,-8.78,3.98),.09,DK,16,bv=.01),cyl('hoist',(1.35,2.1,3.05),(1.35,1.55,3.05),.12,DK,16,bv=.02),box('hb',(1.15,1.85,3.05),(.5,.10,.10),PA,.01)]
    hx=join(O,'heli')
    H=[cyl('hub',(0,0,-.10),(0,0,.16),.26,DK,24,bv=.03),cyl('cap',(0,0,.14),(0,0,.24),.12,DK,18,bv=.02)]
    for k in range(5):
        a=2*math.pi*k/5; rm=Matrix.Rotation(a,4,'Z'); bl=[]
        n=[(.055,-.0),(.02,.030),(-.12,.034),(-.45,.0),(-.12,-.012),(.02,-.018)]
        rg=[[(p[0]+.10,r,p[1]+z) for p in n] for r,z in ((.95,.05),(3.0,.03),(5.5,-.06),(8.2,-.26))]; b=loft('bl',rg,DK); g=box('grip',(0,.55,.03),(.14,.80,.09),DK,.02); l=cyl('damp',(.18,.25,.05),(.16,.80,.05),.03,DK,10)
        for o in (b,g,l): apply(o); apply_loc(o); o.data.transform(rm); H.append(o)
    rot=join(H,'rotor'); apply_loc(rot)
    Q=[cyl('th',(-.05,0,0),(.08,0,0),.10,DK,16,bv=.01)]
    for k in range(4):
        b=box('tb',(.02,0,.72),(.022,.17,1.15),DK,.008); apply(b); apply_loc(b); b.data.transform(Matrix.Rotation(k*math.pi/2,4,'X')); Q.append(b)
    tr=join(Q,'tail_rotor'); apply_loc(tr)
    bake([hx,rot,tr],'heli',2048,.002); rot.location=(0,.55,4.10); tr.location=(.36,-8.78,3.98); export('heli',[hx,rot,tr]); preview('heli',(-9.5,10.5,2.6),(0,-1.2,2.2),38); preview('heli_b',(8.0,3.5,2.2),(0,0,2.0),35)
