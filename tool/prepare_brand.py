#!/usr/bin/env python3
"""Preserve the selected official artwork; mask only outside its crest."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

root=Path("assets/game")
original=Image.open(root/"conqaro_logo.png").convert("RGBA")
# Traced outer silhouette of the selected square CONQARO crest,
# coordinates in the 1248px reference. Internal artwork remains untouched.
outline=[(623,19),(695,102),(672,116),(669,165),(753,193),(768,171),
 (753,144),(848,101),(823,168),(1097,291),(1120,454),(1134,583),
 (1126,680),(1112,746),(1142,746),(1220,877),(1150,958),(1028,939),
 (944,1032),(833,1121),(625,1226),(417,1121),(306,1032),(220,939),
 (98,958),(24,877),(102,746),(133,746),(116,680),(105,583),
 (116,454),(141,291),(422,168),(394,101),(489,144),(475,171),
 (488,193),(577,165),(574,116),(551,102)]
w,h=original.size
mask=Image.new("L",original.size,0)
ImageDraw.Draw(mask).polygon([(round(x*w/1248),round(y*h/1248)) for x,y in outline],fill=255)
mask=mask.filter(ImageFilter.GaussianBlur(max(1,w/1248*1.5)))
original.putalpha(mask)
original.save(root/"conqaro_logo_transparent.png",optimize=True)
def icon(name,extent,opaque):
    im=original.copy()
    im.thumbnail((extent,extent),Image.Resampling.LANCZOS)
    canvas=Image.new("RGBA",(1024,1024),(5,11,20,255) if opaque else (0,0,0,0))
    canvas.alpha_composite(im,((1024-im.width)//2,(1024-im.height)//2))
    if opaque: canvas=canvas.convert("RGB")
    canvas.save(root/name,optimize=True)
# Legacy / iOS square icon has a platform-compliant opaque canvas.
# Android adaptive foreground is transparent with additional crop safety.
icon("conqaro_launcher.png",864,True)
icon("conqaro_adaptive.png",620,False)
