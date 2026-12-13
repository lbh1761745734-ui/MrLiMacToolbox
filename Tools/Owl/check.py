from pathlib import Path
from PIL import Image
allpix=[]
for i in range(60):
 p=Path('final')/f'{i:02}.png'
 with Image.open(p) as pic:
  assert pic.size==(640,640) and pic.mode=='RGBA'
  alpha=pic.getchannel('A')
  left,top,r,b=alpha.getbbox()
  assert min(left,top,640-r,640-b)>1,(p,left,top,r,b)
  allpix.append((left,top,640-r,640-b))
print("Verified",len(allpix),"frames","minimum margins",*[min(x) for x in zip(*allpix)])
