# Copies finished art into the Godot project. Anything still missing uses the stand-in.
# Usage: python godot/sync_art.py   (then open the project, Godot imports the changes by itself)
from pathlib import Path as P
import json,shutil
here=P(__file__).resolve().parent;root=here.parent;left=[]
for kind,names in json.loads((root/'art.json').read_text(encoding='utf-8')).items():
 (here/'art'/kind).mkdir(parents=True,exist_ok=True)
 for name in names:
  found=[f for r in ['assets','assets/placeholder'] for e in ['webp','png'] if (f:=root/r/kind/(name+'.'+e)).exists()]
  if not found:raise SystemExit('missing art: '+kind+'/'+name)
  if 'placeholder' in found[0].parts:left.append(name)
  for e in ['webp','png']:
   if '.'+e!=found[0].suffix:(here/'art'/kind/(name+'.'+e)).unlink(missing_ok=True)
  shutil.copy2(found[0],here/'art'/kind/(name+found[0].suffix))
print('stand-ins left:',len(left))
