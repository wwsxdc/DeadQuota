from pathlib import Path
import math, json, zipfile, shutil, wave, array, random, re, sys, uuid
ROOT=Path(__file__).resolve().parent
out=ROOT.parent/"outputs"
out.mkdir(exist_ok=True,parents=True)
rng=random.Random(310)
VERSION="0.5.0-local"
items={
 "ThermiteRig":("Термитная установка","Thermite rig",""),
 "HotwireKit":("Набор зажигания","Hotwire kit",""),
 "SilentCutter":("Бесшумный резак","Silent cutter",""),
 "FieldGPS":("Полевой GPS","Field GPS",""),
 "BioSample":("Био-образец","Bio Sample","Antibiotics"),
 "SquadDogtag":("Жетон отряда","Squad dog tag","Necklace_Dogtags"),
 "BlackBox":("Чёрный ящик","Black Box","RadioBlack"),
 "ScreamerGland":("Железа Крикуна","Screamer Gland","Bandage"),
 "Stimulant":("Стимулятор","Stimulant","SutureNeedle"),
 "Jammer":("Глушилка FOB","FOB jammer","Battery"),
 "Suppressor":("Глушитель","Suppressor","ElectronicsScrap"),
 "Serum":("Антивирусная сыворотка","Antiviral Serum","Antibiotics")}
from assets import models
sys.path.insert(0,str(ROOT/"tools"))
import sounds as sound_tool, scenes as scene_tool
def put(path,text):
 path.parent.mkdir(parents=True,exist_ok=True)
 path.write_text(text.replace("\r\n","\n"),encoding="utf8",newline="\n")
def archive(dest,path):
 with zipfile.ZipFile(dest,"w",compression=zipfile.ZIP_DEFLATED) as z:
  for f in path.rglob("*"):
   if f.is_file() or not any(f.iterdir()):z.write(f,f.relative_to(path))
 with zipfile.ZipFile(dest) as z:assert z.testzip() is None
for v in [42]:
 root=Path("packed")/str(v)
 shutil.rmtree(root,ignore_errors=True)      # a file deleted from src/ must not survive in the next build (DQ_OpenBar.lua did)
 mod=root/"DeadQuota"
 base=mod/"42" if v==42 else mod
 if v==42:(mod/"common").mkdir(parents=True,exist_ok=True)
 put(base/"mod.info",f"name=DeadQuota {VERSION} B{v}\nid=DeadQuota\ndescription=Cooperative extraction, quotas and night raids. MP test build.\n")
 media=base/"media"
 shutil.copytree("textures",media/"textures",dirs_exist_ok=True)
 if v==42:
  for folder in (media,mod/"common/media"):
   for name in ("AnimSets","actiongroups"):(folder/name).mkdir(exist_ok=True,parents=True)
 shutil.copytree("src",media/"lua",dirs_exist_ok=True)
 if v==42:
  ui={}
  roles=[
   ("operative","Оперативник","veteran2","Blunt=1;Aiming=1","","Лом, пистолет, магазин и 15 патронов."),
   ("engineer","Инженер / Сапёр","hammer2","Mechanics=2;Electricity=1","","Тихое вскрытие и термит без сбоев. Инструменты и зажигание."),
   ("medic","Медик","doctor2","Doctor=3;Sneak=1","","Медкомплект и стабилизация образцов на 6 ч."),
   ("scout","Разведчик","parkranger2","Sneak=2;Lightfoot=2;Sprinting=1","","Уточнённые координаты, рация и резак.")]
  prof="module Base\n{\n"
  regs=""
  for key,title,icon,skills,trait,desc in roles:
   regs+=f'CharacterProfession.register("deadquota:dq_{key}")\n'
   ui["UI_prof_dq"+key]="DQ / "+title
   ui["UI_profdesc_dq"+key]=desc
   extra=f"GrantedTraits = base:{trait}," if trait else ""
   prof+=f"""    character_profession_definition deadquota:dq_{key}
    {{
        CharacterProfession = deadquota:dq_{key},
        Cost = 0,
        UIName = UI_prof_dq{key},
        UIDescription = UI_profdesc_dq{key},
        IconPathName = profession_{icon},
        XPBoosts = {skills},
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
 HAND=("        attachment Bip01_Prop1\n        {\n            offset = -0.02 -0.06 -0.08,\n            rotate = 60.0 180.0 0.0,\n            scale = 1.0,\n        }\n"
       "        attachment Bip01_Prop2\n        {\n            offset = 0.02 -0.06 -0.08,\n            rotate = 60.0 180.0 0.0,\n            scale = 1.0,\n        }\n")
 CUSTOM={"BioSample":0.075,"BlackBox":0.09}   # real FBX world/hand models (assets/models); scale = vanilla-calibrated, see tools/blender/glb_to_pz.py
 txt="module DeadQuota\n{\n"
 for k,scale in CUSTOM.items():
  for kind,attach in (("Hand",HAND),("World","")):
   txt+=f"    model DQ_{k}_{kind}\n    {{\n        mesh = WorldItems/DQ_{k},\n        texture = WorldItems/DQ_{k},\n        scale = {scale},\n{attach}    }}\n"
 # Field GPS: stand-in vanilla models (tactical walkie-talkie in hand, pager on the ground) until a custom sprite/model exists
 txt+="    model DQ_FieldGPS_Hand\n    {\n        mesh = weapons/1handed/WalkieTalkie,\n        texture = weapons/1handed/WalkieTalkie_Tactical,\n"+HAND+"    }\n"
 txt+="    model DQ_FieldGPS_World\n    {\n        mesh = WorldItems/Pager,\n        scale = 0.075,\n    }\n"
 # Thermite rig item: stand-in vanilla model (battery charger) in hand and on the ground until a custom model exists
 for kind,attach in (("Hand",HAND),("World","")):
  txt+=f"    model DQ_ThermiteRig_{kind}\n    {{\n        mesh = WorldItems/CarBatteryCharger,\n        texture = WorldItems/CarBatteryCharger,\n        scale = 0.4,\n{attach}    }}\n"
 for k,(ru,en,icon) in items.items():
  mode="ItemType = base:normal," if v==42 else "Type = Normal,\n        DisplayName = "+en+","
  weight=20 if k=="ThermiteRig" else 0.45 if k=="FieldGPS" else 0.3
  if k=="SquadDogtag": models_txt="WorldStaticModel = Necklace_Dogtags_Ground,"
  elif k=="FieldGPS": models_txt="StaticModel = DQ_FieldGPS_Hand,\n        WorldStaticModel = DQ_FieldGPS_World,"
  elif k=="ThermiteRig": models_txt="StaticModel = DQ_ThermiteRig_Hand,\n        WorldStaticModel = DQ_ThermiteRig_World,"
  elif k in CUSTOM: models_txt=f"StaticModel = DQ_{k}_Hand,\n        WorldStaticModel = DQ_{k}_World,"
  else: models_txt=f"StaticModel = DQ{k},\n        WorldStaticModel = DQ{k},"
  held="        primaryAnimMask = HoldingTorchRight,\n        secondaryAnimMask = HoldingTorchLeft,\n" if "_Hand" in models_txt else ""   # the engine draws StaticModel in hand only with these masks
  txt+=f"    item {k}\n    {{\n        {mode}\n        Icon = {icon if k=='SquadDogtag' else 'DQ_'+k},\n        Weight = {weight},\n{held}        {models_txt}\n    }}\n"
 # hidden cosmetic worn by Screamer zombies (clothing item DQ_ScreamerBack, bone-attached static model)
 txt+="    item ScreamerBack\n    {\n        DisplayCategory = MaleBody,\n        ItemType = base:clothing,\n        BodyLocation = base:zeddmg,\n        ClothingItem = DQ_ScreamerBack,\n        WorldRender = false,\n        hidden = true,\n    }\n"
 put(sc/"DeadQuota_Items.txt",txt+"}\n")
 for idx,lang in enumerate(("RU","EN")):
  loc=media/"lua"/"shared"/"Translate"/lang
  if v==42:put(loc/"ItemName.json",json.dumps({"DeadQuota."+k:a[idx] for k,a in items.items()},ensure_ascii=False,indent=2))
  else:
   tr="ItemName_"+lang+" = {\n"+"".join('    ItemName_DeadQuota.'+k+' = "'+a[idx]+'",\n' for k,a in items.items())+"}\n"
   loc.mkdir(parents=True,exist_ok=True)
   (loc/("ItemName_"+lang+".txt")).write_text(tr,encoding="cp1251")
 # --- sounds: real OGG set, scripts + lists generated from assets/sound (tools/sounds.py, tune values in tools/sound_tune.json)
 (media/"sound").mkdir(parents=True,exist_ok=True)
 for f in Path("assets/sound").glob("*.ogg"):shutil.copy2(f,media/"sound"/f.name)
 stxt,slua=sound_tool.render(Path("assets/sound"))
 put(sc/"DeadQuota_Sounds.txt",stxt)
 put(media/"lua/shared/DQ_SoundList.lua",slua)
 scenes_lua=scene_tool.render()[0]
 put(media/"lua/shared/DQ_Scenes.lua",scenes_lua)
 known=set(re.findall(r'name="([^"]+)"',slua))
 missing=sorted({m for m in re.findall(r's="([^"]+)",m=',scenes_lua) if m not in known})
 assert not missing,"scenes reference unknown sounds: "+", ".join(missing)
 offs=json.loads(Path("assets/sprite_offsets.json").read_text())
 put(media/"lua/client/DQ_SpriteOffsets.lua","-- GENERATED by build.py: oversized loose tiles need a texture offset so their anchor stays on the tile\nif isServer() then return end\nlocal O={\n"+"".join(f'    ["media/textures/{n}.png"]={{{o[0]},{o[1]}}},\n' for n,o in offs.items())+"""}
local function apply()
    for name,o in pairs(O) do
        local ok,err=pcall(function() local t=Texture.getSharedTexture(name) if t then t:setOffsetX(o[1]) t:setOffsetY(o[2]) end end)
        if not ok then print('[DeadQuota] sprite offset failed: '..name..' '..tostring(err)) end
    end
end
Events.OnGameStart.Add(apply)
Events.OnConnected.Add(apply)
""")
 # --- 3D models: FBX world items and the static clothing mesh
 shutil.copytree("assets/models",media/"models_X",dirs_exist_ok=True)
 models(media,{k:x for k,x in items.items() if k not in CUSTOM and k not in ("FieldGPS","SquadDogtag")})
 BACK_GUID=str(uuid.uuid5(uuid.NAMESPACE_URL,"DeadQuota/ScreamerBack"))
 put(media/"clothing/clothingItems/DQ_ScreamerBack.xml",f"""<?xml version="1.0" encoding="utf-8"?>
<clothingItem>
	<m_MaleModel>media\\models_X\\Static\\Clothes\\DQ_ScreamerBack.X</m_MaleModel>
	<m_FemaleModel>media\\models_X\\Static\\Clothes\\DQ_ScreamerBack.X</m_FemaleModel>
	<m_GUID>{BACK_GUID}</m_GUID>
	<m_Static>true</m_Static>
	<m_AllowRandomHue>false</m_AllowRandomHue>
	<m_AllowRandomTint>false</m_AllowRandomTint>
	<m_AttachBone>Bip01_Spine1</m_AttachBone>
	<m_MasksFolder>none</m_MasksFolder>
	<textureChoices>DQ_ScreamerBack</textureChoices>
</clothingItem>
""")
 put(media/"fileGuidTable.xml",f'''<?xml version="1.0" encoding="utf-8"?>
<fileGuidTable>
	<files>
		<path>media/clothing/clothingItems/DQ_ScreamerBack.xml</path>
		<guid>{BACK_GUID}</guid>
	</files>
</fileGuidTable>
''')
 xml='<?xml version="1.0" encoding="utf-8"?>\n<outfitManager>\n'
 for gender in ("Male","Female"):
  xml+=f"""    <m_{gender}Outfits>
        <m_Name>DQ_Screamer</m_Name>
        <m_Guid>{uuid.uuid5(uuid.NAMESPACE_URL,'DeadQuota/'+gender)}</m_Guid>
        <m_items><itemGUID>d3481027-59dc-42ac-9e66-8cc2ba1f66a4</itemGUID></m_items>
        <m_items><itemGUID>be04f125-2d16-40dd-89a3-9626dcf0d28c</itemGUID></m_items>
        <m_items><itemGUID>{BACK_GUID}</itemGUID></m_items>
        <m_Top>false</m_Top>
        <m_Pants>false</m_Pants>
    </m_{gender}Outfits>
"""
 put(media/"clothing"/"clothing.xml",xml+"</outfitManager>\n")
 archive(out/f"DeadQuota-B{v}.zip",root)
 print("B",v,"Lua",len(list(media.rglob("*.lua"))),"OGG",len(list(media.rglob("*.ogg"))))
shutil.copy("Collect-DeadQuota.ps1",out/"Collect-DeadQuota.ps1")
test=Path("suite")
shutil.rmtree(test,ignore_errors=True)
shutil.copytree("textures",test/"textures",dirs_exist_ok=True)
shutil.copytree("src",test/"src",dirs_exist_ok=True)
shutil.copytree("tools",test/"tools",dirs_exist_ok=True)
shutil.copytree("assets",test/"assets",dirs_exist_ok=True)
for path in [Path("assets.py"),Path("simtest.lua"),Path("test.lua"),Path("test.py"),Path("build.py"),Path("Collect-DeadQuota.ps1"),*Path(".").glob("stage*.lua")]:shutil.copy(path,test)
put(test/"README.txt","Python 3 + lupa 2.9. Run python test.py in this directory. Run python build.py for ZIP files in ../outputs. Mock environment only.")
archive(out/"DeadQuota-source.zip",test)

