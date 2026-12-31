"""Contact sheet: python3 tools/sheet.py out.png cols width files..."""
import sys;from PIL import Image
o,c,w=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]);I=[Image.open(f).convert('RGB') for f in sys.argv[4:]];I=[i.resize((w,int(i.height*w/i.width)),Image.LANCZOS) for i in I];h=max(i.height for i in I);W=Image.new('RGB',(w*c,h*((len(I)+c-1)//c)))
[W.paste(i,(k%c*w,k//c*h)) for k,i in enumerate(I)];W.save(o)
