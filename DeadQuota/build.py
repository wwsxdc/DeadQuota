from pathlib import Path
import math, json, zipfile, shutil, wave, array, random, re, sys, uuid
out=Path("../outputs")
out.mkdir(exist_ok=True,parents=True)
rng=random.Random(310)
items={
 "BioSample":("Био-образец","Bio Sample","Antibiotics"),
 "BlackBox":("Чёрный ящик","Black Box","RadioBlack"),
 "ScreamerGland":("Железа Крикуна","Screamer Gland","Bandage"),
 "Stimulant":("Стимулятор","Stimulant","SutureNeedle"),
 "Jammer":("Глушилка FOB","FOB jammer","Battery"),
 "Suppressor":("Глушитель","Suppressor","ElectronicsScrap"),
 "Serum":("Антивирусная сыворотка","Antiviral Serum","Antibiotics")}
sounds={"ScreamerCharge":2.5,"ScreamerIdle":1.1,"ScreamerRoar":1.55,"DropPod":1.6,"Siren":3,"SampleBeep":0.18}
def audio(path,name,duration):
 rate=22050; frames=array.array("h"); phase=0; noise=0
 for i in range(round(rate*duration)):
  t=i/rate; u=t/duration
  freq={"ScreamerCharge":115+460*u*u,"ScreamerIdle":82+8*math.sin(12*t),"ScreamerRoar":170-110*u,"DropPod":510*(1-u)**3+40,"Siren":640+165*math.sin(6*t),"SampleBeep":1230}[name]
  phase+=math.tau*freq/rate
  noise=0.76*noise+0.24*rng.uniform(-1,1)
  env=min(1,t*55,(duration-t)*10)
  val=math.sin(phase)+0.23*math.sin(phase*2)
  if name.startswith("Screamer"):
   val=math.tanh(val+0.55*math.sin(phase*3.92)+noise*3)*(0.8+0.2*math.sin(65*t))
   env*=0.2+0.8*u if name.endswith("Charge") else 1-u**2
  if name=="DropPod":val=0.35*val+noise*(1+4*math.exp(-((u-.7)/.1)**2))
  frames.append(int(19000*env*max(-1,min(1,val))))
 with wave.open(str(path),"wb") as w:
  w.setparams((1,2,rate,0,"NONE","NONE")); w.writeframes(frames.tobytes())
def put(path,text):
 path.parent.mkdir(parents=True,exist_ok=True)
 path.write_text(text,encoding="utf8")
def archive(dest,path):
 with zipfile.ZipFile(dest,"w",compression=zipfile.ZIP_DEFLATED) as z:
  for f in path.rglob("*"):
   if f.is_file() or not any(f.iterdir()):z.write(f,f.relative_to(path))
 with zipfile.ZipFile(dest) as z:assert z.testzip() is None
for v in [42,41]:
 root=Path("release")/str(v)
 mod=root/"DeadQuota"
 base=mod/"42" if v==42 else mod
 if v==42:(mod/"common").mkdir(parents=True,exist_ok=True)
 put(base/"mod.info",f"name=DeadQuota 0.2.0 B{v}\nid=DeadQuota\ndescription=Cooperative extraction, quotas and night raids. MP test build.\n")
 media=base/"media"
 shutil.copytree("textures",media/"textures",dirs_exist_ok=True)
 if v==42:
  for folder in (media,mod/"common/media"):
   for name in ("AnimSets","actiongroups"):(folder/name).mkdir(exist_ok=True,parents=True)
 shutil.copytree("src",media/"lua",dirs_exist_ok=True)
 if v==42:
  ui={}
  def locstring(m):
   val=m[1]
   if val.isascii():return m[0]
   key="UI_DQ_"+hashlib.sha1(val.encode()).hexdigest()[:10]
   ui[key]=val
   return 'getText("'+key+'")'
  import hashlib
  for f in (media/"lua").rglob("*.lua"):
   text=re.sub(r'"([^"\n]*)"',locstring,f.read_text(encoding="utf8"))
   put(f,text)
  for lang in ("RU","EN"):
   put(media/"lua/shared/Translate"/lang/"UI.json",json.dumps(ui,ensure_ascii=False,indent=2))
 sc=media/"scripts"
 txt="module DeadQuota\n{\n"
 for k,(ru,en,icon) in items.items():
  mode="ItemType = base:normal," if v==42 else "Type = Normal,\n        DisplayName = "+en+","
  txt+=f"    item {k}\n    {{\n        {mode}\n        Icon = DQ{k},\n        Weight = 0.3,\n    }}\n"
 put(sc/"DeadQuota_Items.txt",txt+"}\n")
 for idx,lang in enumerate(("RU","EN")):
  loc=media/"lua"/"shared"/"Translate"/lang
  if v==42:put(loc/"ItemName.json",json.dumps({"DeadQuota."+k:a[idx] for k,a in items.items()},ensure_ascii=False,indent=2))
  else:
   tr="ItemName_"+lang+" = {\n"+"".join('    ItemName_DeadQuota.'+k+' = "'+a[idx]+'",\n' for k,a in items.items())+"}\n"
   loc.mkdir(parents=True,exist_ok=True)
   (loc/("ItemName_"+lang+".txt")).write_text(tr,encoding="cp1251")
 (media/"sound").mkdir(exist_ok=True)
 txt="module Base\n{\n"
 for name,duration in sounds.items():
  audio(media/"sound"/("DQ_"+name+".wav"),name,duration)
  txt+=f"    sound DQ_{name}\n    {{\n        category = DeadQuota,\n        clip\n        {{\n            file = media/sound/DQ_{name}.wav,\n            distanceMax = 85,\n        }}\n    }}\n"
 put(sc/"DeadQuota_Sounds.txt",txt+"}\n")
 xml='<?xml version="1.0" encoding="utf-8"?>\n<outfitManager>\n'
 for gender in ("Male","Female"):
  xml+=f"""    <m_{gender}Outfits>
        <m_Name>DQ_Screamer</m_Name>
        <m_Guid>{uuid.uuid5(uuid.NAMESPACE_URL,'DeadQuota/'+gender)}</m_Guid>
        <m_Top>true</m_Top>
        <m_Pants>true</m_Pants>
    </m_{gender}Outfits>
"""
 put(media/"clothing"/"clothing.xml",xml+"</outfitManager>\n")
 archive(out/f"DeadQuota-B{v}.zip",root)
 print("B",v,"Lua",len(list(media.rglob("*.lua"))),"WAV",len(list(media.rglob("*.wav"))))
shutil.copy("Collect-DeadQuota.ps1",out)
test=Path("suite")
shutil.copytree("textures",test/"textures",dirs_exist_ok=True)
shutil.copytree("src",test/"src",dirs_exist_ok=True)
for path in [Path("test.lua"),Path("test.py"),Path("build.py"),Path("Collect-DeadQuota.ps1"),*Path(".").glob("stage*.lua")]:shutil.copy(path,test)
put(test/"README.txt","Python 3 + lupa 2.9. Run python test.py in this directory. Run python build.py for ZIP files in ../outputs. Mock environment only.")
archive(out/"DeadQuota-tests.zip",test)

