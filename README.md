# Wanderlust • Coastal Drive

[Current project state](PROJECT_STATE.md) · [Vision](VISION.md) · [Development log](DEVELOPMENT_LOG.md) · [Backup and recovery](BACKUP.md)

## Native Malibu One experiment

[Build and play the native Godot corridor](godot/README.md). It runs alongside the browser edition and uses separate saves. Matched views and gameplay checks are required before considering a switch.

## The Golden Journey

**T → Explore the coast → The Golden Journey** opens the 27-stop travel album. From the roadbook, use **0 → Album** when away from an activity. Pick Bubuey’s and **Breakfast → Pier** for an optional morning detour. Choose any next destination after the pier. The normal **G** opening continues north after breakfast.

Pick a regional kitchen and choose **Drive & order** to buy its specialty at the counter, or pin the stop to handle the visit yourself. **7** downloads a photo and adds a small copy to the nearby page. Normal games save discoveries on this device. Day-trip links are separate from the normal autosave.

[Start or resume](./) · [Malibu kitchen approach](./?journey=net) · [Dragon Gate](./?journey=grant) · [Columbus Avenue](./?journey=columbus) · [Lombard Street](./?journey=gardens) · [Twenty comparisons](./gold.html) · [Lab notes](lab/golden.md)

## San Francisco · From the Wharf to the bridge

[Start on Jefferson Street](./?bayside=wharf&hour=13) · [Hyde turnaround](./?bayside=hyde&hour=14) · [Ghirardelli Square](./?bayside=square&hour=15) · [Drive to Fort Point](./?bayside=drive&hour=16)

Choose **T → Explore the coast → Fisherman’s Wharf to Ghirardelli Square**. Your car is parked near the square. **L** opens waterfront walks, including the connection back to Pier 39. Take a walk or steer with **WASD**. At The Crab Pot, press **E** to order a crab cocktail. At Hyde, **E** rides the turntable through a half-turn. At Golden Square try the sundae, then take it to the fountain bench. **E** sits or stands. From the walks menu choose **Drive to Fort Point** to walk back to the car, board and follow the scenic route via the marina and Crissy Field. Use **G** to take over. None of the stops are required.

[Compare six scenes](./bayside.html#sfCrab) · [How the outing is built and tested](lab/bayside.md) · [Sources](DATA.md#san-francisco-western-waterfront)

## San Francisco · Pier 39

[Walk in from the Embarcadero](./?pier39=arrival&hour=15.5) · [Bread bowls](./?pier39=bread&hour=12) · [Hot mini donuts](./?pier39=donuts&hour=16) · [Ride at dusk](./?pier39=carousel&hour=18.16) · [K-Dock sea lions](./?pier39=lions&hour=14)

Open **T → Explore the coast → Pier 39**. **L** lists local walks and distances. Choose a stop to walk there. **E** orders, sits, rides or watches the sea lions. Look around with the arrows, then press **E** to step off. **G** returns to your parked car when you’re on foot. Food windows serve from 10 am to 8 pm in game time.

[Compare four viewpoints](./benchmarks.html#sfPier) · [Sources and interpretation](DATA.md#san-francisco-pier-39)

## Santa Monica Pier

[End of the Trail](./?pierday=trail) · [Pier Patty](./?pierday=custard&hour=14) · [Pacific Wheel](./?pierday=wheel&hour=17.8) · [Fishing platform](./?pierday=fishing) · [West rail](./?pierday=sunset&hour=17.8)

Use **T → Explore the coast → Santa Monica Pier** or walk in from the Santa Monica shore. **L** picks a pier walk. **E** orders at either service window, sits at a bench or boards the wheel. Look around with arrows or drag. **E** also ends a ride early. At the fishing platform use **J** to cast and **J** when the float dips. **G** takes over from an active walk or guides you back to your car from a stop.

[Four fixed camera comparisons](./benchmarks.html#smDeck) · [Data and interpretation](DATA.md#santa-monica-municipal-and-amusement-piers) · [Architecture and tests](ARCHITECTURE.md#mapped-urban-piers)

## Monterey to Pacific Grove

[Start on Cannery Row](./?monterey=drive&hour=16.8) · [Take the Highway 1 exit](./?monterey=turn&hour=16.8) · [Sunset in the driver’s seat](./?monterey=sunset&hour=17.4&view=driver) · [Walk Lovers Point](./?monterey=lovers&hour=16.3) · [Visit Point Pinos Lighthouse](./?monterey=light&hour=17.2)

Open **T → Explore the coast → Monterey to Pacific Grove**. Choose **Drive from here** to take the detour during a regular trip. Use **G** to take over or resume. At Point Pinos press **F**, then **L** and pick the lighthouse. **G** returns you to your car. At Lovers Point approach a picnic bench and press **E** to sit. Direct starts leave the main journey save alone.

[Compare the game cameras](./benchmarks.html#bayRow) · [Check coverage in 35 regions](./coverage.html) · [Read the sources, limits and tests](lab/monterey.md)

## West Cliff Drive in Santa Cruz

[Drive toward sunset](./?westcliff=drive&hour=17.3) · [Start on Highway 1](./?westcliff=turn&hour=16.9) · [Walk at Lighthouse Point](./?westcliff=light&hour=17.45) · [See the arch](./?westcliff=arch&hour=17.36)

Choose **T → Explore the coast → West Cliff Drive**. **G** toggles Autopilot. At Natural Bridges, use **F** to step out, then **L → Natural Bridges** to walk to the overlook. Once there, **G** walks back to the car and rejoins the highway. The links above are separate from your normal journey save.

[Compare the drive](./benchmarks.html#cliffBluff) · [Survey, reuse and tests](lab/westCliff.md)

## A day by the water

Open **T → Explore the coast**. Choose **Drive & park** to come from your current location, **Start near the turn** for the last 245 m of highway, or the large photo for an immediate visit. The first two options use automatic driving and then a walk to a seafood counter. The menu waits for your order. You can take over at any time.

- [Arrive in Pismo](./?waterfront=pismo&spot=drive&hour=16.1) for Clam & Cove, Twin Fin, Pelican House and the walk under the pier. [Start on the sand](./?waterfront=pismo&spot=beach&hour=17.75) for sunset.
- [Ride the Ocean Dipper](./?waterfront=cruz&spot=dipper&hour=17.6) or [visit the Wharf](./?waterfront=cruz). To walk the long way through the city, [start near Laurel Street](./?waterfront=cruz&spot=drive&hour=14.7).
- On foot, **L** opens local walks. Select a destination and follow progress on the phone. **Shift** speeds up the walk. **G** hands control back to you. Choose **Back to the car** to board and resume the drive.
- Press **E** at a service counter, seat, local or ride gate. Order a meal at the counter, then take it to an empty seat. Use **3** for a meal. Check in before using the hotel bed. Press **E** to leave a ride early. Use **J** by the surf or along the fishing section of a pier.
- Normal journeys use autosave. The direct links are review starts that leave your normal trip alone. For the same experience with autosave, launch the main game and use Travel.

[Open the visual comparison](./benchmarks.html#pismoSand) or read the [authoring notes](lab/waterfrontDay.md).

**Walk in for coffee** · Visit [Paloma in Lompoc](./?coffee=paloma), [Saltline in Pismo Beach](./?coffee=saltline) or [Canopy in Santa Cruz](./?coffee=canopy). In the game, open **T → Explore the coast → Coffee stops**. Use **E** at a counter or an empty table, then **Q** to order when seated. **C** gives a table view. **G** takes you back to your car. The [three original cafés](lab/coffeehouses.md) share one layout in different mapped buildings.

**Explore the side streets** · Start [on West Ocean Avenue in Lompoc](./?block=lompoc-14~lompoc-7), [in the driver’s seat on Price Street](./?block=pismo-31~pismo-34&view=driver) or [on King Street in Santa Cruz](./?block=cruz-1~cruz-2). Drive with WASD and use G to find a way back to Highway 1. [Compare the blocks from above](./benchmarks.html#oldTown). The [local road network](lab/blockNetwork.md) adds 17.12 km in five towns. Coverage is partial.

**Highway towns** · [Drive into Lompoc](./?mile=137.16&hour=14) or [reach Pismo Beach](./?mile=184.108&hour=14.45). Follow G through the lights or take over to explore a side street. Get out and use E to ask a local for directions. The [Lompoc corner comparison](./benchmarks.html#lilley) and [street survey](lab/townBlocks.md) explain what is mapped and what was inferred. Sixty branches now connect to streets beyond the first block.

**Beyond the landmarks** · [Drive the Santa Ynez grade](./?mile=124.712&hour=15.8), [pass Point Lobos](./?mile=323.734&hour=16.35) or [visit Monterey Bay farmland](./?mile=349.865&hour=16.1). Use High for the full distant landscape. [Compare the route](./benchmarks.html#valley) or read [how the terrain and road scenes are made](lab/ranges.md).

**Three coastal studies** · [Walk Malibu Pier](./?dream), [drive onto Bixby Creek Bridge](./?coast=bixby&hour=16.4), or [walk near Ocean Avenue](./?district=sm&light=morning). Open [the Realism Lab](./benchmarks.html) for matched before and after views, the reference photographs and links into the game. The photographs are separate from gameplay. [Camera and reproduction notes](lab/benchmarks/README.md).

An original single-player road trip for a desktop browser with WebGL 2 and a keyboard. Build and name your character, then start in the guest room at 2392 Dewey Street in Santa Monica at 8:06 am. The white Model Y is outside. The first pin is Bubuey's at 1814 Berkeley Street.

**California, mile by mile** · Open **T → Explore the coast**, pick a region or move the mile slider, then choose **Drive from here**. The camera follows the car north toward Fort Point. Press **G** for manual control, **Shift + 6** for chase view or **U** to hide the HUD. The regular guest-room start remains available. [Bixby Creek](/?coast=bixby) · [Western Malibu](/?mile=27.4) · [Santa Ynez Mountains](/?mile=124) · [San Mateo coast](/?mile=400) · [Compare eight fixed views](/coast.html). The latter is in the production build. See [the survey report](lab/miles.md) for coverage and limits.

**The California Dream** · [Start north of Malibu Pier](/?california) or use **T → Explore the coast → Drive to Point Dume**. The first leg follows 13.13 km of the existing highway. Once parked, use **F** to step out and **G** to follow the trail. The long Point Dume route uses a bike on the road and switches to walking near the headland. Take over with **G**, or press it at the viewpoint to head back. **E** opens field notes at the destination, **6** frames a photo and **7** takes it. **U** hides the instruments.

Choose **Drive here** for the next stop or **Go there** for a direct visit to the pullout. Continue to [Zuma](/?trail=zuma), [El Matador](/?trail=matador), [Point Mugu](/?trail=mugu) and [Ventura](/?trail=ventura). At the inn entrance **E** starts an eight-hour stay. Breakfast applies when waking between 6 and 11 am. These outings are optional. The regular Santa Monica opening and San Francisco destination are unchanged. [Park lab](lab/parks.md)

**The Pacific Dream** · Press **T → Explore the coast → Start the drive** for a 17.25 km afternoon drive from Santa Monica to Malibu Pier. This moves your current traveler and car to the start on Highway 1. To keep your position and clock, choose **Directions** under Malibu Pier and press **G**. The [direct drive](/?pacific) and [pier visit](/?dream) are separate previews with no profile autosave.

**Shift + 6** toggles the cinematic camera. Drag for manual tracking, **U** hides the HUD and **7** captures a photo. At the pullout press **F** to get out. Press **G** by the entrance to walk to a table or explore freely. **E** sits, **Q** orders and **C** changes table view. Pay only on delivery. **3** takes a bite and **4** takes a sip. **G** from the table leads back to your car. The red shop opposite Daybreak sells persistent fishing and boarding upgrades. Standard equipment stays free. See the [Realism Lab](lab/pacificDream.md).

**California Morning** · Press **G** to travel hands-free from Dewey Street to breakfast and on toward Highway 1. To linger, take over with **G**. At a table, **Q** opens the menu, **C** changes between the table and wide views, **3** eats, **4** takes a sip and **E** stands up. A paid breakfast counts even when you save some for later. Use the speaker in the Coast guide to turn on optional narration. [See the views](/malibu.html) · [Lab notes](lab/morning.md)

**Coast guide** · Stories appear on the right the first time you reach each place. Hover to read, pin one to keep it open or minimize it with the right chevron. Select the Guide tab or press the semicolon key to reopen it. Choose **Coast guide** to browse all 52 places, change automatic openings or open the roadbook. Expand photographs using the corners icon. Directions changes the route only when you choose it. The 54 packaged photos work offline. The three linked café photos need the internet. [Comparison gallery](/malibu.html) · [Travel guide lab](lab/guide.md)

The opening runs in the live scene. Use **Skip intro**, press a gameplay key or enable reduced motion in the browser. **8** opens the driver and car studio. Drag to rotate or use Front, Side and Back. Choose Identity for proportions, Sculpt for facial detail and Hair or Wardrobe for a new look. All personal studio choices are free on both new and saved profiles. Visiting a shop separately uses its posted prices. The default car has a FRANK plate. **?** opens the annotated keyboard.

**T → Explore the coast** opens an optional 13-stop guide. Directions keeps you on the road. Go there starts a visit immediately. At Surfrider walk toward the ocean and keep going to swim. Press **J** at the waterline to board or return a board. At Malibu Pier press **J** on the middle span to cast, then again during the bite. Use **6** to frame a dolphin and **7** to take a photo. On an open street press **K** to borrow a bicycle, **WASD** to move, **Shift** to sprint and **K** to dismount. The guide tracks discoveries, fish released, board distance and wildlife photographs. [Open the review](./malibu.html) or see [lab notes](lab/chapter.md).

**T → Checkpoints** shows all 16 stops. Use **Start here** to return to a cleared stop with your current car and supplies. Choose **Players** to create, rename, switch or delete a player. Saves belong to this browser and origin. A second browser or downloaded copy has separate storage. Clearing site data removes local profiles. A new session at the main URL loads the last stable autosave with the car stopped. **Esc → Save trip** keeps a separate manual save. Special starts such as [replay the intro](/?opening) are for previews and do not update the main autosave.

**G** starts the optional breakfast drive. Your driver walks to the car, boards, drives to the café, pulls into the marked guest bay, gets out and finds a table. The automatic stop prefers a free table outside. The default order pairs a Chagaccino with a Little Gordo Sandwich. Payment and tip appear on the café receipt. Autopilot samples the meal, packs the rest and heads for Highway 1 and Fort Point. Press **G** again to take over. A placed order is still served. To skip breakfast, press **0** and select the final destination, then use **G**.

When driving yourself, slow below 8 mph on the approach to the café and press **E** when the parking prompt appears. **F** gets you out. After breakfast, **G** walks back, boards and reverses into the street. For manual driving, **W** and **S** can push traffic and movable parked cars aside when there is space.

[Compare the new frames and patio](/malibu.html) · [Fitting checks](lab/fitting.md) · [Compare characters and controls](/opening.html) · [Opening checks and limits](lab/opening.md) · [Grab a patio table](/?district=sm&stop=bubueys&light=morning&table=outside) · [Compare the locations](/court.html) · [Read the study](lab/court.md)

The Santa Monica daytime menu has 44 choices in seven sections. Pick any combination of up to four items. Choose options before adding the dish to your bill. The first completed purchase at the breakfast stop counts at the counter or at a table. Stay as long as you like. Press **G** when ready to head north with your leftovers.

For a different breakfast, go to a chair, press **E** to sit and **Q** to order. Use **3** to take a bite and **4** to sip coffee, then **E** to stand. The opening is a playable interpretation based on public listing photos and the café's published references. Floor plans, entrances and parking are approximations.

[Morning](/?morning) · [Bubuey's](/?district=sm&stop=bubueys) · [Highway 1 north of Ragged Point](/?sur) · [Lab notes](lab/wanderlust.md) Sound starts enabled. A keypress or click unlocks browser audio.

**W** walks out through the glass doors. **F** boards near the car. Press **G** on foot for Autopilot. It walks to the driver’s door, gets in and follows the pin. Press **G** again or move manually to take over. You can also queue driving while boarding or charging. **M** enables audio. **0** opens the Pacific Coast roadbook or local field notes at a lookout. Choose any stop and set a pin or drive hands-free. **T** opens Travel for other pins, fast travel and clearing the route. Press **Esc** to save and resume on this device.

The 452-mile coastal route links local street scenes at both ends. Fort Point ends the guidance and leaves you in free roam. You can walk by the bay, use **7** for a photo or select a destination south. The bridge is scenery. Selected coastal districts and the San Francisco corridor inland to Bush Street have local street networks. The downtown blocks and intermediate towns vary in detail.

### Rest on the road

[Automatic service break](/?break=station) · [Motel check-in](/?break=motel) · [Daytime nap](/?break=nap) · [Coffee stop](/?break=coffee). These short drives approach the stop with low reserves and a separate $100 test wallet. They leave your main save alone.

**G** manages the car and the walk. The driver can exit, connect the Model Y or refuel a rental, shop, pay at the register, eat and drink in portions, use the restroom and return the cable before boarding. Take over with **G** or movement keys. A purchase or timed action already in progress can finish. A blocked path or insufficient funds can require manual help.

Use **B → Find lodging** or search for **motel** in **T**. These 19 fictional roadside properties are separate from the filling stations. Walk into the office, press **E** to check in, then leave the office and enter room 01 next door. Use **E** by the bed. The nap is two game hours ($18), a full stay eight ($54). Unused keys can be refunded at reception. Existing town hotels offer check-in and sleep through their front desk menus. Try [Golden Gate Hotel](/?district=sf&stop=golden-gate) on Bush Street. The game includes breakfast when waking there between 6 and 11 am.

The crescent shows energy. Below 8% you need rest to sprint. A caffeinated drink gives temporary energy per sip (**4**), capped at 18 points. When below 30%, stop away from service stations and open **B** for a two-hour car nap. At exhaustion the game brakes before a forced rest. At highway speed the clock and needs run at about four game seconds per real second. They accelerate to twenty while stopped and in town. Road pay is $6 per 10 miles driven. Game prices and time scales are adjustable in the source. See [motor courts](lab/motorCourts.md) and [visit scenarios](lab/breaks.mjs).

### Vehicle and traversal

In the Model Y select **Tab → Reverse** at rest. **S** reverses, **Space** brakes and **W** returns to forward drive. Use **Tab → Mirrors** for individually saved mirror angles. **/** cycles automatic, off, two intermittent modes and two continuous speeds. See [vehicle calibration](lab/vehicles/README.md), [driver checks](lab/vehicles/cabin.md) and [comparison worksheet](/vehicles.html).

On foot move toward a guardrail or a parked vehicle and press **Space**. Release direction over the roof to stay on it. Walk or jump down to board. Bridge edges still have boundaries. See [movement checks](lab/vault.md).

Switching tabs leaves the simulation running. Hidden tabs skip most drawing and advance in small steps. Press **Esc** first if you want to pause. A browser can suspend or throttle background tabs and the game discards catch-up beyond two seconds per wake.

[Hotel](/?hotel) · [Start driving](/?north) · [Bridge approach](/?gate) · [Malibu start](/?malibu) · [Chūō data lab](/?lab=tokyo) · [Northbound test notes](lab/north.md) · [Companion review](lab/companion.md)

Run `dev-server run --name wanderlust-california -- npm run lab:california-trip` to test a fresh assisted journey in one browser session. The [first hour](lab/north.md#one-continuous-california-morning--19-december-2026) covers breakfast, two service stops and charging. The [full drive](records/runs/california/fort-point.jsonl) reached Fort Point in 461 miles including city streets. It uses accelerated game frames and samples rendering.


## Ocean Avenue to the Pacific

[Take the California Incline](/?incline) in late afternoon with Autopilot on, or follow **G** from the guest room. Look for the left onto California Incline from Ocean Avenue. Take over at any time. The opening district extends farther up the coast, with a sloped approach, railings, foliage and more detailed street fronts. The route is an interpretation of the map. [Read the evidence and limitations](lab/incline.md).

* **?** (Shift + /) or **F1** opens the interactive keyboard. Switch between Driving and On foot, then hover, focus or click a key. **P** or the pause icon freezes play. **Esc** closes a panel, or pauses during normal play. Other panels leave the clock, traffic and driving live. Take care when opening them in manual mode.
* **T** opens the live route planner. Search, drag to pan, scroll to zoom or use Fit route. On the phone, the frame above **+** fits the trip, **Follow** restores speed-sensitive tracking and **X** expands the screen. The turn card previews the next street and another nearby maneuver. Between towns, it shows progress toward the next named waypoint or exit.
* **B** opens the bag. While stopped with Autopilot off or standing beside the car, open the trunk to move supplies. A meter option appears at the curb near the north end of Ocean Avenue. The meter is voluntary. At lodging, use **E** for the shower, sleep and wardrobe choices.

## The drive to breakfast

[Start approaching Pier Avenue](/?avenue=pier) and press **G** right away. Look across the intersection for cars on Pier Avenue, then watch the pedestrian cross 23rd Street and the light change. Autopilot continues to Bubuey's. **G** also gives you back the wheel. The full opening from Dewey Street uses these same streets. Your arrival phase will depend on when you leave.

Inland traffic follows 26 directed routes in Santa Monica. Under Traffic, **Normal** allows ten moving vehicles nearby, **Light** four and **Off** none. Lights and pedestrians still run. Four junctions have working signals. Their timing, equipment and traffic are simulated. [Compare the junctions](/avenues.html) or read [the measurements](lab/avenues.md).

## A morning in Santa Monica

Look for Kit jogging alongside Dewey Street and later sitting at Bubuey's. Approach on foot and press **E** to greet a local. Iman brings a laptop to breakfast and moves to Dune Café after lunch. Sol walks along Berkeley Street. Their schedules use the in-game clock.

[Join the morning crowd](/?district=sm&stop=bubueys&light=morning&table=inside) · [Visit after closing](/?district=sm&stop=bubueys&light=night&table=inside) · [Compare the changes](/living.html)

Bubuey's uses the weekday hours of 7 am to 4 pm every game day. Dune Café serves from 6 am until 7 pm. After closing, **Q** from a seat or **E** at the counter offers a wait until the next opening. Waiting advances the clock and applies rest and hunger. After a completed meal or takeaway purchase, **Repeat order** fills your basket at the same café. Review the current prices, choose a tip and pay. Manual saves retain orders and greetings.

See [Lab measurements](lab/living.md) for the visual comparisons and performance limits.

## Roadbook · Highway 1

[Approach Ragged Point](/?vista=ragged) or press **0** to choose a stop. **T** also searches for “vista”. After pulling in, **F** steps out. Use **E** by a guide or bench. Follow the boardwalk past the southern end of the Ragged Point bay to the bluff. Open **0** to wait for the light, **6** to frame a picture and **7** to save it. Save the trip from **Esc** to keep your field notes.

[Take a terrace table](/?district=creek&table=outside) or [sit inside Dune Café](/?district=sm&table=inside). **Q** orders and tips at the table. When the tray arrives, **3** eats and **4** sips. **1** and **2** use chips and water. **E** stands up. Remaining portions travel with you, including to benches. **B** shows the last receipt.

In a district with no active destination, **G** finds the highway and resumes cruising. To override an active route, choose **Join highway** in Travel. [Test results, map coverage and limitations](lab/roadbook.md).

## Turn off the highway

[Try the last 145 m to Cross Creek](/?drive=creek&near=1). Let the car turn onto the signed street or press **G** and drive it yourself. Select another destination with **T → Hands-free**. Town assist works in all three districts. It follows the mapped streets, allows up to 60 mph on open stretches (40 in heavier rain), slows for bends and traffic and may move a trapped car onto a clear lane. **R** remains a manual rescue. Malibu connects at a signed junction. Santa Monica and San Francisco have drive-through gateways.

At the café, use **E** at the counter, pick up to four items, choose a tip or leave it at None, and confirm. Staff hand over each item before the game charges your wallet once. **B** shows your receipt. Bubuey’s has its own menu. Daybreak and roadside stops retain their own counters. [See the Realism Lab measurements and limits](lab/junction.md).

## The terrace at Cross Creek

[Visit Solstice Café at golden hour](/?district=creek&light=evening). Walk through the centre opening with **W**. At the bar, press **E** and choose cold brew and confirm payment. Watch Robin reach across the counter, step outside, press **E** beside a terrace chair and use **4** to sip. **6** raises the camera on foot, the wheel zooms and **7** saves a photograph.

Try [Dune Café](/?district=sm&light=evening) and [Fog Bell Coffee](/?district=sf&light=evening) for the same service in two different settings. Prices on the menu come from checkout. The pastries are for display. The order transfers to inventory at the end of the server's gesture.

## Boardwalk · Work and personal style

[Start at Solstice Café](/?district=creek). Press **8** before shopping to make your first look free. Choose a gender, build, portrait, tint, eye color, hair and clothes. Rotate the 3D preview and choose **Save look**. Identity changes stay free. After setup, you can preview other hairstyles and clothes anywhere. Visit a shop for a new cut, color or purchase. Choosing a paid shop service first also completes setup.

* Walk forward with **W**. At the counter press **E** and pick the delivery. Follow the map to the named business, cross at the signal and press **E** at the receiving counter to hand over the package for **$12.50**. You can take a return parcel. There is no time limit. Press **B** for earnings, directions to the active delivery or cancellation.
* Press **T** and search **mall**. Choose a storefront and use Directions or Fast travel. [Canyon Court in Malibu](/?district=creek&stop=barber) and [Ocean Arcade in Santa Monica](/?district=sm&stop=boutique) each have three open shops. Haircuts cost $12, color $9, tops $24, jeans $16 and sunglasses $8. Select **Pay** to commit a change. Press **8 → Wardrobe → My wardrobe** to wear a piece you own. Each colorway is a separate item.
* A new trip starts with $50 in game currency. **Esc → Save trip** records your wallet, delivery, wardrobe and driver alongside the existing trip data. **Load trip** returns to that snapshot. Reopening the main game resumes the latest stable autosave. Prior saves without a driver keep the current profile.
* [Realism Lab results](lab/boardwalk.md) cover the captures, authoring constraints and limits of the prototype.

## Malibu at golden hour

[Drive into Cross Creek](/?drive=creek) or choose **Escape → Sunset drive · Malibu · Cross Creek**. Cruise starts on Highway 1 about 3.24 km from the district. **G** gives you the wheel, **M** enables sound and **U** hides the HUD. The two roads share a visible junction. The car turns inland and stops near the café.

[Walk there in evening light](/?district=creek&light=evening) or [visit after dark](/?district=creek&light=night). Go through the open centre of the café, order at the counter with **E**, then walk back outside. Stand beside a chair under the striped umbrella and press **E**. **4** takes a sip of your coffee. **E** stands up.

## World Builder · three California streets

Start outside [Solstice Café in Cross Creek](/?district=creek), [Dune Café in Santa Monica](/?district=sm) or [Fog Bell Coffee in San Francisco](/?district=sf). Walk forward with **W**, then press **E** by the counter. **T** opens travel. Search **Cross Creek** for the new Malibu district.

Read [AGENTS.md](AGENTS.md) and [World Builder](WORLD_BUILDER.md) before adding a location. Run `npm run lab:builder` to check placement and walk through each business.

## Sunset on Malibu Pier

Choose **Escape → Fast travel · Malibu Pier at sunset** or open [the ocean deck](/?dream). You start on foot at about 5:13 pm with your car at the landward entrance. The normal drive and the Malibu Pier map destination remain available. This shortcut sets clear weather, skips the walk down the pier and clears your route.

Walk between the two towers, passing the striped awning on the right. Face the open green coffee window halfway down the building and press **E** to order. Continue toward the water and turn right for the sunset benches. Approach from the landward side of the benches, press **E** to sit, then **4** for a sip. **E** stands up. Use **M** for sound. A pod of dolphins occasionally breaks the surface west of the deck. You can walk back or press **R** to return to your vehicle.

On foot or seated, **6** raises or lowers your handheld camera. Drag or use the arrow keys to aim, scroll over the game to zoom and press **7** to download a clean PNG. **U** hides the HUD. You can also use the camera at other locations. The viewpoint is at approximate eye height and hides the player model.

The pier footprint uses the existing map survey. Daybreak, Tide & Tackle, the furniture, lighting, wildlife and placement of the west terrace are original interpretations. Daybreak is a working walk-up window. Tide & Tackle is an exterior. The animals follow a repeated swimming path.

## One Perfect Afternoon

Open [the afternoon route](/?afternoon) on a hosted build. This optional start puts Moonbucks on the map about 700 m ahead, under clear skies at 5:29 pm. Press **M** for sound, **G** for highway assist and **F** once parked. Walk around the car, through the central aisle and up to the counter. Press **E** to order coffee. Take it to the beach and use **4** to sip. Cross at the open stretch opposite the station and walk toward the umbrellas. **E** greets the walkers when nearby. Return to the driver's door, press **F** and resume with **G**. The route is free roam throughout. There is no timer or forced sequence.

**Shift + R** or **Esc → Record drive** records up to five minutes of game footage locally. Press the shortcut again or click the timer to finish early. Switch on sound before recording for game audio. This uses the current canvas resolution and the browser’s encoder. The clip excludes the HTML interface, YouTube, microphone and desktop. Keep the tab active. The clock runs in real time even when gameplay pauses.

## Motion Lab

Try a short free-roam session. Press **M** to mute or unmute. Use **F** while stopped to step out through the driver's door. Cross the sand, listen to the change in footfalls, then return and drive up to Moonbucks. Park, walk in, order a cold brew at the counter and try a window seat with **E**. Stand in the aisle beside the seated customer to talk. The café, outdoor benches and lounge use different cushion heights. Try the shortcuts `/?walk=malibu` and `/?stop=moonbucks` to start on foot.

Open **Esc → Open Motion Lab** or `/?lab=human` to inspect the player rig outside the game. Scrub six motions, step by frame, vary speed and compare the recorded ankle paths to the solved ones. See [lab instructions](lab/README.md) for the measurement definitions and scripts.

## Highway assist

Press **G** on the highway, even from the shoulder or after a collision. Try [the wrong-lane start](/?recovery). Use **−** or **+** to adjust the target in 5 mph steps. The car slows in advance of curves, traffic and service bays. Passing uses indicators and waits for a gap. On tight turns the traffic model staggers cars and defers new passes. Cruise brakes and checks for a low-speed path into traffic. It can back up, turn and use a clear passing lane. When trapped, it fades to a nearby clear spot. If no safe gap is available, it returns control to you. **WASD** or **Space** cancels assist. The speed limit is the maximum requested speed on a clear stretch.

In cockpit view, reverse gear activates a rear camera with steering guides. Nearby traffic can trigger side warnings.

On foot, press **Space** once to jump. Run with **Shift + W** to carry more speed into takeoff. Water reduces jump height. Aim before jumping as control is limited in flight. Land before boarding.

## Roadside stops • Interlude

From a standstill, press **F** to get out. The Model Y opens the left front door, pivots the driver in the seat and places each foot separately. Wait for the latch or hold a movement key to continue afterward. When boarding from the other side, allow a few extra seconds for the walk around the car. If the driver's side is blocked, move the car or wait for traffic. **R** remains an instant recovery control. The other rental models have simpler boarding.

**G** hands over steering and acceleration on the highway and in town. Press **G** again or use a driving control to take over. Cruise steers from the current offset, with limits on acceleration changes, steering rate and corner speed. Braking takes priority. These are game mechanics.

Open any of these paths for a short visit on foot, with the car outside. Use **M** for audio.

| Path | Things to try |
| --- | --- |
| `/?stop=moonbucks` | Walk up to the cooler on the right. The panel slides aside. Use **E** to pick up a bottle and pay at the counter. |
| `/?stop=dune` | Walk to the counter and order takeaway. Approach a chair, press **E**, then **4** to sip coffee. |
| `/?stop=mariner` | Sit by a reading lamp or visit the front desk for a wake-up call. |
| `/?stop=surf` | Browse the three board finishes and try a wrap at the display or desk. |
| `/inside.html` | Compare earlier and current captures in the hosted review. |

**B** lists supplies. **1** opens chips, **2** drinks 125 ml from a 500 ml bottle, **3** takes one of three bites and **4** takes one of three sips. Counts include the current container until you finish it. **Q** returns the last unpaid item or stows a held drink. In the car, partial drinks appear in the cupholders. **Z** starts or extinguishes a cigarette. It takes about two minutes to burn down in still air, less with an open window at speed. Actions use game time and pause with the game.

The shared item state survives boarding, walking, sitting and manual saves. Loading a save restores completed portions, the burn state, location and seat. An unfinished bite or sip restarts from the last completed portion. Unpaid baskets and active checkout animations are temporary. The menu, street façades and room furnishings are illustrative. The reusable room scenes and gestures use procedural animation with approximate hand contact. The hotel lounge and reception are public spaces. Rest still advances time at the desk.

## Malibu • On foot

The Malibu beach shortcut starts level with the opening in the beach rail. Press **F** while stopped to step out, then **W** to head for the water. Use the arrows to turn the camera. Hold **Shift** to run. Face the ocean and turn right along the sand for the first tall ridge. Traffic may use the highway while you cross it.

Open `/?walk=malibu` to start at the foot of that ridge, facing the surf. Walk forward to reach the shallows. The Model Y waits beside the surfboard rack with its nose toward the road. Press **F** near the car and **W** to drive through the opening. Turn to join the highway. Use **E** by the bench to sit or stand.

Off-road tires have more rolling resistance and less grip. Each wheel samples the ground and drives a damped spring. Tires and footsteps leave shallow depressions in the detailed dune mesh until the tile unloads. These depths and the spring settings are gameplay estimates. The simulation omits granular sand transport, tire flex and full suspension linkages. The ridges are art-directed and the water remains limited to wading.

## Wanderlust Realism Lab

The opening 100 metres include a beach gateway on the left. Press **C** three times from chase view to inspect the cabin, drag or use the arrows to look around, and press **F** at a stop to walk. Normal level-ground speeds are 1.48 m/s walking and 4.38 m/s running. Sand, grades, water and coffee affect speed. The Realism Lab includes normal-speed and slow-motion comparisons of both gaits. In Driver side and Passenger side, check the position of the driver after changing cameras on the southbound highway.

[Lab instructions and measurements](lab/README.md) cover the Blender masters, reviewed scans, camera comparisons, motion replay and site templates. After the build, run `npm run lab` to reproduce the review page.

## Malibu • Personal edition

Press **8** or choose **Customize driver & vehicle** from the pause menu. Drag the preview to rotate. Switch between portrait and full length to check your outfit. In Vehicle, change the current model's paint and zoom in on either California plate style. A single plate follows you between vehicles. Use up to seven letters, numbers or spaces. Empty plates revert to COAST. Press **Save look** to store the look in this browser. Ready-made characters come with their own hair and clothes. To change those, choose **Custom figure**, or **Use custom figure** at a barber or clothes shop. Press **Escape** to cancel. A saved trip restores the paint colors it recorded. New trip snapshots also include the plate and driver look.

On a phone or tablet the same game is played with fingers. The stick at the left drives, steers and walks, the buttons at the right change with what you are doing: **Self-drive**, **Use**, **Get out** and **Brake** at the wheel, **Run**, **Use**, **Get in** and **Jump** on foot. Drag anywhere else to look around. Hold the phone sideways. The map waits behind its tab at the left edge and stories open only when you tap **Guide**. `?touch=on` shows the controls on any screen, `?touch=off` hides them. The first load is about 44 MB when the server sends it compressed. Checked in an emulated phone with `npm run lab:phone`.

Use **WASD** to move. Hold **arrow keys** or drag to pan continuously and tilt in any gameplay camera. **Home** resets the view. Looking around keeps highway assist engaged. Text fields and embedded apps can take keyboard focus. Click the scenery to return control to the game.

On the Model Y, **F** swings a front door and animates the driver stepping through it. Near services the game favors the curb side. Elsewhere on the highway it tries the left side first. Movement or free look skips the transition. Door and limb contact is approximate. Other vehicles keep the quick transition.

At Moonbucks, order a cold brew at the counter and pay. Press **4** for each of three sips. The travel bag shows how many are left. Return to the car and look down toward the front cupholder. Malibu Pier is about 2.25 km up the road. Park, walk out onto the pier and press **E** near a visitor to talk or beside a bench to sit. Press **E** again to stand.

Use **Esc → Save trip** while seated to keep your place, parked car, remaining coffee and next destination. In a normal game, saving a stable trip also refreshes automatic resume. Reopen the main game in the same browser profile to continue. If you travel farther, **Esc → Load trip** still returns to your manual save.

To reproduce the customized in-game captures, run `CUSTOM_DRIVER=1 node art/light-view.mjs dist/personal stepping coldBrew tail driver passenger`. See [DATA.md](DATA.md) for the MakeHuman and Carnegie Mellon sources.

## Malibu • In Motion

Press **6** for tracking, drag to the driver's side of the white Model Y and scroll in. Try **J** to open and close the window. Press **7** to save a clean photograph. Press **6** again for chase view. Stop and use **F** to step out. The front seats, driver, controls and tint now have exterior geometry. The tracking view shows the articulated driving hands. The standard rear views skip the hidden hands and legs for performance. The first-person cockpit keeps its existing separate shell.

Walk and hold **Shift** to run. Each leg spends part of its stride pushing against the ground before swinging through. On the walkable beaches, the ankle targets sample the slope. Denim darkens in water and dries on land. The windbreaker is an original skinned mesh with a Malibu surf print. The driver is still stylized, and clothing can intersect the body in extreme poses.

### Highway foam fix

On the longer California route a swell could exceed the 32 cm difference between the sea and the carriageway. This produced moving white patches even in clear weather. Wave height now depends on available vertical clearance. The upper bound is 19 cm below the road surface and 8 cm below the normal dry verge. Surveyed deep coastal sections retain full wave height. District water polygons use their own elevation. Wet-road reflections are a separate effect.

To review the same positions and wave times used for the regression check, use a local Chromium installation with the project dependencies installed.

```sh
node shoreline.test.mjs
node art/light-view.mjs dist/motion-test pools pools2 ventura wetRoad driver open tail trail sprint cabin strand
```

## Pacific Surf

Start a fresh California trip. Press **M** to mute or unmute. For a quiet crossing, turn traffic off in **Drive**. With the car stopped, press **F** to step out. Walk about nine metres in the starting direction and look left across the highway for the blue **BEACH ACCESS** sign. Use **WASD** and drag to look around. Follow the gap in the railing down to the water.

Walk along the foam line and look back at your tracks. The next wave can erase them. Wading slows your stride, changes your footsteps and leaves ripples around your legs. Listen for the rumble and the breaking crest followed by the fizz of water on the sand. Back in the car, compare the sound from the driver's seat with the window open and closed using **J**.

Two parts of the opening coast support shallow wading (route stations 15276–15455 and 15700–15778 metres). Swimming remains out of scope. The simulation uses an approximate beach slope sampled on a four-metre grid and analytic waves. Some beach props have no collision.

### Reproduce the shoreline review

With dependencies and Chromium installed, use the following commands. The close-up views use fixed cameras. The stroll and prints views use the walking camera. The WAV is a scripted listen through the game's sound system.

```sh
node art/light-view.mjs dist/surf-test strand cove dunes jetty squall shore sunset stroll prints ebb budget
node art/surf-audio.mjs surf.wav
```

## Malibu • Coast Road

Start a new California trip and choose **Drive → Midday** and **Clear**. The beach opens on the left. Continue north past Moonbucks for approximately 250 metres from the starting point. Look right at the stone walls, planting and windows. Stop near the cedar screens and press **F** for a closer walk. Try the same stretch at sunset.

This pass concentrates on street-facing homes and the landscape of the opening stretch. The new residences are exterior scenery, with simulated rooms behind the glass. Their shapes reuse the existing mapped bounds and height estimates. The four façade styles and decorative planting are interpretations. Home interiors, garden collisions and individual street props are outside this pass.

For the matched views run `node art/light-view.mjs dist/road-test day villas bay shore drive grove town sunset rain`. See [DATA.md](DATA.md) for credits and asset preparation.

## Pacific Light

In California, choose **Drive → Graphics → Cinematic** at sunset. Hide the instruments with **U** and watch how the poles and guardrails cast shadows across the asphalt. Restore the instruments, switch to **Rain**, then use **Tab → Driver** to watch the sky and the road reflections change through the windshield. Try **Night** for the headlight view.

Cinematic meters exposure on the GPU, shades contact between nearby surfaces and spreads bright reflections across multiple scales. Light skips the exposure meter and contact shading. Sky reflections refresh periodically, so they can lag behind rapid weather changes. The sun follows a simplified daily arc. Lighting is an artistic approximation.

For reference renders with a local Chromium installation, run `node art/light-view.mjs dist/light-test sunset day rain ocean night cabin light fog`. The order matters because the road stays wet after rain. Set `CHECK_SEQUENCE=1` to render two extra frames at sunset to check consecutive exposure passes. The capture script uses a fixed simulation step, a seeded random source, a 1152 × 648 viewport and the live game renderer.

## Malibu One • Pier study

Read [the product vision](VISION.md), [the engine decision](ARCHITECTURE.md) and [the free asset register](ASSETS.md) before planning the next change. [DATA.md](DATA.md) records credits and distribution terms.

Press **T**, search for **Malibu Pier**, select **Fast travel** and use **F** at a standstill. Walk through the pier entrance. Approach either row of wooden benches from the center of the deck. Press **E** to sit, drag to look around, then press **E** again or walk to stand. If you bought a cold brew earlier, use **4** to drink it here. The road trip still uses timed items.

## Swell edition

Start in California. Press **V** or choose **Rentals** in Drive to find a Swell office. Take your car to the stop and unplug it before renting. Press **F** to get out. Walk through the sliding doors of the blue office on the left of the main shop, walk up to the desk and press **E**. Choose a vehicle and confirm. After collecting the keys, walk out to bay **01** and press **F**. Driving earns trip credit.

The price covers the entire rental. The Laguna RS costs $9.50, the Sierra 4×4 costs $14 and the Solstice GT costs $18. Reclaim the Model Y at any Swell desk for free. Each exchange replaces the car at the stop, so you only control one vehicle at a time. The original endless mode has no rental service.

At the roadside shops use **E** at the shelves for chips or water and pay at the counter. Pick up a meal or cold brew there too. **E** by a window stool sits you down. Press **E** again or move to stand. Use **1–4** to eat or drink in the car, on foot or seated. In the car this briefly switches to the driver’s view. **Z** toggles smoking on foot and in the car. Use **L** to lean out, then drag to look around the cabin.

Traffic slows for your character and checks for contact as it moves. A sudden crossing can stop a car abruptly. Walking uses a procedural gait and approximated collision shapes. Tight camera angles and props near a hand can still clip. The new shops use hand-built geometry and share some fixtures and staff models.

## Nocturne edition

Use **G** for highway assist, **6** to enter the tracking camera and **U** to hide the instruments. Drag over the scenery to choose an angle. Roll the mouse wheel to move the camera nearer or farther away. **Home** or a double-click resets the rig. **6** returns to chase view. Press **7** in any game view to download a PNG of the rendered scene at the current drawing resolution. The saved image omits the interface and browser overlays. Tracking can clip through nearby scenery or another vehicle.

For a night drive, select Night and Rain under Drive. Wet tires throw spray, and the road noise builds with speed. Press **5** or choose **Tab → Beams** to cycle Auto, Low and High. Auto selects high beams on a dark open road and dips them in rain, fog, slow traffic or when another vehicle appears ahead. The decision uses a simplified area ahead of the car and can miss traffic around corners.

Choose **Drive → Graphics → Cinematic** for live reflections on the Model Y and a short motion blur on the moving scenery. One part of the reflection updates at a time, so it can briefly lag. Light skips those effects. Adaptive can fall back to Light to keep the game responsive. Rendering resolution can vary with frame time in all modes.

## Pacific edition

Choose **Tab → Driver** to see the instrument screen, mirrors, steering controls, and animated grip. The cluster shows nearby cars relative to your direction of travel and the watch follows the game's clock. The cabin is a Model Y Performance interpretation modeled from Tesla’s owner’s manual. Some parts are shared between vehicles. Grip, reach and smoking poses are animated approximations, with possible clipping during extreme steering or camera movement.

Choose **Drive → Rain**. Press **/** or choose **Tab → Wipers** to cycle Auto, Off, Low and High. Automatic speed responds to rainfall and driving speed. The sweep continues to its parked position when switched off. Try lowering the driver’s window with **J**, turning the camera and enabling sound with **M**. Rain is projected onto the windows using camera rays and the scene depth buffer. Cinematic quality also traces reflections against visible geometry on flat pavement, so objects outside the camera view can disappear from reflections. Light mode skips those reflections.

## Malibu survey area

The most detailed stretch spans about 6.5 km of the coast. At the start, use the layers icon beside the map zoom buttons to display the USGS aerial imagery. The dashboard screen mirrors that change. Press **T** to visit **Carbon Beach**, **Malibu Pier** or **Surfrider Beach**. Fast travel places the car on the highway. At Malibu Pier, use **F**, walk around the car and across to the entrance, and follow the timber deck all the way to the far rail. Hold **Shift** to run. **R** returns you to the car.

The land, building-height estimates, canopy distribution and distant mountain profiles use survey data. The ocean follows a mapped coast with animated breakers. The road surface stays level, and the pier, homes and landscaping combine measured positions with original designs. Window interiors are illustrative and the pier buildings are exterior scenery. These are fixed samples. No live 3D map service is needed. The first load includes new textures and elevation data. The optional rebuild instructions are in art/california/README.md.

## Try a drive

1. Press **G** to cruise, **C** to cycle cameras (three presses from the start for the Model Y driver’s seat), **M** for sound and **U** to hide the instruments. Cruise starts at 85 mph. Change the target in 5 mph increments using the minus and plus keys or the Drive tab. Without a destination the car turns at either end of the highway and takes service breaks on its own. Use G again or any driving control to take over.
2. Press **T** and search for a place. Select **Directions** to highlight a route on the minimap, **Hands-free** to let the car follow the highway and town streets or **Fast travel** to jump to a supported stop. Names along the highway lead to roadside positions near their towns. Santa Monica, Cross Creek and San Francisco include small local districts. Turn at the signed intersection in Malibu. At the end districts, drive through the green 1 marker in the outbound lane.
3. Search **Moonbucks**, choose **Hands-free** and wait until the car stops. Press **F** to get out. Walk around the nose of the Model Y to the charger on the shop side, then press **E** to connect. Wait for the cable to attach. Walk forward through the doors while the battery fills. At the counter, sidestep left to the snack shelves or right to the cooler. **E** takes an item and **Q** returns the last one. Walk to the cashier and press **E** to ask about the area, add a meal or cold brew, and pay. Unpaid goods return to the shelves if you leave. Keep walking past the cooler for the restroom. Walk back outside and get in with **F** near the car. **B** opens the travel bag. Use **1** to eat chips or **2** to drink water. Start with $50 and earn $2 every ten miles. If you are out of power, the travel bag offers roadside assistance.
4. Fast travel to Santa Monica, Cross Creek or San Francisco and press **F** at a standstill. Drag to look at the storefronts and walk into the local café. Press **E** by the counter. The surf shop offers car wraps and the hotel changes the time of day. Return to the same car with F nearby or R from anywhere on foot.
5. Open **Esc** and save the trip. Load it from the same menu in the same browser and origin. There is one local slot. Loading restores the saved position with cruise off. Entries include location, car, paint, clock, destination, cruise speed, weather setting, battery, fuel, mileage, visits and supplies. Private browsing, file URLs and clearing browser data may affect storage.

## Driver’s seat

[Counter pickup and shoulder views](docs/malibu-contact.md) shows how the clerk sets down your order and how the driver turns to look behind the car.

Press **Tab** and select **Driver**, or press **C** three times from the initial camera. Adjust your eye height and field of view in Cabin. These settings persist locally. Press **M** for road sounds and **U** for a clear view. Drag in any direction to look around. The view stays where you leave it. Double-click the scene or press **Home** to face forward. Press **Tab** even with the HUD hidden to access Cabin. Close an expanded CarOS screen first.

Try the physical controls with the HUD visible. Hover to find the switches. Click the driver’s door switches for the window, a sun visor to flip it down, or an overhead light for reading lights. Hold the middle of the steering wheel to sound the horn. Click the left wheel button for music, or scroll on it for volume. The right wheel button switches cruise on and off, and scrolling it changes target speed.

Click the dashboard display to open CarOS. The live readouts include speed, charge or fuel, clock and assist status. The mirrors share one rear camera, refreshed up to ten times per simulated second. The steering wheel and hands move as you turn. Rain collects on the windscreen and a wiper clears it. Camera pitch, roll and vibration respond to acceleration, braking, cornering and the shoulder.

Use **J** to roll the driver's window down or up. **K** rests your arm on the sill. **L** leans through the open window. Drag to look along the coast. Closing the window brings you back inside. **Z** toggles a cigarette and the corresponding hand animation. **Y** lifts your viewpoint through the sliding roof on the Sierra 4×4. The Model Y has fixed roof glass. These are first-person game actions, with no full-body climbing animation. Use the Cabin menu to access these actions independently of CarOS. The cockpit is a shared original design, with vehicle-specific upholstery, a tinted glass roof on the Model Y, and a shared layout. Mirror crops are taken from one wide rear camera. A two-link arm solver follows the moving wheel and blends between three hand poses. Hand placement is approximate. The wheel travel is compressed at full lock, and contact can still clip during transitions.

## CarOS

Click the map or press **X** to expand the selected app. Use the mouse wheel or + and − on the map to change scale. Drag the vehicle to rotate it. While cruise is active, the studio view switches to a live lane diagram. The map follows you, with nearby Malibu footprints drawn from the same sectors as the 3D scene. **Where to?** or **Directions** opens the wider route planner. Search the built-in towns, landmarks and service locations. Try Moonbucks, MacChirp, Coop Fried Chicken, Taco Chime, Crust Hut or Eight Twenty on the highway.

**Apps** shows the launcher. **Split** pairs a selected app with the map. **−** minimizes CarOS to a tab on the edge. **U** hides the interface and leaves edge tabs for CarOS and floating windows. A floating video keeps its size and position. You can restore each one independently. The display switches between light and dark with the game clock.

**Music** includes two original instrumental tracks, Sunset Keys and Night Drive. **N** cycles between them and off. The live list puts a regional station first based on your position along the highway. KCLU serves Southern California, KCBX the Central Coast and KALW the Bay Area. Selecting one contacts that station’s provider directly. Playback depends on connectivity, codecs and station availability. The arrow opens the station website. **Add audio files** creates a session playlist from your device. Files stay on your device. **M** toggles game sounds. Music has a volume slider and the YouTube player has its own controls.

**Browser** has six tabs, a URL bar, bookmarks stored locally, and history for addresses entered in the app. HTTPS pages load in sandboxed frames. Some sites block framing or require cookies or browser capabilities unavailable in this mode. Open those sites externally. Spotify opens the official site in a separate browser window, subject to popup settings. YouTube links go to the in-game player. The float icon detaches the browser over the game. Drag by the title bar, resize in the corner and dock or minimize it.

[YouTube](/?app=youtube) opens a video grid. Browse by category, star a favorite on this device or add a video to the session queue. **Browse** opens the collection beside a playing video. **Full YouTube ↗** opens the actual website in a browser window. Type a query before clicking to open results. Drag a video link onto the CarOS YouTube pane or paste it into the field. In the supplied build, keyword search filters a starter collection and offers a link to search all of YouTube in its own window. **YouTube account ↗** opens your library there. Paste a link into CarOS and select **Play**. Paste another link and choose **+ Queue**. After the last video in the player ends, CarOS requests the next queued link. This uses the official YouTube IFrame Player API. The player retains its standard captions, volume, seeking and quality controls. Playback, embeds and autoplay depend on YouTube, browser preferences, network and location. Use **Playlists** to visit your own library on YouTube. Queued links are kept only for this session and thumbnails are requested from YouTube. Open externally if a video cannot play.

The player accepts a video or playlist URL, including youtu.be links. **Play** loads the official embedded player and sends a request to YouTube. Use the hosted game for playback. Some videos, networks and browsers restrict embedding or autoplay. A direct YouTube link appears below the player. **Float video** keeps the same player running over the map. Move the pointer over the video to reveal a handle above it and drag to move. Drag any edge or corner to resize. Click **16:9** to switch the frame to 2.39:1 for wide movies. The minimum height is 200 pixels. Black bars encoded in the source may remain. Floating controls fade after 650 ms of inactivity. The compact top buttons minimize, dock and close. **O** toggles docking. Select **Minimize** under a docked video or **−** above a floating video. The backtick key also toggles the edge tab while the game has focus. The player stays mounted and the game sends no pause command. YouTube and the browser decide whether playback can continue while out of view. Use the red edge tab to restore its saved size and location. Switching apps floats a playing video. Stop closes it. Click the game to return keyboard focus. The floating window stays within the game tab. YouTube controls its own player chrome and ads.

**Open on phone** shows QR links for the current YouTube video and the Spotify website. QR codes are generated locally. Your accounts stay with the providers. There is no Spotify game player, sign-in or library sync. See [Spotify Developer Policy](https://developer.spotify.com/policy) and [Google device authorization requirements](https://developers.google.com/youtube/v3/guides/auth/devices).

**Drive → Handling** in the CarOS sliders menu switches manual steering for the whole fleet. **Arcade** is the default. Tap **A** or **D** for a small correction, hold for a bend and release to unwind. Hold **Space** briefly to swing the rear out, then release it to recover. **Touring** restores the earlier, slower steering. Your browser remembers the selection. Steering or braking takes over from Autopilot. Press **G** to resume.

When braking, look for the nose to dip, then settle on release. Hold a bend to feel weight move outward. The surface under each wheel drives the suspension. A gravel shoulder is rougher and gives less cornering grip in Arcade. The tire sound follows the slide and quiets down as you recover. **Drive → Graphics → Light** uses simplified suspension. The [handling lab](lab/handling.md) covers the tests, measurements and tradeoffs.

**Drive** also controls traffic, cruise speed, graphics, weather and time. Set traffic to Light or Off for a quieter drive. This preference is stored locally if browser storage is available. Cinematic mode holds the full game render scale (up to 1.3× CSS size) with depth shading, glow and film processing. This can cost frame rate, especially on integrated graphics. Adaptive can turn these off at low frame rates. Light skips these effects. Dynamic weather cycles between clear, marine layer and rain. A manual choice holds until changed. Time keeps running after selecting a preset.

**Arcade** offers Coast Pairs, a memory game, and Launch Test, a timed reaction game. Click the game name to start over.

## Controls

| Keys | Action |
| --- | --- |
| W / S | Accelerate, brake, reverse or walk |
| A / D | Steer or sidestep |
| Arrow keys | Look left, right, up or down |
| 8 | Customize your driver and current car |
| Mouse drag | Look around |
| Tab / Home | Cabin menu / center the view |
| Shift | Run |
| F | Leave or return to the car |
| E | Services, seating, conversation or highway access |
| T | Travel, directions and fast travel |
| G | Autopilot on or off |
| ? / F1 | Interactive controls |
| − / + | Cruise target from 20 mph to the selected car’s limit |
| X / I | Expand screen or switch to Drive |
| J / K | Window / rest arm on sill |
| L / Y | Lean out / rise through Sierra roof |
| Z | Light or put out a cigarette |
| N | Cycle original music or turn off |
| B / Q | Bag and service finder / return last item |
| 1 / 2 / 3 / 4 | Chips, water, meal or coffee |
| 5 | Headlights |
| 6 | Tracking camera while driving, handheld camera on foot |
| 7 | Save a photo |
| / | Wiper speed |
| [ / ] / backslash | Left signal, right signal or hazards |
| O | Float or dock an active video |
| U | Hide or restore HUD, leaving edge tabs |
| V / C | Find a rental office or change camera |
| Space | Jump on foot, handbrake while driving |
| 9 | Toggle performance readings |
| R | Recover on a road or return to car |
| M / H | Toggle sound or hold horn |
| P / Escape | Pause, save, load or close a menu |

## Simulation

One game day lasts 72 minutes of unpaused driving. The hotel and service choices advance time. The bars show remaining food, hydration, restroom comfort and battery or fuel. Low values generate reminders. Empty needs limit speed and food or water depletion prevents sprinting. An empty tank prevents acceleration. Each vehicle has its own energy reserve. The Model Y Performance uses [Tesla’s US specifications](https://www.tesla.com/modely) as targets. It has a nominal 306-mile range, 155 mph top speed and a dry 0–60 mph time of approximately 3.3 s with a one-foot rollout subtracted. The game approximates regeneration, braking, loss of grip in rain and higher consumption at speed. Cruise accelerates more gently than full manual throttle. Its maximum is a game setting, independent of real driver-assistance limits. Battery top-ups take up to 39 seconds, depending on the initial charge. The car must stay parked while connected. Use B to unplug early. FSD in this game follows the highway geometry. It slows for bends, stops and service breaks. Stations are fictional and spaced every 4.8 km for gameplay.

The highway uses an approximately 727 km road line with widened shoulders and gaps in the coastal barriers. The terrain, lighting, vegetation, signs, buildings and vehicles are artistic approximations. The route, waterfront districts and original fictional endless drive are separate scenes. The city maps cover about 1.5 km by 1.5 km each. Locations outside the built areas are represented by highway stops. There are no real-world directions, traffic feeds or live searches.

Driving on local streets uses simplified grip and collisions. The game’s hands-free option follows a prerecorded geometric path with curve speed control and lane offsets. Highway traffic chooses speeds independently, maintains a following distance and signals before changing lanes. The assist checks gaps, overtakes and returns to the travel lane when there is space. It can still move abruptly during turnarounds, at service pullouts and in tight bends. Highway traffic stops at contact to avoid dragging the player. There is no deformation or damage simulation. The smaller districts use simpler traffic. Press R to recover from a tight spot. It has no connection to a vehicle or real-world driving system. Pedestrian reactions and conversations are scripted. Small props can clip. The locally computed directions use an approximate undirected street graph. The first and last metres may cross a sidewalk or parking area. Real elevation samples shape the Malibu hillside near the starting point. Road height and other regions are still approximations. Full cities, photorealistic people and AAA scenery remain future work.

## What streams as you drive

The hosted build requests the current and adjacent 600 m sections of mapped building data near Malibu. It releases older sections as you move. The portable version reads those same sections from the HTML file. The data comes from a fixed OpenStreetMap snapshot. The game generates façades, shaded windows, decks, railings and rooftop details. Terrain uses public elevation samples near spawn. The sky, houses, roads and shops are a stylized reconstruction. Most buildings are scenery. The highway has a limited walkable strip, while the two small districts offer more space to explore.

## Vehicles and scenery

The white crossover is an original approximation of the Model Y. Vehicle names are descriptive and there is no affiliation with Tesla. Third-person walking uses skeletal animation with a following camera. The highway attendant shares that model. City pedestrians use simpler procedural bodies.

The red Solstice GT now uses a simplified version of Car Concept, with new material finishes, separate rolling wheels, animated steering and a live dashboard. All four cars support the driver’s seat. Cockpit view softens the synthesized surf, tires and engine harmonics. Traffic pans as vehicles pass. On foot, footsteps follow your stride.

Instanced meshes bring scanned coastal cliffs, rocks and vegetation into the existing road chunks. Sailboats, palms, birds, foam, utility lines and a staffed café add detail along the drive. Distant slopes are still approximations. Cliff and plant scans repeat, sailboats rock in place, and the shop and staff share a common design along the route. Collision is approximate and focuses on buildings, counters, pumps, road edges and other vehicles. The nearest road and terrain chunks load from the packaged data as you move. No API keys are required.

See [art/README.md](art/README.md) for the optional Blender asset pipeline and visual comparison harness. The base drive targets laptop WebGL 2, with a 1.3 device pixel ratio cap, adaptive render resolution, a 2048-pixel sun shadow map and distance culling. There is no hardware frame-rate guarantee. The portable build intentionally bundles its resources into a single HTML file, so a large Vite chunk warning is expected.

## Optional YouTube account access

The supplied build uses no Google project credentials. Signed-in browsing takes place on YouTube. A hosted deployment can opt into read-only library access using Google Identity Services. Enable YouTube Data API v3 in a Google Cloud project and register an OAuth web client with the exact authorized JavaScript origin. Set the public client ID as VITE_YOUTUBE_CLIENT_ID before running Vite or building. No client secret belongs in this game. Configure Google consent, test users, disclosure pages and any required verification before distribution. Use HTTPS or localhost. This option is unavailable on file URLs.

**Connect YouTube** loads Google's script. **Continue with Google** requests youtube.readonly. Search, popular videos, playlists and their contents, subscribed channels, recent videos on those channels and liked videos use paged YouTube Data API requests. For signed-out public search, optionally set VITE_YOUTUBE_API_KEY to a browser key restricted to the deployment origin and YouTube Data API v3. These Vite values are public in the built output. Keep local configuration out of source archives. Results can be sent to the standard player. The temporary grant stays in memory. Disconnect clears it and requests revocation. The player keeps its separate YouTube embed restrictions. Access to private playback, Premium status and the personalized YouTube homepage is not implied.

- https://developers.google.com/youtube/iframe_api_reference
- https://developers.google.com/youtube/v3/docs/playlists/list
- https://developers.google.com/identity/oauth2/web/guides/use-token-model

## Develop

Run `dev-server run --name wanderlust-malibu-clock -- node lab/malibuRealtime.mjs` to drive Moonbucks to the pier with the normal animation loop. The lab fast travels to the approach before measurement.

Run `npm run lab:pier` for the sunset deck, restored bench, camera and car door. Run `npm run lab:malibu-trip` for the full walk back and the five-launch coffee and save regression. Both use disposable browser data.

Use Node.js 22.12 or later. The downloadable source omits the Mixamo mesh. From the project directory use a Python environment with NumPy and Pillow to prepare the local game asset once. The script fetches the Michelle example from threejs.org, verifies its checksum and converts it for the game. An optional local input is supported with `python3 art/driver.py /path/to/Michelle.glb`. See DATA.md for usage terms.

```sh
npm ci
python3 -m pip install numpy Pillow
python3 art/driver.py
npm run dev
```

The browser game does not look into `places/`, `hanoi/` or `godot/`, which are Godot projects with pages of their own. `vite.config.js` keeps them out.

Run `npm run build` for a static site in dist and a self-contained dist/Wanderlust.html. Use this command for releases. It stages the game and keeps one distinct offline rollback at `dist/Wanderlust-previous.html` after the first update. A bare Vite build skips retention. Open the rollback file separately to play the previous version. It contains no player save data. The build removes obsolete hashed JS and CSS entry files after checking HTML references. Reports and source packs have their own lifetimes. The latter embeds textures, fonts and map data. DATA.md covers asset licenses, map sources and optional data refresh.

Run `npm test` with Chromium. Set CHROMIUM_PATH or use `npx playwright install chromium`. Tests advance a fixed simulation clock, render selected scenes and exercise both California and the original endless mode. The test suite includes acceleration, lane changes, a stationary vehicle collision, pedestrian yielding, rental pickup and return, shopping, seated drinks, cabin actions, screen and floating window transitions, bookmarks, a mocked YouTube iframe and a highway round trip with simulated service stops. Run `npm run lab:stops` for the live walking, charging, shopping, caffeine, exhaustion and motel scenarios. `node lab/vault.mjs` runs the contact and movement checks. `npm run lab:vehicle` includes the café walk, driver door, reverse, mirror and rain replay. It does not test live video delivery. These are behavior tests. Measure rendering performance on your target laptop before tuning draw distance or quality.

### Compare any stretch of the drive

Open **Travel** with **T**. The live coordinate readout below the map follows your position and camera bearing. **Compare here** opens the highway field viewer in another tab with a clean game frame, a north-up USGS aerial, the road profile and available reference photographs. Move the distance slider or enter a fractional mile to inspect another spot. The local frame clears when you change position. Earth and Street View open externally. In town, use the two external links directly. The portable file omits the separate highway viewer.

Use `/?mile=314.55&hour=19.067&view=driver` to test the north Big Sur evening transition or `/?coast=bixby&hour=16.4&view=driver` to drive the bridge approach. These test starts leave ordinary saves alone. The hour is a local solar-time approximation. See [the route and lighting study](lab/coastLight.md) for the coverage audit and test procedures.

### Central Coast scenic drives

Open Travel with **T**, then the highway mile picker. Choose **Gaviota to San Luis Obispo** in afternoon light or **San Luis Obispo to Gaviota** in the morning. Press **G** to take the wheel. For a short look at the tunnel approach, open `/?mile=116.34`. The complete drives are `/?coast=valleys` and `/?coast=ranches`. The offline document contains the same presets.

Use `npm run lab:central` for the before-and-after gallery with regional photographs, `npm run test:central` for the two long simulations, and `npm run test:tunnel` for the rainy drive through Gaviota.

Use `npm run lab:hill` after changing suspension, grades or the chase camera. It checks uneven frame times, reverse travel, sideways slides, a moving highway origin, streaming jumps and kerbs.

Use `npm run lab:first-look` after changing characters, clothing or avatar loading. It delays, reorders and fails the avatar downloads on the first character screen, and checks that the generated figure is never drawn with a ready-made one. It also checks the wrist and packet contact one second after switching directly from a cup to a packet.
It also checks that the selected character can still bring coffee to their lips after a switch and that the previous skeleton releases its bone textures.

Use `npm run lab:hands` after changing how a person holds something. It measures the default woman and man holding a coffee and a water bottle, standing, walking, seated and drinking: wrist angle, palm and fingertips on the surface, rim at the mouth and elbow height. Then it does the same for a packet, a lunch box, chips, a burger, a cigarette and lighter, a handlebar and a fishing rod. `PART=pf-drinks`, `pf-things`, `pm-drinks` or `pm-things` runs a quarter of it, so the four can run side by side. It also measures the whole-body pose this replaced (`?hold=off`), which must fail the same limits. `REVIEW=<folder>` saves the views; `node lab/handsView.mjs <folder>` captures the same hands in the real game and the driver's seat. Set `EXTRA='&cabin=classic'`, `'&hold=off'` or `'&steady=off'` to capture what each change replaced.

Use `npm run lab:gear-hands` to measure palms against the surfboard, dog lead, rail, crank, paddle and fishing rod in the game. Set `REVIEW=<directory>` to save six fixed views. [See the contact measurements and comparison images](lab/people.md#19-december-2026--food-and-shore-gear-after-pr-4).

Use `npm run lab:cabin-hands` after changing the driver's seat. In the real game, 300 km from the world origin, it seats the default woman and man at the wheel and measures their own arms: hands on the rim straight ahead, through a turn and lock to lock, wrist angles, a coffee and a water bottle in a closed hand, a chip, a burger and a cigarette at the fingers, the arm along the door and leaning out, nothing of the head in front of the eye, and skin offsets small enough for the GPU. It then loads the built arms and world-space skinning this replaced (`?cabin=classic&steady=off`), which must fail. Last, it blocks the avatar's download and expects the built body back in the seat. Frames are stepped without drawing, so it takes seconds; `REVIEW=<folder>` draws and saves each view. `PART=pf`, `pm` or `fallback` runs one third of it, so the three can run side by side. What still looks wrong is listed at the end of [the people notes](lab/people.md).

The driver's seat is set by `driverSeat` in `src/cabinSystems.js`. Its `slide` moves the seat, camera, body, mirror sightlines, held drinks and the start of the door animation together. Use `npm run lab:get-out` after changing it or anything about getting in and out. The check follows both default characters on the highway, on sloping sand and in Santa Monica. It measures clearance from the highest visible skinned vertex to the roof glass, hip position on the cushion and movement between frames.

## Development checks

[Wanderlust CI](.github/workflows/ci.yml) checks handling, gameplay actions, shoreline, ocean and game data, then compiles the web game on a standard GitHub-hosted Ubuntu runner. It runs on pull requests and main pushes while public. It does not deploy or upload builds. See [backup guidance](BACKUP.md) before pushing.

Nine checks need a real browser and run as separate parallel CI jobs. To run one locally, install the browser once with `npx playwright install chromium`, then for example `node lab/getOut.mjs`. Set `CHROMIUM_PATH` to use an installed Chrome where a check supports it. Allow plenty of free memory.
