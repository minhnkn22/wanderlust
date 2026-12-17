"""After npm run build, bundle the playable single file with both review galleries."""
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
z=Path('dist/Wanderlust-Golden-Journey.zip')
with ZipFile(z,'w',ZIP_DEFLATED,compresslevel=2) as f:
 for item in ['Wanderlust.html','gold.html','coverage.html','benchmarks.html','coast.html','NOTICES.txt']:
  if item.endswith('.html') and item!='Wanderlust.html':
   f.writestr(item,(Path('dist')/item).read_text().replace('href="./index.html','href="./Wanderlust.html'))
  else:f.write(Path('dist')/item,item)
 f.writestr('Start here.txt','''Wanderlust  /  The Golden Journey

Extract the folder. Open Wanderlust.html in desktop Chrome or Edge with hardware acceleration. The game, photographs, album and comparisons are bundled. Optional web links and streaming media need internet. Offline saves depend on browser permissions and file location. Keep the folder in the same place to resume.

Create a traveler. G starts the normal trip. For the optional breakfast detour press T, Explore the coast, The Golden Journey, Bubuey's, Breakfast → Pier. Follow the same menu to choose the next destination. Press 7 at a stop to take a photograph. Press ? for controls.

Open gold.html to compare twenty scenes, or coverage.html for the complete regional index. Read NOTICES.txt for sources and credits.
''')
with ZipFile(z) as f:assert f.testzip()==None
print(z.stat().st_size)
