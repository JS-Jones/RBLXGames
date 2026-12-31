# Owner feedback: 006 Coo & Carry (first playtest, received 2026-12-31, live private build v139)

Status: open. **The game is PAUSED by the owner.** Nothing is built until they say so.

## Verbatim
> I actually hate it, The flying mechanisms to hard to control, camera angles getting messy, dive is too fast, no clear direction on where to go, the wing cycles make no sense, random rings that apparently we have to fly through, there are random bulges on the map. it feels like more things keep on loading in as i fly from one are to another. Lets pause development for this game.

## The points (causes are guesses from the code, not yet checked)
1. **Flying is too hard to control.** The most important one: the game is flying.
2. **The camera gets messy.** It changes with speed, dives, tower height and obstacles all at once.
3. **The dive is too fast.** About 70 studs/s down for an empty bird, 91 with a full satchel, and it shares a button with the dash.
4. **No clear direction on where to go**, despite the compass, objective line and beacons.
5. **"The wing cycles make no sense."** Ask what they mean if we resume: the flap animation, holding to flap, or stamina running out.
6. **Random rings we apparently have to fly through.** The intro rings, and perhaps the catch, wind and target rings: too many rings meaning different things.
7. **Random bulges on the map.** Probably the round hills and mounds in the ground.
8. **Things keep loading in while flying.** Map streaming, plus meshes swapped in for simple parts.

## If the owner resumes it
Start with flight and camera only, in a plain test area, and let the owner play that before anything else is touched.
