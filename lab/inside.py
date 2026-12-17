"""Create an offline comparison from two sets of fixed-camera captures."""
import sys
import base64
import json
import io
from pathlib import Path
from PIL import Image

before, after, output = map(Path, sys.argv[1:])
def frame(path):
    buf = io.BytesIO()
    Image.open(path).convert('RGB').save(buf, format='WEBP', quality=91)
    return 'data:image/webp;base64,'+base64.b64encode(buf.getvalue()).decode()

plates=[]
for region, rows in [
 ('Spaces',[
 ('counter','Moonbucks','A fluted counter, new menu and lit shelves. Approach the register and press E to talk to the barista.','moonbucks'),
 ('cooler','The chilled aisle','Walk toward a bay to slide the glass aside. Pick up water with E and take it to the counter.','moonbucks'),
 ('tables','Window seats','Stand by a stool and press E to sit. You can drink, eat or look around from here.','moonbucks'),
 ('lobby','The Mariner','Follow the woven rugs to the lounge. Press E near a cushion to sit or at the desk to arrange a wake-up call.','mariner'),
 ('boutique','Breakwater','Each board carries a different finish. Approach the display or the desk and press E for wrap options.','surf'),
 ('waterfront','Dune Café','Order a cold brew at the counter and take it to a table. Your drink travels with you.','dune')]),
 ('Hands',[
 ('waterwalk','Breaking the seal','The free hand takes the cap while the other holds the bottle. Each sip uses 125 ml.','moonbucks'),
 ('bottle','From the wheel','An open bottle returns to the console between sips. Press 2 to take another drink.',''),
 ('brew','Cold brew','Lift the tab, bring the rim to the mouth and tilt. Each cup lasts three sips.','moonbucks'),
 ('lighter','Ignition','The flame meets the tip before the ember takes over. The paper shortens over time.',''),
 ('smokefoot','Away from the car','The burn continues between views. The cigarette goes out when it reaches the filter.','moonbucks')]),
 ('Boarding',[
 ('unlatched','01   /   Release','The driver unlatches the left front door and pivots toward the opening.',''),
 ('stepping','02   /   Plant','The left foot bears weight while the trailing foot clears the sill.',''),
 ('passenger','03   /   Rise','Even outside a shop, the driver leaves through the left front door.',''),
 ('outside','04   /   Close','The driver steps clear and reaches back. Approach from the other side and press F to walk around the car.','')])]:
    for key,title,caption,stop in rows:
        previous=before/(key+'.png')
        plates.append(dict(region=region,title=title,caption=caption,stop=stop,
                           now=frame(after/(key+'.png')),
                           old=frame(previous) if previous.exists() else None))
template=Path(__file__).with_name('inside.html').read_text()
output.write_text(template.replace('/*PLATES*/',json.dumps(plates,ensure_ascii=False)))
