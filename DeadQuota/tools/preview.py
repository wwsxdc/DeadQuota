#!/usr/bin/env python3
"""Mock preview of DeadQuota assets: iso floor + tiles, inventory icons. Output: preview.png"""
from pathlib import Path
from PIL import Image, ImageDraw
T=Path(__file__).resolve().parent.parent/"mods/DeadQuota/42/media/textures"
W,H=900,520
im=Image.new("RGBA",(W,H),(52,56,50,255)); d=ImageDraw.Draw(im)
def diamond(cx,cy,fill):
    d.polygon([(cx,cy-32),(cx+64,cy),(cx,cy+32),(cx-64,cy)],fill=fill,outline=(30,32,28,255))
# floor grid 3x3 tiles
for gx in range(4):
    for gy in range(4):
        diamond(450+(gx-gy)*64, 150+(gx+gy)*32, (74,78,70,255) if (gx+gy)%2 else (68,72,64,255))
def put(name,gx,gy):
    t=Image.open(T/f"{name}.png"); cx=450+(gx-gy)*64; cy=150+(gx+gy)*32
    im.alpha_composite(t,(cx-64,cy-224))
put("dq_fob_terminal",1,0); put("dq_drop_pod",1,2); put("dq_thermite_rig",2,1)
# player-sized reference: 1 tile = 128x64; add inventory strip
d.rectangle([0,430,W,H],fill=(25,25,25,255))
for i,n in enumerate(["BioSample","BlackBox","ThermiteRig","DropPod","FOBTerminal"]):
    x=40+i*150; d.rectangle([x-4,440,x+68,512],fill=(40,40,40,255),outline=(90,90,90,255))
    im.alpha_composite(Image.open(T/f"Item_DQ_{n}.png"),(x,444)); d.text((x,514-4),n,fill=(200,200,200,255))
im.convert("RGB").save(Path(__file__).with_name("preview.png"))
