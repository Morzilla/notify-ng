import sys
from PIL import Image
out,*names=sys.argv[1:]; ims=[Image.open(f"out/{n}.png").convert("RGB") for n in names]
W,H=500,820; o=Image.new("RGB",((W+10)*len(ims),H))
for i,m in enumerate(ims): w,h=m.size; o.paste(m.crop((w-W,h-H,w,h)),((W+10)*i,0))
o.save(out)
