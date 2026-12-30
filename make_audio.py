# Генерує всі звуки гри: python3 make_audio.py game/audio
import math,random,wave,array,sys
R=22050; O=sys.argv[1]; random.seed(13); T=2*math.pi
def save(n,s,peak=.8):
    m=max(abs(x) for x in s) or 1
    a=array.array('h',(int(x/m*peak*32767) for x in s))
    with wave.open(f'{O}/{n}.wav','wb') as w: w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes(a.tobytes())
def N(t): return int(R*t)
def noise(t): return [random.uniform(-1,1) for _ in range(N(t))]
def lp(s,k):
    y=0;o=[]
    for x in s: y+=k*(x-y);o.append(y)
    return o
def hp(s,k): return [a-b for a,b in zip(s,lp(s,k))]
def mix(*L):
    o=[0.0]*max(p+len(s) for p,s in L)
    for p,s in L:
        for i,x in enumerate(s): o[p+i]+=x
    return o
def tone(f,t,d,sq=0,a=.003): 
    o=[]
    for i in range(N(t)):
        x=math.sin(T*f*i/R)
        if sq: x=math.tanh(x*sq)
        o.append(x*min(1,i/R/a)*math.exp(-i/R*d)*min(1,(t-i/R)/.01))
    return o
def env(s,d): return [x*math.exp(-i/R*d) for i,x in enumerate(s)]
def loop(s,t=1.):
    n=N(t);b=s[:-n]
    for i in range(n): k=i/n;b[i]=s[i]*math.sqrt(k)+s[len(s)-n+i]*math.sqrt(1-k)
    return b
save('card',env(hp(lp(noise(.09),.5),.15),45),.5)
save('hold',mix((0,tone(190,.07,50,3)),(N(.02),env(lp(noise(.05),.5),80))),.5)
save('press',mix((0,env(lp(noise(.12),.35),45)),(0,tone(95,.12,28,2))),.6)
save('tick',tone(620,.12,28,1.6),.4)
save('coin',mix(*[(N(p),[a*.5 for a in tone(f,.35,14)]) for p,f in((0,2100),(0,3170),(.06,2500),(.06,3900))]),.35)
save('win',mix(*[(N(.09*i),tone(f,.4,8,1.5)) for i,f in enumerate((392,494,587,784))]),.5)
save('big',mix(*[(N(.1*i),mix((0,tone(f,.8,4,2)),(0,tone(f*1.5,.8,5)))) for i,f in enumerate((262,330,392,523,659,784,1047,1319))]),.65)
save('evil',[math.tanh(2*x) for x in mix((0,[sum(math.sin(T*f*(1-.12*i/R)*i/R) for f in(55,58.3,82.5,110.7))*min(1,i/R*4)*math.exp(-i/R*1.1) for i in range(N(3))]),(0,[x*2 for x in env(lp(noise(3),.05),1.5)]))],.9)
save('hatch',mix((0,env(lp(noise(1.6),.25),4)),(0,tone(62,1.6,4,3)),(0,tone(410,1.2,6)),(N(.25),env(noise(.4),16)),(0,tone(733,.9,8))),.9)
save('talk',[math.tanh(2.2*sum(math.sin(T*150*h*i/R)*w for h,w in((1,.5),(2,.35),(4,.45),(5,.3),(8,.12))))*math.sin(math.pi*min(1,i/N(.085)))**.7 for i in range(N(.085))],.45)
f=lp(noise(4),.12);save('fall',[x*(i/len(f))**1.3*4+.25*math.sin(T*(170-26*i/R)*i/R)*(i/len(f)) for i,x in enumerate(f)],.8)
s=noise(9);b=lp(lp(s,.03),.05)
save('hum',loop([x*3+.12*math.sin(T*50*i/R)+.07*math.sin(T*100*i/R)+.03*math.sin(T*150*i/R) for i,x in enumerate(b)]),.45)
# музика: повільний похмурий дрон із піаніно
A=55;seg=6;ch=[(A,A*1.5,A*2.4),(A,A*1.6,A*2.378),(A*.89,A*1.335,A*2.14),(A*.944,A*1.414,A*2.245)]
L=N(seg*4);o=[0.0]*L
for c,fs in enumerate(ch):
    for f in fs:
        for det in(-.4,.35):
            n=N(seg*1.4);p=random.random()*T
            for i in range(n):
                x=T*(f+det)*i/R+p;o[(N(seg*c)+i)%L]+=math.sin(math.pi*i/n)**1.3*(math.sin(x)+.3*math.sin(2*x)+.12*math.sin(3*x))
    for k in range(3):
        f=random.choice(fs)*random.choice((4,4,8));b0=N(seg*c+k*2+random.choice((0,.5,1)))
        for i in range(N(3)): o[(b0+i)%L]+=1.0*(math.sin(T*f*i/R)+.4*math.sin(T*f*2.01*i/R))*math.exp(-i/R*1.7)*min(1,i/90)
save('music',o,.5)
# серце: два глухі удари; без шуму, тож інших звуків не змінює
save('beat',mix((0,tone(58,.22,17,0,.008)),(0,tone(41,.26,13,0,.012)),(N(.24),[x*.65 for x in tone(52,.24,18,0,.008)])),.85)
