# Wave 2 design: Coo & Carry (4B; at most 200 lines). M1 rules in gdd.md stay unchanged; this file only adds.
Sources: decisions 39-52, advice.md (core gate). Text rows: `src/shared/Content.luau` (Grams, FanMail, Looks, Jobs,
Daily, Boards, Tricks). Numbers checked by `design/economy.py` section F. Everything here lives in Config.

## 1. Pigeongrams: mail between real players (decision 48)
### 1.1 Who can send to whom
- Any player on the **same server** who is Fledged (Satchel II + 10 min) can send. A Fledgling can receive.
- The receiver must: have Grams set to **Everyone** (default) or **Friends** (and be the sender's Roblox friend);
  not have blocked the sender (in-game block list, saved, max 100, plus the Roblox block list the client reports on
  join); and `TextChatService:CanUsersChatAsync(sender, receiver)` must be true (cached 5 min per pair; an error
  = not allowed). So Roblox parental controls and communication settings always win. No sending to yourself.
- The To list shows only eligible players (display name + roost tier icon), at most 11.

### 1.2 Building a gram (phone first, at most 6 taps, at any Post Board while perched)
SEND GRAM button on the board → a card with 5 rows, each a big swipe/tap picker, and a live preview:
1. **To:** eligible players. 2. **Greeting:** 10. 3. **Message:** 20. 4. **Sign-off:** 10. 5. **Stamp:** 12 (you own the
   ones you've received or earned; 4 are free from the start). Optional **Gift:** none / 10 / 25 / 50 / 100 coins, or
   **1 crate** (the top crate of your tower, up to 3 weight of one good). **POST** (stamp fee 5 coins).
- Phrases are fixed rows (Content.Grams), kind or silly, with no free text, no numbers, no places to meet, no "add me",
  nothing about real life. The only name in a gram is the receiver's display name (filled by the server).
- The gift is **taken from the sender at POST** and held in escrow; it is never created and never lost.

### 1.3 Carrying and delivery
- A posted gram appears as a **gold Pigeongram card** on every Post Board for everyone except its sender and receiver
  (shared, unlike letters: the first TAKE wins). It shows To, From, the stamp, "gift inside" (not the amount) and the pay.
- It fills a tube slot like a letter. The target is the **receiver's roost letterbox** on Roost Row (red diamond).
  Rewards for the carrier: postage = round((2 + distance / 80) x Post Rank) from the board to Roost Row, tip 60 %
  within par (same formulas as gdd 7.2; no Full Delivery, no parcel).
- **Postbird:** if nobody takes it within **60 s**, an NPC Postbird picks it up at the board and flies it there
  (visible, 55 studs/s, low sky). Nobody earns postage for that one.
- **Delivery scene at the roost:** the carrier touches the letterbox zone (r 8): the box flag flips up, the envelope
  pops into the roost with the stamp thump, confetti in the stamp's colour, "DELIVERED!". If the receiver is within
  60 studs, their bird hops onto the perch and a big speech bubble shows the gram. Otherwise they get a toast
  "Gram from {from} at your roost!" and can read it from the mail tray at once, or see the scene on HOME.
- **Rewards:** carrier: postage + tip, stat `gramsCarried`. Receiver: the gift, the stamp added to their **Stamp
  Album** (12 slots on the roost wall, a collectible), +10 coins "fan mail" (max 5 per hour). Sender: a "Delivered!"
  receipt with +10 coins (the 5 fee back + 5; max 10 per hour), stat `gramsSent`.

### 1.4 Stealing (with M1's Snatch rules and decision 44's letter stealing)
- A gram in a tube can be snatched like a letter (only when the carrier has no crates). It flutters down (6 studs/s,
  8 s). The carrier can catch it back. A thief who catches it may deliver it: **postage only**, no tip, and the receiver
  reads the "different pigeon" sniff first. The gift always stays with the gram and always reaches the receiver.
- A gram that lands or expires is re-posted by a Postbird at once (it can't be lost).

### 1.5 State table (per gram)
| State | How you get there | Exits |
|---|---|---|
| POSTED | sender presses POST (fee + gift into escrow) | TAKE by an eligible carrier → CARRIED; 60 s untaken → POSTBIRD; receiver leaves → INBOX |
| CARRIED | TAKE (tube slot) | touch receiver's letterbox → DELIVERED; snatched → FALLING; carrier leaves → POSTED (timer restarts); receiver leaves → INBOX (carrier gets 50 % postage, "Posted to their home loft") |
| FALLING | Snatch | carrier catches → CARRIED; other bird catches → STOLEN; lands or 8 s → POSTBIRD |
| STOLEN | another bird caught it | delivered → DELIVERED (postage only, sniff line); thief leaves → POSTBIRD |
| POSTBIRD | 60 s untaken, landed, thief left | NPC arrives at the roost → DELIVERED; receiver leaves → INBOX |
| DELIVERED | letterbox touched (by anyone or the Postbird) | gift + stamp + fan-mail bonus to receiver; receipt to sender (if online) |
| INBOX | receiver not on the server | saved in `Grams_v1` (DataStore, key = receiver id, max 10, 30 days); on their next join a Postbird delivers each to their roost 10 s after spawn (2 s per scene), gifts credited then |
- **Sender leaves:** the gram carries on (escrow is server-side and saved with the gram); no receipt.
- **Server shutdown:** POSTED/CARRIED/FALLING/STOLEN/POSTBIRD grams go to INBOX in BindToClose.

### 1.6 Caps and anti-farming
| Rule | Number |
|---|---|
| Grams a sender can post | 10 per hour, 1 per 20 s |
| Same sender → same receiver | 3 per hour |
| A receiver can get | 15 per hour (more wait as POSTED until the hour rolls) |
| Coin gifts | max 100 per gram, 300 per hour sent, 300 per hour received; sender needs 30 min played |
| Crate gifts | 3 per hour sent; the receiver needs room, else it waits in the roost pantry (1 slot) |
| Carrier pay | from at most 6 grams per hour; never for a gram you sent or that is addressed to you |
| Alts | gifts only between accounts with 30+ min played each; same-pair caps apply both ways |
- Receivers can set Grams to Everyone / Friends / Off (saved), and **Block** a sender from any received gram.

### 1.7 Solo version: fan mail from the townsfolk
- After each arc finale and every 20 min of play (max 3 per session), a townsperson sends you a **fan gram** (Content
  FanMail, by recipient) with a 25-coin gift and a stamp. It's posted at their town's board like a real gram: another
  player can carry it to your roost (and earns postage), or a Postbird brings it after 60 s. Solo players get it by Postbird.

## 2. Looks: skins, trails, caps, satchels, paint (decision 50)
- Kit Shop kinds `skin`, `trail`, `cap`, `satchelstyle`, `paint`, one equipped per kind, seen by everyone. Bought at
  Gus's counter (a LOOKS tab). Looks only: no stats. Hitbox never changes (004 cosmetics rules).
- **4 price steps:** Common 400, Rare 1,500, Epic 5,000, Legendary 15,000. Jobs give 6 more looks for free.

| Kind | Common 400 | Rare 1,500 | Epic 5,000 | Legendary 15,000 |
|---|---|---|---|---|
| skin (004 recolours of our pigeon) | Dove, Sparrow, Seagull | Crow, Duck, Parrot | Owl, Flamingo, Toucan | Golden Pigeon |
| trail (dash streak, 004) | Jet Stream, Bubbles | Candy Stripe, Lightning | Rainbow | (job: Golden Comet) |
| cap (replaces the postie cap; 004 hats) | Pilot Cap (job), Party Hat | Chef Hat, Cowboy Hat | Top Hat, Viking Helmet | Royal Crown (job), Gold Postmaster Cap |
| satchelstyle | Patchwork, Tartan (job) | Mail Sack (job), Picnic Basket | Explorer Pack | Golden Satchel |
| paint (crate edges + tower rope; the good's tint stays) | Sky Blue (job), Mint, Sunny | Lavender, Stripes (job) | Polka Dot | Gold Leaf |
- **Sim (F, 5 seeds, 180 min):** a player who buys the next look when it costs ≤ 35 % of the next upgrade and nothing
  new arrived for 15 min gets **13-16 new looks in 3 h, longest gap 16 min**, and upgrade pacing stays within 5 % of
  no-shopping from Satchel IV on (trader Satchel V 61.9 vs 62.8 min; mixed 49.4 vs 54.0).

## 3. Boards, Postmaster's Jobs and Daily (Kit Boards, Milestones, Daily)
- **Boards** (Post Office wall on Roost Row + a small board beside each town's chute): Richest Courier (coins earned,
  all time), Most Mail (letters + grams delivered), Best Catches (crates caught in the air). Top 10, no snatch board.
- **Postmaster's Jobs** (one Jobs board, always the next goal per track, CLAIM button):

| Track (stat) | Goals → coins (look) |
|---|---|
| Letters delivered | 5 → 50, 25 → 150 (Pilot Cap), 75 → 400, 200 → 1,000 (Mail Sack) |
| Units sold | 50 → 50, 300 → 150 (Sky Blue paint), 1,500 → 400, 5,000 → 1,000 (Golden Comet trail) |
| DODGE! | 5 → 75, 25 → 250 (Jet Stream trail), 100 → 750 |
| Stories finished | 1 → 100, 3 → 300 (Dove skin), 6 → 600, 9 → 1,250 (Royal Crown) |
| Big Order deliveries | 1 → 75, 5 → 250 (Stripes paint), 20 → 750 |
| Full Deliveries | 5 → 100, 25 → 300 (Tartan satchel), 100 → 750 |
| Grams carried (no sim) | 1 → 75, 10 → 300 (stamp: Golden Wing), 50 → 1,000 |
| Catches (no sim) | 5 → 75, 25 → 300, 100 → 750 |
- **Daily:** Kit 7-day streak 50 / 75 / 100 / 150 / 200 / 300 / 600 coins. 3 challenges a day from a pool of 10
  (Content.Daily), 100 coins each, +100 when all three are done.
- **Sim (F):** jobs + day-1 daily add **5-7 %** of income over 3 h. Satchel III comes about 2 min sooner (the first
  jobs land in the first 10 min, on purpose); later tiers move 5-10 % sooner, and buying looks cancels that.

## 4. Hour 2 and beyond: every tier shows and does something
| Tier | You see | Small new trick (Config.Tricks) |
|---|---|---|
| Satchel II | canvas side pockets | catch radius +1 for falling crates |
| Satchel III | leather + brass buckle, 2nd tube | **Board Peek:** open your board from 120 studs without perching |
| Satchel IV | rope net round the tower | crates knocked off YOUR tower fall 30 % slower (easier to catch back) |
| Satchel V | stamp-covered mail bag, 3rd tube | **Express Stamp:** once per 10 min, a letter's par +15 s |
| Satchel VI | brass-bound trunk, a pennant on the tower | a chute sale of 30+ units plays a town cheer and Gus's shout-out |
| Wings II | white wing tips | **Flap Burst:** double-tap FLAP = +15 studs up in 0.5 s, every 10 s, no stamina |
| Wings III | speed streaks at full speed | **Ribbon Surf:** entering a ribbon gives +20 % for 1 s |
| Wings IV | gold-edged feathers | **Long Swoop:** the dive's pull-out keeps its speed 1.5 s (was 1) |
| Wings V | glowing wing-tip trail | **Thermal Nose:** thermals show from 600 studs and lift +25 % |
Each tricks tooltip is in Content.Tricks; the upgrade card shows "NEW: {trick}".

## 5. Robux (draft, unchanged)
gdd section 1's table stays a draft; ids stay 0 ("SOON") and nothing is created without the owner's go-ahead.

## 6. Edge cases
- Receiver switches Grams off or blocks while a gram is POSTED/CARRIED: it goes on to DELIVERED quietly into the
  roost (no scene, no bubble), the gift arrives; the block applies to new grams.
- Sender out of coins for the fee or gift: POST greys with "Not enough coins". Crate gift with an empty satchel: hidden.
- Two carriers TAKE the same card in one tick: the first processed wins; the other sees "Already taken!".
- A gram's receiver has no roost plot (13th player, gdd 13): target = the Post Office counter.
- Full tube: gram cards say "Tube full". Fledglings can carry grams (they can't be snatched anyway).
- Fan grams never count toward player caps. Inbox full (10): the oldest fan gram is dropped first, never a player's.
- `CanUsersChatAsync` changes mid-session (a parent changes settings): checked again at POST and at delivery; if false
  at delivery, the gram is delivered silently like "Off".

## 7. Tunables (Config)
`Grams`: Fee 5, Gifts {10, 25, 50, 100}, CratePopMax 3, PostbirdAfter 60, PostbirdSpeed 55, SenderPerHour 10,
SenderGap 20, PairPerHour 3, ReceiverPerHour 15, CoinGiftPerHourSent 300, CoinGiftPerHourRecv 300, CrateGiftsPerHour 3,
GiftMinPlayMinutes 30, CarrierPaidPerHour 6, FanBonus 10, FanBonusPerHour 5, ReceiptBonus 10, ReceiptPerHour 10,
LetterboxRadius 8, SceneRange 60, InboxMax 10, InboxDays 30, InboxDeliverDelay 10, ChatCheckCache 300, BlockMax 100,
FreeStamps 4, FanEvery 1200, FanPerSession 3, FanGift 25, CarrierLeftShare 0.5.
`Looks`: prices {400, 1500, 5000, 15000}. `Jobs` and `Daily`: section 3 tables. `Tricks`: section 4 numbers.

## 8. Who builds what
- **Server (gameplay-engineer):** `Game/Grams` (state table 1.5 as data, escrow, caps, eligibility incl. block list and
  `CanUsersChatAsync`, Postbird hand-off, DataStore inbox with UpdateAsync + retry), Pay lines, Snatch hook for grams,
  Kit Shop kinds (4 new), Kit Milestones/Daily/Boards config, Tricks in Birds/Loose/Mail, profile fields
  `game.grams = { mode, blocks, stamps, sentHour..., pantry }`, stats `gramsSent`, `gramsCarried`, `gramsGot`. Tests:
  every 1.5 row, every cap, block/Off/Friends, leave in each state, inbox round trip, gift never duplicated.
- **UI (ui-engineer):** SEND GRAM picker with preview, gold gram cards, mail tray (read now, Block, Grams setting),
  Stamp Album panel, LOOKS shop tab with previews, Jobs board panel, Daily panel, Boards, "NEW: trick" on the upgrade
  card, toasts and hints from Content.
- **World (world-builder):** roost letterboxes with a flag (one mesh, 12 placed), the Stamp Album wall in each roost
  tier, the Boards wall at the Post Office, small boards by each chute, Postbird delivery perch; look models from 004
  (recolours + hats) and new meshes for 5 satchel styles and the Gold Postmaster Cap; tier visuals in section 4.
