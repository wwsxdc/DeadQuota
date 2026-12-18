from pathlib import Path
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
  txt+=f"    model DQ{k}\n    {{\n        mesh = DQ{k},\n        texture = DQPalette,\n        scale = 1.0,\n        static = true,\n        attachment Bip01_Prop1\n        {{\n            offset = 0.0 0.0 0.0,\n            rotate = 0.0 0.0 0.0,\n        }}\n    }}\n"
 (media/"scripts/DeadQuota_Models.txt").write_text(txt+"}\n")

