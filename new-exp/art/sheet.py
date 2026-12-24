import sys
from PIL import Image
h=int(sys.argv[1]); a=[Image.open('mocks/%s.png'%n).convert('RGBA') for n in sys.argv[2:]]; a=[i.resize((i.width*h//i.height,h)) for i in a]
o=Image.new('RGB',(sum(i.width for i in a),h),(60,92,98)); x=0
for i in a: o.paste(i,(x,0),i); x+=i.width
o.save('mocks/_sheet.png')
