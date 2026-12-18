import math,random,array,wave
from pathlib import Path
def audio(path,k,dur,j):
 rng=random.Random(332+j+sum(map(ord,k)))
 w=44100
 frames=array.array("h")
 phase=noise=0
 sin=math.sin
 for i in range(round(w*dur)):
  t=i/w;u=t/dur
  env=min(1,t*40,(dur-t)*12)
  raw=rng.uniform(-1,1);noise=noise*.8+raw*.2
  f={"ScreamerIdle":69,"ScreamerCharge":107+210*u,"ScreamerRoar":300+130*sin(u*4)-110*u,"Ring":3040,"Static":42,"Heart":54,"Cough":122,"NightSiren":62+26*u,"Jet":60+90*u,"TerminalClick":820,"Siren":430+210*sin(6*t),"SampleBeep":1150,"SampleSpoiled":500-380*u,"DropPod":520-470*u}.get(k,130)
  phase+=math.tau*f*(1+j*.029+.018*sin(33*t))/w
  x=sin(phase)+.27*sin(2*phase)
  if k=="ScreamerIdle": x=(.34*x+noise*1.6)*(.25+.75*max(0,sin(23*t+j))**8)
  elif k=="ScreamerCharge": x=(noise*1.9+.3*x+.12*sin(5*phase))*(.21+.79*u)*(.8+.2*sin(t*24))
  elif k=="ScreamerRoar": x=math.tanh((sin(phase+sin(93*t))+.55*sin(phase*2.013)+.25*sin(phase*4.3)+noise)*2)*(.91-.5*u)+raw*.16
  elif k=="Ring":x*=.32*(1-u)
  elif k=="Static":x=noise*1.45+.08*raw
  elif k=="Cough":x=(noise*2+x*.46)*max(0,sin(u*10))
  elif k=="Heart":x*=max(0,sin(t*18))**4
  elif k=="Jet":x=(.65*x+noise*2)*u
  elif k=="DropPod":x=x*.55+noise*max(.1,2-abs(u-.76)*9)
  elif k=="NightSiren":x=.56*x+.32*sin(phase*1.035)+noise*.6
  frames.append(int(19000*env*max(-1,min(1,x))))
 with wave.open(str(path),"wb") as wv:
  wv.setparams((1,2,w,0,"NONE","NONE"));wv.writeframes(frames.tobytes())
def sounds(media):
 folder=media/"sound";folder.mkdir(exist_ok=True)
 txt="module Base\n{\n"
 for k,d in dict(ScreamerIdle=1.6,ScreamerCharge=2.5,ScreamerRoar=1.95,Heart=.69,Ring=4,Static=1.3,Jet=3,Cough=.77,NightSiren=3.5,TerminalClick=.095,Siren=3,DropPod=1.6,SampleBeep=.18,SampleSpoiled=.85).items():
  txt+=f"    sound DQ_{k}\n    {{\n        category = DeadQuota,\n"
  for j in range(4 if k.startswith("Screamer") else 1):
   name=f"DQ_{k}{j or ''}.wav"
   audio(folder/name,k,d,j)
   txt+="        clip\n        {\n            file = media/sound/"+name+",\n            distanceMax = 85,\n        }\n"
  txt+="    }\n"
 (media/"scripts/DeadQuota_Sounds.txt").write_text(txt+"}\n")
def models(media,keys):
 folder=media/"models_X";folder.mkdir(exist_ok=True,parents=True)
 txt="module Base\n{\n"
 for k in keys:
  vertices=[];faces=[];uv=[];normals=[]
  def box(x,y,z,a,b,c,p,taper=1):
   pts=[(x+i*a*(taper if j>0 else 1),y+j*b,z+h*c*(taper if j>0 else 1)) for j in [-1,1] for h in [-1,1] for i in [-1,1]]
   for face,normal in [((0,2,3,1),(0,-1,0)),((4,5,7,6),(0,1,0)),((0,1,5,4),(0,0,-1)),((2,6,7,3),(0,0,1)),((0,4,6,2),(-1,0,0)),((1,3,7,5),(1,0,0))]:
    n=len(vertices)
    vertices.extend(pts[i] for i in face[::-1]);normals.extend([normal]*4)
    faces.extend([(n,n+1,n+2),(n+2,n+3,n)])
    uv.extend([((p+.5)/8,.5)]*4)
  if k=="Crest":
   for i in range(-3,4):
    a=abs(i)
    box(i*.073,0,.03,.063,.078,.073,1)
    box(i*.084,.09,.04,.055,.14+.03*(3-a),.05,2,.07)
    box(i*.077,.04,-.045,.04,.105,.034,1,.15)
   for i in range(4):box(0,-.08*(i+1),0,.085-i*.01,.055,.055,2,.5)
  elif k in ["BioSample","Serum","Stimulant","Suppressor"]:
   r=.012 if k=="Stimulant" else .023
   box(0,.026,0,r,r,.075,{"BioSample":3,"Serum":4,"Stimulant":5,"Suppressor":0}[k])
   for sign in (-1,1):box(0,.026,.067*sign,r+.003,r+.003,.012,0)
   if k=="Stimulant":box(0,.026,.11,.002,.002,.037,6)
  elif k=="SilentCutter":
   for i in [-1,1]:
    box(i*.031,.018,0,.014,.014,.14,3)
    box(i*.014,.018,.14,.012,.014,.041,6)
  elif k=="ScreamerGland":
   for j in [-1,0,1]:box(j*.029,.032,0,.024,.029,.045,1,.47)
  else:
   r=.21 if k=="ThermiteRig" else .087
   box(0,r*.54,0,r,r*.5,r*.72,5 if k in ["BlackBox","HotwireKit"] else 7)
   for i in [-1,1]:box(i*r*.74,r*.54,0,r*.085,r*.535,r*.755,0)
   box(0,r*1.05,0,r*.43,.01,r*.26,5 if k=="ThermiteRig" else 0)
  def seq(vals):return str(len(vals))+";\n"+",\n".join(";".join("%.6f"%v for v in row)+";" for row in vals)+";\n"
  tri=str(len(faces))+";\n"+",\n".join("3;%d,%d,%d;"%f for f in faces)+";\n"
  (folder/f"DQ{k}.x").write_text("xof 0303txt 0032\nMesh DQ"+k+" {\n"+seq(vertices)+tri+"MeshNormals {\n"+seq(normals)+tri+"}\nMeshTextureCoords {\n"+seq(uv)+"}\n}\n")
  txt+=f"    model DQ{k}\n    {{\n        mesh = DQ{k},\n        texture = DQPalette,\n        scale = 1.0,\n        static = true,\n    }}\n"
 (media/"scripts/DeadQuota_Models.txt").write_text(txt+"}\n")

