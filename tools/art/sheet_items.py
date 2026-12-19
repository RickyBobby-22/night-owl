import sys,json
from PIL import Image
a=Image.open('../../assets/atlas.png');m=json.load(open('../../assets/atlas.json'))
ks=[k for k in m if k[:2] in('h_','i_','p_','o_') or k in('bottle','lootsafe','duffel','alarm_box')]
im=Image.new('RGB',(250,170),(90,110,110));x=y=2;r=0
for k in sorted(ks):
    q=m[k]
    if x+q[2]>248:x=2;y+=r+2;r=0
    c=a.crop((q[0],q[1],q[0]+q[2],q[1]+q[3]));im.paste(c,(x,y),c);x+=q[2]+2;r=max(r,q[3])
im.resize((1000,680),0).save(sys.argv[1])
