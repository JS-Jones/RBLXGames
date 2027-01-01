# The lazy day: build contract (Producer, 2027-01-01)

How `design/story.md` (approved) is built. Where this file and story.md differ, this file wins: the real room decides.

## Room facts (studs, as built)
Floor x -10..33, back wall z -5, right wall x 33. Play plane z 1.6. Chair home x 7.6, parked at the phone x 26.6.
Window on the back wall x -5.5..-0.5, y 5.6..9.2. Bookcase x -10..-6.3 by the back wall. Clock x ~4. Fireplace x 12.6..19.4.
Porthole x ~21, hooks and pictures to x 30. Phone on the right wall (31.95, 7). Camera looks along -Z.

**Running joke that is also lore:** whenever a scene needs the chair somewhere, it is simply back where it was at 8 o'clock.
"He is back by the window. He did not stand. Don't ask." (The day puts everyone back in their seats.)

## The 15 scenes as built
| # | Scene | Act (Sim/Acts) | Chair | What the player does |
|---|---|---|---|---|
| 1 | Cake Too Far | physics (fork) | home, left | hook the table, drag it in |
| 2 | Ring Ring Ring | Shimmy | 7.6 to 26.6 | waddle the chair to the phone |
| 3 | Let the Light In | Line | home, left | pull back and let go to cast; hold to reel, ease off when it strains. Two cords, then it's light |
| 4 | Laundry Basketball | physics (throw) | home, left | four socks in the basket; a fifth tiny striped one always hops back out |
| 5 | Biscuit Tidies Up | Laser | home, left | steer the dot; the cat runs, overshoots, leaps when the dot is high, naps when it rests; he shoves 3 toys into the box |
| 6 | Special Delivery | physics (catch) | home, left | Pip lobs parcels in through the window; catch 4 |
| 7 | Full Blast | Ride | 7.6 to 24.5 to 16 | blow one way to roll the other; stop in the chalk circle, twice |
| 8 | Up the Bunting | Bunting (fork) | home, left | lift three loops with the tines onto three nails, smoothly |
| 9 | The Washing Line | Line | home, left | cast at a basket swinging past on the line; reel, ease off in the gusts. Twice |
| 10 | Tea Train | Tray | home, left | lean to slide the tray under cups dropped by a train on the high shelf; keep them on |
| 11 | Yuzu's Nap | Nudge | home, left | blow sleeping Yuzu's beanbag onto the cushion spot; every puff also rolls him back; too long a puff wakes her |
| 12 | Down Comes Dolores's Present | Rope | home, left | hold the swinging present steady as it comes down; let go on every high note |
| 13 | Bartleby's Crown | Laser | home, left | the cat under the sofa: the crown and the pouffe; he naps sooner, a wool ball tempts him |
| 14 | Lights Down | Cork | home, left | pop corks at three switches, the last one by way of a row of books |
| 15 | Many Happy Returns | Carry | 7.6 to 24 | shimmy with the lit cake on a tray: lean back between steps or it slides and the candles blow out |

## Props: `src/shared/Models/DayProps.luau` (owner: world-builder)
`DayProps.Build(kind: string, variant: number?): Model`: visual only. Every part Anchored, CanCollide/CanQuery/CanTouch false,
Massless. `model.PrimaryPart` set; the model's pivot is at the point named below with identity rotation; +Z faces the
camera, +Y up; "along -X" means it points left. The engineers move it with `PivotTo` each frame, so **keep each under ~40 parts**,
under ~12 for anything there are several of. `DayProps.Kinds: {string}`. Style: the approved cottage (sage, honey, mustard,
brick red, navy, cream, brass; rounded, smooth, cartoony but grown-up, never babyish). No text except where given.

| Kind | Size (w x h) and pivot | Notes |
|---|---|---|
| Rod | 3.4 long along -X, pivot at the grip | a little brass and wood fishing rod, reel by the grip; a part named `Tip` at the end |
| Hook | 0.5, pivot at its eye | brass |
| PullRing | ring 1.1 across, pivot at its centre | brass ring with a mustard tassel; the cord above is drawn in code |
| Drape | 3.0 x 4.1, pivot top centre | one mustard curtain, closed (soft folds), to hang in front of half the window; code squashes it in X to open |
| LinenBasket | 2.8 x 1.9, pivot base centre | wicker, open top, back wall higher than the front |
| Sock | 1.2 x 0.9, pivot base centre, variants 1-4 | navy, brick, mustard, cream heel and toe |
| TinySock | 0.6 x 0.5, pivot base centre | orange, black and white stripes. Not his |
| LaserPen | 0.9 along -X, pivot at the grip | |
| LaserDot | 0.35 disc, pivot centre | red neon with a soft glow (PointLight ok) |
| Biscuit | 2.0 x 1.5, pivot at the paws' middle, facing -X | the ginger cat awake. Also `DayProps.PoseCat(model, state, t, dir)`: state "sit", "run", "leap", "nap", "stare"; dir -1 or 1; called every frame, moves its parts about its current pivot |
| ToyBox | 3.0 x 2.0, pivot base centre | open toward -X with a little ramp; painted chest |
| Toy | about 1.0, pivot base centre, variants 1-4 | wool ball (round), a book lying down, a wooden duck on wheels, a wool ball in another colour |
| Photo | 0.8 x 0.9, pivot base centre | small framed photo: Mortimer's bobble hat and a little puffin side by side |
| Castors | 4.6 x 0.5, pivot base centre | four brass castors to go under the chair's feet (x +-2, z +-1.8) |
| Blower | 2.2 along -X, pivot at the grip | a fat little leaf blower in brick red, a part named `Nozzle` at the mouth |
| Chalk | 4.0 across, flat on the floor, pivot centre | a chalk circle |
| Scuttle | 1.5 x 1.5, pivot base centre | coal scuttle with coal |
| Loop | 0.7, pivot centre | a string loop with one flag tail |
| Nail | 0.3, pivot at the wall | big brass hook on the wall |
| Flag | 0.8 x 0.9, pivot top centre, variants 1-5 | triangle bunting in the palette; `DayProps.Letter(model, text)` puts one cream letter on it; variant 5 is faded, with a tiny puffin |
| Hamper | 1.9 x 1.4, pivot at the hook ring on top | picnic basket with sandwiches, on a pulley wheel |
| Tray | 4.6 x 0.3, pivot centre of its top surface | round-ended wooden tray with a low brass rim |
| Cup | 0.7 x 0.65, pivot base centre, variants 1 (tea), 2 (empty, older, chipped, a puffin on it) | |
| Engine | 3.0 x 1.6, pivot base centre, heading +X | Pip's toy train and wagon, for a high shelf |
| Beanbag | 3.6 x 2.6, pivot base centre | Yuzu (our capybara, see Models/Yuzu.luau and its renders) curled up asleep on a beanbag; a part named `Belly` that code can breathe |
| Mat | 4.0 across, flat, pivot centre | round floor cushion |
| Gift | 2.0 x 2.2, pivot top centre | present with a big bow, rope eye on top |
| Candlestick | 0.8 x 3.6, pivot base centre | tall, lit (`Flame`) |
| Sofa | 7.0 x 3.4, pivot base centre | legs 1.5 high so the cat fits under; the front valance missing so we see under it |
| Crown | 1.0 x 0.6, pivot base centre | Bartleby's bottle-cap crown |
| Pouffe | 1.7 x 1.1, pivot base centre | velvet, plum |
| Bottle | 1.0 along -X, pivot at the grip | fizzy bottle, `Neck` part at the mouth |
| Cork | 0.35, pivot centre | |
| Domino | 0.4 x 1.9 x 1.2, pivot base right corner (x = right edge), variants 1-5 | books standing on end |
| Switch | 0.9 x 1.2, pivot centre | brass light switch plate with a part named `Lever` |
| PartyCake | 2.2 x 2.0, pivot base centre | the birthday cake, five candles with parts `Flame1`..`Flame5` |
| Calendar | 1.1 x 1.5, pivot centre, on a wall | header strip brick red; `DayProps.Calendar(model, day: string, number: string)` sets the text (SurfaceGui). The page under it peeps out, yellowed |
| Feather | 0.7, pivot base centre | black and white |
| Logbook | 1.0 x 0.3, pivot base centre | navy, a brass lighthouse on the cover |
| Lighthouse | 1.1 x 2.6, pivot base centre | small, far-off look, to stand outside the window; a part named `Lamp` (off: grey glass) |
| FogBank | 7 x 4.6, pivot centre | 3 or 4 soft overlapping pale ovals, half see-through |
| Boat | 0.7 x 0.7, pivot base centre | tiny, far off, `Lamp` part |
| Marigold | 1.6 x 2.0, pivot base centre | our puffin: small, round, kind, a little faded; a yellow sou'wester |
| Door | 3.4 x 7.0, pivot base left corner (the hinge), faces -X for the right wall | sage front door with brass letterbox; code swings it about the pivot |

## New sounds (owner: audio-composer), all cute, soft, short, original
Sfx: LineCast, LineReel (loop), LineSnap, HookSet, CurtainSwish, CatPatter (loop), CatPounce, CatPurr (loop), ToyIn,
Blower (loop), CastorRoll (loop), CupRattle, Snore (loop, tiny), RopeCreak, HighNote (3 rising variants, opera-silly, soft),
CorkPop, BookTopple, SwitchClick, CandlePuff, PartyBlower, ClockWind (the hands spinning back, 2.5 s), StandUp (slow creak and a sigh, 3 s),
DoorOpen.
Lore: OldRing (an older, thinner bell than PhoneRing, 2 s), Crackle (wind on a telephone line, 4 s), Foghorn (soft, far),
Marigold (4 s of tender puffin babble that, **played backwards, hums the main tune's first phrase**), DraughtHum (loop, barely there).
Music: BirthdayTune (our own birthday melody hummed by the friends, 12 s; NOT the well-known song), MusicBox1..MusicBox5 (the main
tune on a music box, 16 s loops; each has one more note missing than the last), Dawn (the secret ending, 40 s, warm, the missing notes come back).

## As built (gameplay engineer)
- Each act is `src/shared/Sim/Acts/<Act>.luau`: a model of its own, stepped by `Session.StepAct`, no physics engine. Numbers are in
  the act file and in `Levels.List[n].opts`. Scenes 1, 4, 6 and 8 still use real physics.
- `Session.Visit(who)` is a friend's house between scenes; `Session.Stage(act, opts)` an act outside the list (the secret ending, `Rise`).
- Client: `Show/Journeys` (where the camera goes after each scene), `Show/Travel` (moves it), `Show/Mood` (light, fog, lighthouse,
  calendar), `Show/Deeds` (sound, face and line of every act event), `Show/Ending` (secret ending; the L key shows it in Studio on scene 1).
- `tests/20_acts.luau` plays every act with a little bot and prints how long it took; use it after changing any number.
- Lore not built yet: the clock's minute hand, the slice already missing, the music box losing notes, glances at the window,
  the feather and logbook under the sofa, the group photo, the draught hum.

# The chain (Producer, 2027-01-01, after the owner played it; replaces the order, the dives and the visits above)
Rule: **nothing starts by itself.** Something the player just did causes the next scene, in view, and the chair starts where it stopped.
What was used stays in the room (along the back wall), so the mess grows all day, until the clock spins it all away.

| # | Scene | Chair | What the last scene caused |
|---|---|---|---|
| 1 | Cake Too Far | 7.6, left | |
| 2 | Ring Ring Ring | 7.6 to 26.6 | the cake is eaten, the phone rings |
| 3 | Special Delivery | 26.6, right | Prudence, on the phone: "That'll be Pip with my parcels." The hatch under the phone bangs open |
| 4 | Full Blast | 26.6 to 16 to 7.6 | the last parcel bursts: castors and a leaf blower. That's how he gets home |
| 5 | Laundry Basketball | 7.6, left | the blower blew the socks off the mantel (they hang there from scene 1) |
| 6 | Biscuit Tidies Up | | the last sock wakes the cat in the basket; he knocks the toys off the bookcase |
| 7 | Let the Light In | | the cat jumps at the dot and pulls the curtains shut: dark |
| 8 | The Washing Line | | the curtains fly open and so does the window: Prudence's line blows in. Same rod, harder |
| 9 | Up the Bunting | | the bunting was in the basket |
| 10 | Tea Train | | the bunting's last tug starts Pip's train on the shelf |
| 11 | Yuzu's Nap | | the smell of tea brings Yuzu, who falls asleep on the way |
| 12 | Dolores's Present | | the draught goes up through the ceiling: "Darling!" |
| 13 | Bartleby's Crown | | the crown was in the present; it rolls under the sofa |
| 14 | Lights Down | | everyone's coming: lights! The fizzy bottle was in there too |
| 15 | Many Happy Returns | 7.6 to 25 | it's dark, and the candles are lit |

Built as `Show/Bridges.luau` (data: what moves from where to where, what it sounds like, where the camera leans) and `Levels.Left`
(what lies about in each scene). A bridge ends exactly where the next scene begins, so the swap can't be seen.
