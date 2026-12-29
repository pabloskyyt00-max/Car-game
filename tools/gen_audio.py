"""Síntesis del sonido: pulsos de escape por cilindro -> resonador de colector y escape -> saturación. Bucles sin costura por régimen."""
import numpy as np, os, sys, json, wave
from scipy.signal import lfilter, butter, sosfilt, fftconvolve
SR=44100; R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/assets/audio/'
def wav(n,a):
    a=np.clip(a,-1,1); 
    with wave.open(R+n,'wb') as f: f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes((a*32000).astype(np.int16).tobytes())
ONLY=set(sys.argv[1:])      # sin argumentos, todo; con nombres, solo esos bancos de motor
def bank(name,cyl,offs,pipe,rpms,rough,bright,seed=0,knock=0.,sharp=1.,whine=0.):
    if ONLY and name not in ONLY: return
    r=np.random.default_rng(seed); amp=1+r.normal(0,rough,cyl); jit=r.normal(0,rough*.012,cyl); info=[]
    for rpm in rpms:
        for load in ('on','off'):
            cyc=120./rpm; nc=max(4,int(round(1.3/cyc))); n=int(round(nc*cyc*SR)); T=n/SR/nc; t=np.arange(n)/SR; x=np.zeros(n)
            hi=load=='on'; dur=.0036*(3500/rpm)**.45*(1 if hi else .8)/sharp
            for c in range(nc):
                for k in range(cyl):
                    t0=(c+offs[k]+jit[k])*T; a=amp[k]*(1+r.normal(0,.03 if hi else .22)); d=((t-t0)%(n/SR)); m=d<dur*6; e=d[m]/dur; x[m]+=a*(e*np.exp(1-e*1.9)*np.cos(e*2.1)*2.)*(1 if hi else .42)
            noise=r.normal(0,1,n); env=np.abs(x); x+=noise*env*(.16 if hi else .10)
            X=np.fft.rfft(x); f=np.fft.rfftfreq(n,1/SR); H=np.zeros(len(f),complex)
            for L,g in pipe:                                      # tubos abiertos: resonancias y reflexiones
                d_=2*L/500.; H+=g/(1+.62*np.exp(-2j*np.pi*f*d_)*np.exp(-f/3800))
            H*=1/(1+(f/(2300*bright*(1.15 if hi else .6)*(.6+rpm/9000)))**2)**.75; H*=(f/(f+38)); H*=1+1.2*np.exp(-((f-155)/60)**2)
            mech=r.normal(0,1,n); M=np.fft.rfft(mech); M*=np.exp(-((f-rpm/60*22)/140)**2)*.5+np.exp(-((f-3300)/1500)**2)*.10
            y=np.fft.irfft(X*H,n); y/=np.sqrt((y**2).mean()); mk=np.fft.irfft(M,n); mk/=np.sqrt((mk**2).mean())+1e-9
            y=y+mk*(.045+.05*rpm/8000)
            if knock:                                             # golpeteo de la combustión diésel
                K=np.fft.rfft(r.normal(0,1,n)*np.roll(np.minimum(env,2.)**2,int(.0006*SR))); K*=np.exp(-((f-2100)/900)**2)+.5*np.exp(-((f-4300)/900)**2); kn=np.fft.irfft(K,n); y=y+kn/(np.sqrt((kn**2).mean())+1e-9)*knock*(1 if hi else .7)*(1500/(1500+max(0,rpm-1200)))
            if whine:                                             # compresor de lóbulos: vueltas del cigüeñal x polea x lóbulos
                w=max(1,int(round(whine*4*rpm/60*n/SR)))/n; q=np.arange(n)*w*2*np.pi; y=y+(np.sin(q)+.45*np.sin(2*q+.7)+.2*np.sin(3*q))*(.42 if hi else .12)*(rpm/max(rpms))**.6
            y=np.tanh(y*(1.05 if hi else .7))*.62; y-=y.mean(); y*=(.62+.38*rpm/max(rpms))*(1 if hi else .55)
            fn=f'{name}_{int(rpm)}_{load}.wav'; wav(fn,y); info.append([fn,int(rpm),load])
    json.dump(dict(rpms=[int(v) for v in rpms]),open(R+name+'.json','w'))
    return info
# V8 de cigüeñal plano: encendidos equiespaciados, alternando bancadas
bank('v8_flatplane',8,np.arange(8)/8.,[(.62,1.),(1.9,.75),(2.6,.4)],[900,1700,2700,3900,5200,6600,8200],.055,1.25,1)
E=lambda n:np.arange(n)/n
def desig(n,pat,d): return E(n)+np.array([d*(c=='R') for c in pat])/n      # bancadas con colectores de distinta longitud: el pulso de una llega tarde
bank('i3_12',3,E(3),[(.95,1.),(2.9,.8),(3.6,.5)],[850,1500,2300,3200,4200,5200,6100],.05,.62,31)
bank('i4_24',4,E(4),[(.72,1.),(2.3,.7),(3.1,.4)],[800,1600,2600,3700,4900,6100,7200],.04,.95,32)
bank('i4_turbo',4,E(4),[(.55,1.),(2.6,.9),(3.4,.6)],[850,1600,2500,3500,4600,5800,6900],.05,.74,33)
bank('i4_clasico',4,E(4),[(.80,1.),(1.7,.9),(2.4,.7)],[900,1500,2200,3100,4100,5200,6300],.12,1.05,34)
bank('v8_cruzado',8,desig(8,'LRRLRLLR',.38),[(.85,1.),(2.2,1.),(3.1,.7)],[750,1300,2000,2900,3900,4900,5900],.10,.80,35)
bank('h4_turbo',4,desig(4,'LRLR',.30),[(1.15,1.),(2.5,.9),(3.3,.5)],[900,1700,2700,3800,5000,6300,7600],.09,.82,36)
bank('i6_turbo',6,E(6),[(.60,1.),(2.7,.8),(3.8,.5)],[700,1300,2100,3100,4200,5400,6600],.035,.80,37)
bank('v6_35',6,desig(6,'LRLRLR',.12),[(.70,1.),(2.6,.8),(3.5,.6)],[700,1400,2300,3300,4400,5500,6700],.05,.78,38)
bank('v12_63',12,E(12),[(.55,1.),(1.6,.8),(2.4,.4)],[900,1800,2900,4200,5600,7100,8600],.03,1.35,39)
bank('i4_carreras',4,E(4),[(.62,1.),(1.25,.8)],[1000,1900,3000,4300,5700,7100,8500],.06,1.45,40)
bank('h6_carreras',6,E(6),[(.58,1.),(1.10,.9)],[1200,2100,3300,4700,6100,7500,8900],.05,1.60,41)
bank('i4_16v',4,E(4),[(.66,1.),(1.9,.9),(2.7,.5)],[900,1700,2700,3800,4900,6000,7100],.055,1.12,42)
bank('i4_rally',4,E(4),[(.45,1.),(1.5,1.),(1.9,.5)],[1300,2200,3300,4400,5500,6600,7700],.13,1.20,43)
bank('i4_diesel',4,E(4),[(.90,1.),(3.0,.9),(3.9,.7)],[750,1200,1800,2500,3200,3900,4600],.07,.46,44,knock=.30)
bank('i3_kei',3,E(3),[(.50,1.),(2.0,.8),(2.6,.5)],[950,1800,2900,4100,5300,6500,7700],.06,.80,45)
bank('rotativo',4,E(4),[(.40,1.),(2.2,1.),(3.0,.4)],[900,1800,3000,4300,5600,6900,8200],.15,1.75,46,sharp=1.7)
bank('h6_turbo',6,desig(6,'LRLRLR',.10),[(.55,1.),(1.6,.9),(2.2,.5)],[800,1600,2700,3900,5100,6300,7500],.045,.98,47)
bank('v6_biturbo',6,desig(6,'LRLRLR',.20),[(.60,1.),(2.1,.9),(3.0,.6)],[700,1500,2500,3700,4900,6100,7300],.055,.92,48)
bank('v6_carreras',6,desig(6,'LRLRLR',.24),[(.45,1.),(1.05,.9)],[1200,2200,3400,4700,6000,7300,8600],.07,1.50,49)
bank('v8_biturbo',8,desig(8,'LRRLRLLR',.17),[(.70,1.),(2.4,1.),(3.2,.6)],[650,1300,2200,3300,4500,5700,6900],.05,.78,50)
bank('v8_americano',8,desig(8,'LRRLRLLR',.34),[(.80,1.),(2.0,1.),(2.8,.6)],[600,1300,2200,3300,4600,5900,7300],.08,1.02,51)
bank('v8_carreras',8,desig(8,'LRRLRLLR',.40),[(.85,1.),(1.30,1.)],[1100,2200,3500,4900,6200,7500,8800],.09,1.62,52)
bank('v10_52',10,desig(10,'LRLRLRLRLR',.14),[(.58,1.),(1.7,.8),(2.3,.4)],[950,1900,3100,4400,5800,7200,8600],.045,1.42,53)
bank('v12_biturbo',12,E(12),[(.70,1.),(2.8,.7),(3.7,.5)],[600,1100,1800,2700,3700,4800,5900],.025,.52,54)
bank('v12_clasico',12,desig(12,'LRLRLRLRLRLR',.10),[(.75,1.),(1.5,.9),(2.2,.6)],[900,1700,2700,3900,5200,6600,8000],.085,1.08,55)
def ebank(name,rpms,parts,seed):
    """Motor eléctrico: órdenes del estátor y del engranaje, con el silbido del inversor. Bucles de un número entero de vueltas."""
    if ONLY and name not in ONLY: return
    r=np.random.default_rng(seed)
    for rpm in rpms:
        rev=60./rpm; nc=int(round(1.3/rev)); n=int(round(nc*rev*SR)); t=np.arange(n)/n*nc
        for load in ('on','off'):
            y=np.zeros(n)
            for o,a in parts:
                if o*rpm/60>15000: continue
                y+=a*np.sin(2*np.pi*o*t+r.uniform(0,6.28)+.25*np.sin(2*np.pi*t))/(1+(o*rpm/60/3200)**2)**.5
            z=np.fft.rfft(r.normal(0,1,n)); f=np.fft.rfftfreq(n,1/SR); z*=np.exp(-((f-900-rpm*.12)/900)**2); z=np.fft.irfft(z,n); z/=np.sqrt((z**2).mean())
            y=y/np.sqrt((y**2).mean())*(1 if load=='on' else .55)+z*.30; y=np.tanh(y*.7)*(.18+.34*(rpm/max(rpms))**.7)*(1 if load=='on' else .7); wav(f'{name}_{int(rpm)}_{load}.wav',y)
    json.dump(dict(rpms=[int(v) for v in rpms]),open(R+name+'.json','w'))
ebank('electrico',[1500,3000,5000,7500,10000,12500,15000],[(1,.10),(4,.55),(8,1.),(11,.40),(16,.45),(24,.60),(33,.22),(48,.28)],56)
bank('h4_clasico',4,desig(4,'LRLR',.22),[(1.05,1.),(1.5,1.),(2.0,.7)],[850,1500,2300,3300,4400,5600,6900],.14,.88,60)
bank('h6_clasico',6,desig(6,'LRLRLR',.14),[(.72,1.),(1.35,.95),(1.9,.6)],[850,1600,2500,3500,4600,5700,6900],.10,1.08,61)
bank('h6_38',6,desig(6,'LRLRLR',.08),[(.60,1.),(1.25,.9),(1.7,.5)],[900,1700,2800,4000,5300,6700,8300],.05,1.34,62)
bank('i2_clasico',2,np.array([0.,.5]),[(.50,1.),(1.6,.9),(2.1,.6)],[800,1500,2500,3700,5100,6800,8800],.13,.72,63)
bank('i6_30',6,E(6),[(.72,1.),(2.3,.85),(3.2,.45)],[750,1500,2400,3500,4600,5800,7100],.035,1.06,64)
bank('i6_clasico',6,E(6),[(.80,1.),(1.9,.95),(2.7,.6)],[750,1300,2000,2900,3900,5000,6200],.09,.94,65)
bank('i6_biturbo',6,E(6),[(.52,1.),(2.2,.9),(3.0,.55)],[800,1500,2500,3700,5000,6400,7800],.05,.90,66)
bank('i6_diesel',6,E(6),[(1.00,1.),(3.2,.9),(4.2,.7)],[650,1000,1500,2100,2800,3500,4300],.06,.42,67,knock=.27)
bank('v6_clasico',6,desig(6,'LRLRLR',.28),[(.74,1.),(1.45,.95),(2.0,.6)],[950,1800,2800,4000,5200,6500,7900],.09,1.22,68)
bank('v8_clasico',8,desig(8,'LRRLRLLR',.42),[(.95,1.),(1.75,1.),(2.6,.8)],[650,1200,1900,2700,3600,4700,6000],.13,.84,69)
bank('v8_na',8,desig(8,'LRRLRLLR',.24),[(.68,1.),(2.0,.9),(2.8,.5)],[700,1500,2500,3700,5000,6300,7600],.055,1.10,70)
bank('v8_plano',8,desig(8,'LRLRLRLR',.05),[(.48,1.),(1.25,.9),(1.7,.5)],[1000,2000,3300,4800,6300,7900,9600],.07,1.46,71)
bank('v10_84',10,desig(10,'LRLRLRLRLR',.30),[(.90,1.),(2.0,1.),(2.9,.6)],[650,1300,2100,3000,4000,5100,6300],.09,.90,72)
bank('v10_carreras',10,desig(10,'LRLRLRLRLR',.06),[(.40,1.),(.95,.9)],[1800,3200,5000,6900,8700,10400,12000],.05,1.85,73)
bank('v12_65',12,desig(12,'LRLRLRLRLRLR',.05),[(.60,1.),(1.3,.9),(1.9,.5)],[850,1700,2700,3900,5200,6500,7800],.05,1.22,74)
ebank('electrico_agudo',[1500,3500,6000,8500,11000,13000,15000],[(1,.06),(6,.45),(12,1.),(18,.55),(23,.40),(36,.50),(54,.22)],75)
ebank('electrico_grave',[1200,2800,4800,7000,9500,12000,14000],[(1,.22),(3,.70),(6,1.),(9,.60),(13,.35),(24,.30),(36,.12)],76)
# compresor volumétrico: sobre el V8, el silbido de los lóbulos, ligado al régimen
bank('v8_compresor',8,desig(8,'LRRLRLLR',.30),[(.78,1.),(2.1,1.),(2.9,.6)],[600,1300,2200,3200,4400,5600,6800],.07,.96,77,whine=2.4)
# cinco en línea: cinco encendidos por ciclo, ni par ni impar, con su gorgorito
bank('i5_turbo',5,E(5),[(.52,1.),(2.0,1.),(2.9,.6)],[850,1600,2600,3700,4900,6100,7300],.075,.92,78)
bank('i5_clasico',5,E(5),[(.78,1.),(1.8,.95),(2.6,.6)],[800,1500,2300,3300,4400,5500,6700],.06,1.02,79)
# uve de cuatro: el clásico enciende a intervalos iguales con una bancada más larga; los de 90 grados, a trompicones (180-270-180-90 y 90-270-90-270)
bank('v4_clasico',4,desig(4,'LRRL',.46),[(1.00,1.),(1.6,.95),(2.3,.7)],[800,1400,2200,3100,4100,5100,6200],.12,.78,80)
bank('v4_agudo',4,np.array([0,180,450,630])/720.,[(.38,1.),(.95,.9)],[1500,3000,4800,6900,9000,11200,13500],.05,1.70,81)
bank('v4_turbo',4,np.array([0,90,360,450])/720.,[(.46,1.),(1.5,.95),(2.1,.6)],[1200,2200,3400,4700,6100,7500,9000],.09,1.05,82)
# Motos: cada una con su orden de encendido (V4 a pares, bicilíndrico a 270°, V a 45° y a 75°, bóxer, mono y dos tiempos)
bank('m_i4',4,E(4),[(.42,1.),(1.05,.95),(1.4,.4)],[1300,2800,4800,7000,9400,11800,14000],.045,1.70,90)
bank('m_v4',4,np.array([0,90,290,380])/720.,[(.46,1.),(1.00,.95),(1.5,.4)],[1250,2800,4800,7000,9400,11800,14200],.07,1.45,91)
bank('m_boxer',2,np.array([0.,.5]),[(.80,1.),(1.5,.9),(2.0,.5)],[1050,1900,2900,4200,5700,7300,9000],.08,.92,92)
bank('m_v45',2,np.array([0,315])/720.,[(1.05,1.),(1.7,1.),(2.3,.7)],[800,1300,2000,2800,3800,5000,6500],.12,.72,93)
bank('m_i3',3,E(3),[(.48,1.),(1.15,.95),(1.6,.4)],[1200,2400,3900,5500,7300,9200,11000],.06,1.35,94)
bank('m_p2',2,np.array([0,270])/720.,[(.62,1.),(1.30,.95),(1.8,.5)],[950,1700,2700,3900,5200,6600,8000],.08,.98,95)
bank('m_scooter',1,np.array([0.]),[(.70,1.),(1.5,.7)],[1600,2600,3700,5000,6400,7800,9000],.06,.50,96)
bank('m_mono',1,np.array([0.]),[(.60,1.),(1.10,1.)],[1600,2600,3900,5400,7200,9200,11200],.10,1.10,97)
bank('m_2t',2,np.array([0.,.5]),[(.30,1.),(.62,.9)],[2200,3800,5600,7600,9600,11400,13000],.09,1.90,98,sharp=1.8)
bank('m_i6',6,E(6),[(.62,1.),(1.5,.8),(2.1,.4)],[850,1700,2700,3900,5300,6900,8300],.03,.95,99)
bank('m_v75',2,np.array([0,285])/720.,[(.70,1.),(1.25,1.),(1.7,.5)],[1200,2200,3400,4900,6600,8400,10200],.09,1.15,100)
if ONLY: print(len(ONLY),'bancos'); sys.exit()
def loopn(n,seed,f0,f1,order=2):
    r=np.random.default_rng(seed); N=int(n*SR); X=np.fft.rfft(r.normal(size=N)); f=np.fft.rfftfreq(N,1/SR); H=1/(1+(f0/np.maximum(f,1))**(2*order))**.5/(1+(f/f1)**(2*order))**.5; y=np.fft.irfft(X*H,N); return y/np.abs(y).max()
def fm(n,parts,seed,depth):
    r=np.random.default_rng(seed); N=int(n*SR); y=np.zeros(N); t=np.arange(N)/SR
    for f,a in parts:
        F=np.fft.rfft(r.normal(size=N)); q=np.fft.rfftfreq(N,1/SR); m=np.fft.irfft(F*(q<38)*(q>.5),N); m/=np.abs(m).max(); f=round(f*n)/n; y+=a*np.sin(2*np.pi*f*t+m*depth*(f/900))
    return y
sq=fm(2.,[(720,1),(905,.7),(1110,.5),(1480,.35),(1835,.25),(2250,.18)],5,7.)+.45*loopn(2.,6,600,2600)*2; wav('tyre_squeal.wav',np.tanh(sq*.55)*.6)
wav('tyre_scrub.wav',loopn(2.,8,160,900)*.8); wav('wind.wav',loopn(3.,9,120,700,1)*.8); wav('road.wav',loopn(2.,10,60,330)*.9); g=loopn(2.,11,500,5000,1); r=np.random.default_rng(12); imp=np.zeros(len(g)); imp[r.integers(0,len(g),900)]=r.uniform(.2,1,900); wav('gravel.wav',np.tanh(fftconvolve(np.r_[imp,imp],r.normal(size=260)*np.exp(-np.arange(260)/45.))[len(g):2*len(g)]*.8+g*.25)*.7)
wav('rain.wav',loopn(3.,13,900,8000,1)*.55); ph=np.arange(int(2*SR))/(2.*SR); w=2/np.pi*np.arctan(np.tan(np.pi*ph*((80*4*2)))); wav('kerb.wav',np.tanh((loopn(2.,14,70,420)*2)*(1+.9*np.sign(np.sin(2*np.pi*ph*2*28))))*.6)
cr=np.zeros(int(6*SR)); r=np.random.default_rng(15); t=np.arange(len(cr))/SR
for q in range(90):
    f=r.uniform(170,520); a=r.uniform(.2,1); ph=r.uniform(0,6.28); vib=np.sin(2*np.pi*round(r.uniform(3,6)*6)/6*t+ph)*r.uniform(1,4); e=.5+.5*np.sin(2*np.pi*r.integers(1,5)/6*t+ph); f=round(f*6)/6
    for h,b in ((1,1),(2,.6),(3,.35)): cr+=a*b*e*np.sin(2*np.pi*f*h*t+vib*h+ph*h)
wav('crowd.wav',np.tanh(cr/np.abs(cr).max()*1.6+loopn(6.,16,300,1800)*.5)*.6)
def hit(n,dur,f,seed,tone=()):
    r=np.random.default_rng(seed); N=int(dur*SR); t=np.arange(N)/SR; y=r.normal(size=N)*np.exp(-t/(dur*.13)); y=lfilter(*butter(2,f/(SR/2)),y); y/=np.abs(y).max()
    for fr,a,d in tone: y+=a*np.sin(2*np.pi*fr*t)*np.exp(-t/d)
    y*=np.minimum(1,t/.001); wav(n,np.tanh(y*1.3)*.85)
hit('impact_soft.wav',.5,700,20,((70,.8,.09),)); hit('impact_hard.wav',1.1,2600,21,((55,1.,.14),(310,.35,.2),(845,.22,.25),(1420,.15,.2))); hit('shift.wav',.16,1900,22,((130,.7,.03),)); hit('bump.wav',.25,420,23,((60,.9,.06),))
t=np.arange(int(.09*SR))/SR; wav('ui_move.wav',np.sin(2*np.pi*1150*t)*np.exp(-t/.014)*.35); wav('ui_ok.wav',(np.sin(2*np.pi*720*t)+np.sin(2*np.pi*1080*t))*np.exp(-t/.025)*.3)
t=np.arange(int(.35*SR))/SR; wav('light_on.wav',np.sin(2*np.pi*620*t)*np.exp(-t/.16)*.5*np.minimum(1,t/.003)); t=np.arange(int(1.1*SR))/SR; wav('light_go.wav',np.sin(2*np.pi*1240*t)*np.exp(-t/.5)*.5*np.minimum(1,t/.003))
t=np.arange(int(.5*SR))/SR; wav('backfire.wav',np.tanh(np.random.default_rng(3).normal(size=len(t))*np.exp(-t/.03)*1.5+np.sin(2*np.pi*95*t)*np.exp(-t/.05)*1.5)*.7)
t=np.arange(int(2*SR))/SR; w_=loopn(2.,50,3800,9000)*.55+.35*np.sin(2*np.pi*5200*t)+.12*np.sin(2*np.pi*7800*t); wav('turbo.wav',w_*.6)
t=np.arange(int(.45*SR))/SR; n_=np.random.default_rng(51).normal(size=len(t)); b_,a_=butter(2,[1500/(SR/2),7000/(SR/2)],'band'); wav('blowoff.wav',np.tanh(lfilter(b_,a_,n_)*2.2)*np.exp(-t/.11)*np.minimum(1,t/.008)*(1+.5*np.sin(2*np.pi*34*t*np.exp(-t*2)))*.6)
print(len(os.listdir(R)),'sonidos')
t=np.arange(int(.75*SR))/SR; env=np.minimum(1,t/.02)*np.minimum(1,(.75-t)/.07); sq=lambda f:sum(np.sin(2*np.pi*f*k*t)/k*(.55 if k%2 else .8) for k in range(1,12)); b_,a_=butter(2,[350/(SR/2),4200/(SR/2)],'band'); wav('horn.wav',np.tanh(lfilter(b_,a_,sq(415)+sq(523))*.9)*env*.7)      # claxon de dos tonos
t=np.arange(int(.9*SR))/SR; wav('prize.wav',sum(np.sin(2*np.pi*f*(t-d))*np.exp(-(t-d)/.22)*(t>d) for f,d in ((784,0),(988,.09),(1319,.18)))*.28)
