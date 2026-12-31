"""Radio and shouted lines, spoken by Kokoro-82M (Apache-2.0), then treated as radio or open-air voice.
Usage: <python with kokoro_onnx> tools/gen_voice.py MODEL.onnx VOICES.bin"""
import sys,os,numpy as np,wave
from kokoro_onnx import Kokoro
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','audio','vo'); os.makedirs(OUT,exist_ok=True)
K=Kokoro(sys.argv[1],sys.argv[2]); R=np.random.default_rng(5)
# speaker: voice, speed, pitch, treatment
S={'cmd':('bm_george',1.08,.97,'radio'),'voss':('am_fenrir',1.18,.95,'open'),'dek':('af_kore',1.16,1.0,'open'),'pilot':('am_michael',1.16,.98,'radio'),'res':('am_eric',1.0,1.0,'open'),
   'en1':('am_onyx',1.22,.88,'open'),'en2':('am_puck',1.25,.86,'open')}
L={
'm1_intro':('cmd',"Anvil, this is Overwatch. Recon team Sable went silent in the village forty minutes ago. Find them."),
'm1_road':('voss',"Road's quiet. Too quiet. Keep to the treeline."),
'm1_shots':('dek',"Shots, north side. Somebody is still fighting in there."),
'm1_village':('cmd',"Anvil, expect militia in the houses. Check every building."),
'm1_found':('res',"Friendlies! Don't shoot. They took the compound. Comms are down across the whole valley."),
'm1_sable':('voss',"Overwatch, we have Sable. Two alive. Sending them south."),
'm1_counter':('dek',"Contact! They're coming back, from the east road!"),
'm1_done':('cmd',"Good work, Anvil. Without comms I can't get anyone out. You're going to that compound."),
'm2_intro':('cmd',"Weather's closing in. You'll lose me inside the wire. Restore power, then the tower."),
'm2_gen':('voss',"Generator first. No power, no radio."),
'm2_fuel':('dek',"Tank's dry. There has to be fuel in one of these warehouses."),
'm2_on':('voss',"She's running! Lights are on. So now they know we're here."),
'm2_relay':('dek',"Relay's in the control room. Get on it, we'll hold them off."),
'm2_up':('cmd',"Anvil, I read you. Signal is good. Every unit in the valley can hear me now."),
'm2_done':('cmd',"Extraction is inbound to the north field. Move now."),
'm3_intro':('cmd',"Anvil, hold the landing zone. Bird is six minutes out. They're throwing everything at you."),
'm3_dig':('voss',"Get on the sandbags. Watch the treeline."),
'm3_w1':('dek',"Movement, east! Here they come!"),
'm3_w2':('voss',"They're flanking south! Shift, shift!"),
'm3_w3':('dek',"They're all over us! Pick your shots!"),
'm3_near':('pilot',"Anvil, this is Hawk Two One. Two minutes. Keep that field clear."),
'm3_smoke':('pilot',"I see your smoke. Coming in hot."),
'm3_board':('pilot',"Wheels down! Get on! Go, go, go!"),
'm3_done':('cmd',"Anvil is out. Well done. Blackridge is behind you."),
'sk_intro':('cmd',"Anvil, enemy patrols across the valley. Weapons free."),
'sk_wave':('cmd',"More of them moving on your position."),
'fail_sq':('cmd',"Anvil, respond. Anvil, do you copy?"),
}
for who in ('voss','dek'):
    for k,t in {'contact':"Contact front!",'contact2':"Enemy, in the open!",'reload':"Reloading!",'cover':"Moving to cover!",'down':"One down.",'down2':"Got him.",'hit':"I'm hit!",'medic':"I'm down! I need help here!",'follow':"On you.",'hold':"Holding here.",'move':"Moving up.",'supp':"Suppressing!",'nade':"Frag out!",'inc':"Grenade! Get down!",'clear':"Clear.",'thanks':"I'm good. Thanks.",'pdown':"You're bleeding! Get to cover!"}.items(): L[f'{who}_{k}']=(who,t)
for who in ('en1','en2'):
    for k,t in {'contact':"There! They're over there!",'contact2':"I see them!",'reload':"I'm out! Reloading!",'flank':"Go around! Go around them!",'supp':"Keep their heads down!",'hit':"I'm hit!",'down':"Man down! Man down!",'nade':"Grenade!",'fall':"Fall back! Fall back!",'susp':"Did you hear that?",'susp2':"Something moved over there.",'lost':"Where did they go?",'search':"Spread out. Find them.",'adv':"Push up! Push!"}.items(): L[f'{who}_{k}']=(who,t)
def fft_eq(x,sr,pts):
    F=np.fft.rfft(x);f=np.fft.rfftfreq(len(x),1/sr);g=np.interp(np.log10(np.maximum(f,1)),np.log10([p[0] for p in pts]),[p[1] for p in pts]);return np.fft.irfft(F*10**(g/20),len(x))
for name,(who,text) in L.items():
    v,sp,pit,kind=S[who]; x,sr=K.create(text,voice=v,speed=sp/pit,lang='en-gb' if v[0]=='b' else 'en-us'); x=np.asarray(x,'f8')
    n=int(len(x)/pit); x=np.interp(np.linspace(0,len(x)-1,n),np.arange(len(x)),x); x/=abs(x).max()+1e-9
    if kind=='radio':
        x=fft_eq(x,sr,[(20,-60),(280,-30),(480,0),(2600,4),(3300,-6),(4300,-50),(12000,-70)]); x=np.tanh(x/abs(x).max()*3.2)*.8
        pad=int(.16*sr); y=np.zeros(len(x)+pad*2+int(.1*sr)); y[pad:pad+len(x)]=x; h=fft_eq(R.standard_normal(len(y)),sr,[(20,-50),(500,-6),(2500,0),(4500,-40),(12000,-60)]); y+=h/abs(h).max()*.055
        c=int(.035*sr); y[:c]+=h[:c]/abs(h).max()*.5; e=int(.11*sr); y[-e:]=h[-e:]/abs(h).max()*.42*np.linspace(1,.3,e); x=y
    else:
        x=np.tanh(fft_eq(x,sr,[(20,-40),(140,-8),(400,0),(2000,3.5),(4000,3),(9000,-3),(12000,-10)])*1.9)
        ir=np.zeros(int(.5*sr)); ir[0]=1
        for t,a in ((.019,.16),(.043,.12),(.071,.09),(.118,.07)): ir[int(t*sr)]+=a
        t=np.arange(len(ir))/sr; ir+=R.standard_normal(len(ir))*np.exp(-t*13)*.010; N=len(x)+len(ir); x=np.fft.irfft(np.fft.rfft(x,N)*np.fft.rfft(ir,N),N)
    x=x/abs(x).max()*.88; w=wave.open(f'{OUT}/{name}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
import json; json.dump({k:v[1] for k,v in L.items()},open(OUT+'/lines.json','w'),indent=0); print('voice lines',len(L))
