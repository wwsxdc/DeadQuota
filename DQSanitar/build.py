from pathlib import Path
import math, json, zipfile, shutil, wave, array, random, re, sys, uuid
out=Path("../outputs")
out.mkdir(exist_ok=True,parents=True)
rng=random.Random(310)
items={
 "ThermiteRig":("Термитная установка","Thermite rig",""),
 "HotwireKit":("Набор зажигания","Hotwire kit",""),
 "SilentCutter":("Бесшумный резак","Silent cutter",""),
 "Crest":("Костяной гребень","Bone ridge",""),
 "BioSample":("Био-образец","Bio Sample","Antibiotics"),
 "BlackBox":("Чёрный ящик","Black Box","RadioBlack"),
 "ScreamerGland":("Железа Крикуна","Screamer Gland","Bandage"),
 "Stimulant":("Стимулятор","Stimulant","SutureNeedle"),
 "Jammer":("Глушилка FOB","FOB jammer","Battery"),
 "Suppressor":("Глушитель","Suppressor","ElectronicsScrap"),
 "Serum":("Антивирусная сыворотка","Antiviral Serum","Antibiotics")}
from assets import models, sounds
def put(path,text):
 path.parent.mkdir(parents=True,exist_ok=True)
 path.write_text(text,encoding="utf8")
def archive(dest,path):
 with zipfile.ZipFile(dest,"w",compression=zipfile.ZIP_DEFLATED) as z:
  for f in path.rglob("*"):
   if f.is_file() or not any(f.iterdir()):z.write(f,f.relative_to(path))
 with zipfile.ZipFile(dest) as z:assert z.testzip() is None
for v in [42]:
 root=Path("packed")/str(v)
 mod=root/"DQSanitar"
 base=mod/"42" if v==42 else mod
 if v==42:(mod/"common").mkdir(parents=True,exist_ok=True)
 put(base/"mod.info",f"name=DeadQuota Sanitar 0.3.0 B{v}\nid=DQSanitar\ndescription=Cooperative extraction, quotas and night raids. MP test build.\n")
 media=base/"media"
 shutil.copytree("textures",media/"textures",dirs_exist_ok=True)
 if v==42:
  for folder in (media,mod/"common/media"):
   for name in ("AnimSets","actiongroups"):(folder/name).mkdir(exist_ok=True,parents=True)
 shutil.copytree("src",media/"lua",dirs_exist_ok=True)
 if v==42:
  ui={}
  roles=[
   ("medic","Био-медик","doctor2","Lightfoot=3;Sprinting=3","","Образцы хранятся 6 ч. Стерильные повязки, устойчивость к спорам и стимуляторам."),
   ("engineer","Сапёр-инженер","hammer2","Electricity=5;Woodwork=5","","Тихое вскрытие, быстрые баррикады, термит без сбоев за 120 с."),
   ("driver","Механик-водитель","mechanic","Mechanics=5;MetalWelding=4","burglar","Запуск без ключа, экономный ремонт, устойчивость к биомассе."),
   ("scout","Разведчик","veteran2","Aiming=5;Reloading=4;Sneak=4","nightvision","Ночное зрение, точный поиск, меньше паники в одиночку.")]
  prof="module Base\n{\n"
  regs=""
  for key,title,icon,skills,trait,desc in roles:
   regs+=f'CharacterProfession.register("deadquota:{key}")\n'
   ui["UI_prof_dq"+key]="DQ / "+title
   ui["UI_profdesc_dq"+key]=desc
   extra=f"GrantedTraits = base:{trait}," if trait else ""
   prof+=f"""    character_profession_definition deadquota:{key}
    {{
        CharacterProfession = deadquota:{key},
        Cost = 0,
        UIName = UI_prof_dq{key},
        UIDescription = UI_profdesc_dq{key},
        IconPathName = profession_{icon},
        XPBoosts = Strength=1;Fitness=1;Nimble=2;{skills},
        {extra}
    }}
"""
  put(media/"registries.lua",regs)
  put(media/"scripts/DQ_Professions.txt",prof+"}\n")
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
  weight=20 if k=="ThermiteRig" else 0.3
  iconkey="ScreamerGland" if k=="Crest" else k
  txt+=f"    item {k}\n    {{\n        {mode}\n        Icon = DQ{iconkey},\n        Weight = {weight},\n        StaticModel = DQ{k},\n        WorldStaticModel = DQ{k},\n    }}\n"
 put(sc/"DeadQuota_Items.txt",txt+"}\n")
 for idx,lang in enumerate(("RU","EN")):
  loc=media/"lua"/"shared"/"Translate"/lang
  if v==42:put(loc/"ItemName.json",json.dumps({"DeadQuota."+k:a[idx] for k,a in items.items()},ensure_ascii=False,indent=2))
  else:
   tr="ItemName_"+lang+" = {\n"+"".join('    ItemName_DeadQuota.'+k+' = "'+a[idx]+'",\n' for k,a in items.items())+"}\n"
   loc.mkdir(parents=True,exist_ok=True)
   (loc/("ItemName_"+lang+".txt")).write_text(tr,encoding="cp1251")
 sounds(media)
 models(media,items)
 xml='<?xml version="1.0" encoding="utf-8"?>\n<outfitManager>\n'
 for gender in ("Male","Female"):
  xml+=f"""    <m_{gender}Outfits>
        <m_Name>DQ_Screamer</m_Name>
        <m_Guid>{uuid.uuid5(uuid.NAMESPACE_URL,'DeadQuota/'+gender)}</m_Guid>
        <m_items><itemGUID>d3481027-59dc-42ac-9e66-8cc2ba1f66a4</itemGUID></m_items>
        <m_items><itemGUID>be04f125-2d16-40dd-89a3-9626dcf0d28c</itemGUID></m_items>
        <m_Top>false</m_Top>
        <m_Pants>false</m_Pants>
    </m_{gender}Outfits>
"""
 put(media/"clothing"/"clothing.xml",xml+"</outfitManager>\n")
 archive(out/f"DQSanitar-B{v}.zip",root)
 print("B",v,"Lua",len(list(media.rglob("*.lua"))),"WAV",len(list(media.rglob("*.wav"))))
shutil.copy("Collect-DeadQuota.ps1",out/"Collect-Sanitar.ps1")
test=Path("suite")
shutil.copytree("textures",test/"textures",dirs_exist_ok=True)
shutil.copytree("src",test/"src",dirs_exist_ok=True)
for path in [Path("assets.py"),Path("test.lua"),Path("test.py"),Path("build.py"),Path("Collect-DeadQuota.ps1"),*Path(".").glob("stage*.lua")]:shutil.copy(path,test)
put(test/"README.txt","Python 3 + lupa 2.9. Run python test.py in this directory. Run python build.py for ZIP files in ../outputs. Mock environment only.")
archive(out/"DQSanitar-source.zip",test)

