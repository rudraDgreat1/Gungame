from PIL import Image
import os
G='/home/user/gungame/Game/assets/chars/tilt'; os.makedirs(G,exist_ok=True)
for n in ['arya','vinay','anagh','abhyudeet','tan','smit','aryan','rudransh']:
    if not os.path.exists(f'/tmp/tiltgrid/{n}_8.png'): print('missing',n); continue
    sheet=Image.new('RGBA',(160*9,160*16),(0,0,0,0))
    for f in range(9):
        im=Image.open(f'/tmp/tiltgrid/{n}_{f}.png')
        for d in range(16):
            cell=im.crop(((d%4)*160,(d//4)*160,(d%4)*160+160,(d//4)*160+160))
            sheet.paste(cell,(f*160,d*160))
    sheet.save(f'{G}/{n}.png',optimize=True); print('sheet',n)
