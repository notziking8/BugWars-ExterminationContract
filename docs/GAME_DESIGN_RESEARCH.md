# Bug Wars — game design research (Dec 2026)

What makes Roblox games keep players and earn money, compared against what Bug Wars has today,
turned into a ranked list of changes. Sources are at the bottom. Roblox's own docs are treated as the
authority; numbers from blogs and forums are marked **(unverified)**.

---

## 1. How Roblox decides who sees your game

Roblox's *Recommended For You* sort ranks games on per-player behaviour, measured only on players it sent you
(players who came from ads don't count). The published priority order:

1. **Play-through rate**: of the people who see the tile, how many click and play.
2. **First-play bounce rate**: how many leave almost immediately.
3. **Play days per user**: how many different days they come back.
4. **Playtime per user**.

Next come intentional co-play days (playing *with friends on purpose*), qualified play sessions, spend days and
Robux spent. These are measured over the first session, day 1, days 2–7 and days 8–28.

Roblox's own advice: **"If retention is low, focus on core gameplay first,"** then work on money.
So the order of work for Bug Wars is: **first 5 minutes → reasons to come back → co-op → monetization.**

## 2. What Roblox says moves each retention number

| Number | What moves it (Roblox docs) |
|---|---|
| **First session / bounce** | Get to the fun fast, ideally **within 5 minutes**. Teach only the essentials. Trigger tutorials from play instead of front-loading text. Hint only players who are stuck (e.g. highlight a button after 11 s if most find it in 10). Give clear feedback on every action. End onboarding on a deliberate "moment of joy". |
| **Day 1** | Core loop, onboarding, performance. Keep the first level-ups cheap. Preview later progression. |
| **Day 7** | Progression: short, mid and long-term goals, shown in the UI or the world. Content variety. Difficulty that neither runs out nor bores. |
| **Day 30** | Small updates every **2–4 weeks**, big ones every **2–3 months**. Social systems: parties, leaderboards, tournaments. |

Other platform points:
- **Most Roblox players are on phones**. Roblox says design mobile-first. Third parties put it at 60–70 % of sessions **(unverified)**, and lower for shooters, about 42 % **(unverified)**.
- **"Single-player games often find it harder to build and retain an audience."** Friends are why people are on Roblox.
- **Tourists vs locals**: new players want variety fast, and the regulars who keep a game alive start as tourists. Don't port a game from elsewhere without slimming the up-front tutorial.
- "Action" is a smaller genre on Roblox than simulators and roleplay, so polish and a clear hook matter more.
- **Dailies** (short tasks that reset every 24 h, worth a modest reward) and **login streaks** are the standard
  ways to bring players back on more days. Roblox ships ready-made *Engagement Rewards* and *Season Pass* packages.

## 3. Lessons from games like Bug Wars

- **Deep Rock Galactic**, the closest well-known co-op bug shooter. It started out like Left 4 Dead, with few reasons to come back.
  Retention "went up" once they added **deep dives** (a harder weekly mission) and **overclocks** (rare,
  random weapon mods earned from them). Later, a season pass gave a long-term goal that renews each season.
- **Wave-survival games on Roblox**: survive, collect, upgrade between rounds, repeat. Players want the strength curve
  ("better weapons let me reach higher waves"). Co-op should be **needed**, not just allowed: reviving,
  shared supplies, several entrances to defend. **Don't sell power that unbalances co-op.**
- **Shooter core loop**: spot an enemy, shoot it, move to the next. None of the progression matters if the shooting doesn't
  *feel* good. That means hit feedback, sounds, kill pops and numbers.

## 4. Bug Wars today: what's strong and what's missing

**Strong already**
- A clear loop, three layers deep:
  - **Minute to minute:** shoot bugs.
  - **A zone:** plant C4, defend the charge, clear every hive, kill the boss.
  - **Long term:** bounty and salvage buy upgrades, and bosses drop exo-limbs.
- Co-op for 1–4 players with scaling, which counts toward the co-play signal.
- **10 exo-limbs** to collect, which is a good long-term goal. Endless Quarantine gives late-game players something to do.
- Progress saves per player.

**Gaps, ranked by how much they likely cost us**
1. **The first minute is a wall of text.** The title screen has a 90-word story paragraph plus every key binding,
   before the player has done anything. Roblox's guidance points the other way.
2. **There's no reason to come back tomorrow**: no dailies, streaks or weekly challenge. Bug Wars is missing the
   "play days" signal, which ranks above playtime.
3. **Mid-term goals are hidden.** Upgrades and exo-limbs are only visible inside Safe Zone menus. Nothing on the HUD says
   "2 more kills to unlock X".
4. **Co-op is allowed but not needed.** A downed player just redeploys after 8 s, so teammates have no reason to look
   out for each other.
5. **PC-only controls.** This was your choice for now, and it's fine for a first release. It does shut out the majority of
   Roblox players, so plan for touch and gamepad before any big push.
6. **No monetization and no badges.** That's correct for now (retention comes first), but it should be designed early
   so the fair version is the one we build.

## 5. Recommended changes, in order

### A. First 5 minutes (biggest effect, small effort)
- **Title screen**: logo, one line ("Bugs mutated. Burn the hives."), a big **DEPLOY** button. Move the story and full
  key list into a "?" panel.
- **Drop new players straight into B-14** with a few workers right next to them, so their first kill comes within ~15 s.
  Show keys **in the world, when needed**:
  - "LMB — fire" over the first bug;
  - "[F] PLANT C4" as you walk up to a hive mine;
  - "[C] DODGE" the first time a spitter shoots at you.
- **Timed hints only for stuck players**, for example an arrow to the nearest hive after 30 s without progress.
- **A "moment of joy" on the first hive destroyed**: a bigger explosion, slow-mo, a banner and a starter reward.
- Make the **first upgrade cost very little** so every new player buys something after their first run.

### B. Reasons to come back (Day 1 / Day 7)
- **3 daily contracts**, rerolled every 24 h, e.g.
  - "Kill 150 workers";
  - "Destroy 3 hives without going down";
  - "Win a zone with the Fly Swatter".

  Reward: bounty and salvage, plus a small "contract token".
- **Login streak** (days 1–7, escalating; day 7 gives a cosmetic or a reroll).
- **A weekly "Deep Infestation"**, our version of DRG's deep dive: a fixed, harder run that changes every week,
  with a better reward. **Mutations** are rare, random modifiers on weapons, our version of overclocks.
- **Goals on the HUD**: a small tracker showing the next upgrade you can afford, the next exo-limb, and daily progress.

### C. Make co-op matter
- **Revive downed teammates**: hold E for 3 s. If no one revives you within 20 s, you redeploy at the Safe Zone as now. In solo,
  the current 8 s redeploy stays.
- **Shared squad objectives**: one player plants C4 while the others hold the line, and spawns come from several directions.
- **A "squad bonus"** in the results screen when you finish with friends (counts toward co-play).
- **Invite Friends** button in the Safe Zone and on the results screen.

### D. Monetization (design now, build after A–C)
Fair for co-op. **No power you can only buy.**
- **Cosmetics**: suit paint, helmets, C4 explosion styles, kill effects, sprayer colours.
- **A season pass** (the Roblox Season Pass package): a free track plus a paid track, filled by daily and weekly contracts.
  The paid track is cosmetics plus small salvage boosts.
- **Game passes**: "Squad Leader" (cosmetic title plus an extra loadout preset), cheap **private servers**.
- **Developer products**: salvage packs and daily-contract rerolls. Don't sell revives; it feels bad in co-op.
- **Rewarded ads** (optional): watch an ad to double one run's salvage.

### E. Later: reach and live ops
- **Touch and gamepad controls**: auto-fire when the crosshair is on a bug, light aim assist, on-screen buttons
  for C4, dodge and abilities.
- **Badges** for every boss, every exo-limb and Endless milestones. These are free goals, and they show up on player profiles.
- **Leaderboard** for the best Endless wave by squad size.
- **Update rhythm**: something small every 2–4 weeks (a weapon, a mutation, an event) and a zone or boss every 2–3 months.
- **Measure it**: use Roblox Analytics funnels for the first-session steps (spawn, first kill, first C4, first hive, first boss,
  first upgrade) to see exactly where people quit.

---

## Sources
- Roblox, [Discovery FAQ](https://create.roblox.com/docs/discovery-faq): signal priority and "core gameplay first".
- Roblox, [Retention](https://create.roblox.com/docs/production/analytics/retention): levers for D1, D7 and D30, the 5-minute target and the update rhythm.
- Roblox, [Onboarding](https://create.roblox.com/docs/production/game-design/onboarding) and
  [Onboarding techniques](https://create.roblox.com/docs/en-us/production/game-design/onboarding-techniques).
- Roblox, [Design for Roblox](https://create.roblox.com/docs/production/game-design/design-for-roblox): mobile-first, social, tourists vs locals.
- Roblox, [Core loops](https://create.roblox.com/docs/production/game-design/core-loops),
  [Quest design](https://create.roblox.com/docs/production/game-design/introduction-to-quest-design),
  [LiveOps essentials](https://create.roblox.com/docs/production/game-design/liveops-essentials),
  [Engagement rewards](https://create.roblox.com/docs/resources/feature-packages/engagement-rewards),
  [Monetization](https://create.roblox.com/docs/production/monetization).
- Game Rant, [Deep Rock Galactic interview on co-op design and progression](https://gamerant.com/deep-rock-galactic-interview-season-1-co-op-design-battle-pass-progression/).
- Third-party, unverified: [Roblox mobile trends 2026](https://rolearn.dev/trend-reports/roblox-mobile-gaming-trends-2026),
  [Survive Zombie Arena review](https://deathgamer.com/2026/06/02/survive-zombie-arena-the-wave-shooter-that-refuses-to-be-ignored/),
  [How to make good Roblox games with UX](https://mattqdev.github.io/blog/how-to-make-good-roblox-games-with-ux).
- Not reachable from this session: the Roblox DevForum post on the 28-day recommendation window, so its details aren't included.
