# CONQARO Cards v2

Independent branch from main 82daa97fd1e50f23c8497d1e9c8933c8704412e1. Not based on the previous hero-combat/strategy branch. Separate Android app ID ch.conqaro.cards.app, own data. Main map, location safety, property ownership, existing duels and compact header remain.

Tap the card icon in the header or open profile > Heldenkarten & Sammlung. All eight original classes, twelve total cards, start unlocked in this experimental build. Recruit duplicates with gold. Tap card for its ability and training. Free Übungskampf makes no state changes. To actually capture a territory, tap an enemy tile, select Mit Karten angreifen or Karten-Fernangriff, choose up to six available cards, review exact power and fees, confirm. Ties favor defender. Successful attack grants 25 gold and existing victory XP, changes ownership, lowers building by one (min 1), adds 24h protection, stations the strongest surviving defense card. Failed attacks consume existing fees. Injured units recover; no permanent card loss. Own plot > Karten verteidigen, select up to building capacity, save. Simulate Atlas attack after protection expires, explicit warning that ownership may be lost.

Original graphics: copy the 8 hero_*.webp from CONQARO_Hero_Originalkarten.zip into assets/game/ and build, or import that ZIP once inside Heldenkarten. ZIP is validated and all eight images stored locally. The connector cannot access the attachment binary data directly; original files are not yet committed. Dynamic cards and icons work without an image pack. No online PvP or new strategy economy in this branch.

## v0.8.9 — Four hero tiers

The catalog now has 32 distinct collectible kinds (8 classes x Standard, Premium, Elite, Mythisch). Each successive tier adds +10 base ATK and +10 base DEF, preserves the original class ability and costs 1x/2x/3x/4x the standard recruitment price. Training is separate and still scales base stats by 10% per level. Existing saves and the 12 starter units remain unchanged. Use Heldenkarten > Katalog (32), filter by tier, recruit with gold; then select the new units in the existing attack/garrison screens. Unique card IDs prevent double assignment.

Artwork: import either all 8 original hero_<class>.webp files or a complete 32-image ZIP including hero_<class>_premium.webp, hero_<class>_elite.webp and hero_<class>_mythic.webp for each of sword, archer, guard, rider, assassin, paladin, mage, commander. The app also searches these names in assets/game. Missing art uses class icons and a tier-specific frame. The previous ZIP binaries were not available in this implementation, so no new original illustrations are committed. Existing images are preserved. 

## v0.8.10 — Android build compatibility

Replaced file_picker 8.x (compileSdk 34 conflicts with flutter_plugin_android_lifecycle requiring API 36) with Flutter's endorsed file_selector 1.1.0. ZIP selection uses native platform filters, cancellation remains safe, and file length is checked before reading. Existing 8/32-card ZIP validation and save format are unchanged. CI pins the previously tested Flutter SDK 3.50.1. No change to application ID, minSdk, game economy, or combat rules.

## v0.8.11 — Bundled heroes and guest demo

Eight approved generated full-body transparent WebP sprites are committed in assets/game. All 32 variants resolve by classId; premium tiers retain differentiated frames and glow. No ZIP import UI or network download is required. Sprites appear in the collection, catalogue, selection, opposing formation and close-up owned-map garrisons (up to three visible). They are static 2D illustrations, not rigged 3D models. Legacy portrait data is preserved but no longer used by HeroArt.

AccountGate has a Demo button before the account form. Demo creates a separate in-memory Game with 100000 gold, 1000 diamonds, all 32 card types and a sample owned plot plus bots. Demo uses simulated location rules only for its isolated state, no registration or GPS permission, and the normal account never receives demo progress. Exit returns to the account form. Regular game safety rules and tutorial remain unchanged.

## v0.8.12 – Local garrison management

Open an owned plot → Garnison verwalten, or Heldenkarten → Garnisonen. Each unit has a single assignment and either defense or reserve role; both share the existing 3/5/8/12/16/20 capacities. Changes are drafted, saved atomically, and transfers from another owned plot require confirmation. Locked source/target, injured units, stale selections, and over-capacity placements are rejected. Old assigned units migrate to defense; existing save schema and artwork remain. Reserve units can enter the existing six-card attack selection from any unlocked owned plot; after combat healthy units return to their source, except the existing automatic occupation of a newly captured plot by the strongest surviving defender. Injured units and units on lost/sold/blocked land return to the collection. The UI displays base formation power with building and commander bonuses; counters are computed in actual combat. No travel times, source-specific armies, or multiplayer backend in this phase. Both regular local game and isolated guest demo are supported.

## v0.8.13 – Military map layer

The map has a military overlay toggle (on by default for regular play and guest demo). Below zoom 16 it does not render military markers; from zoom 16 a compact badge shows defender count and baseline DEF, plus the player's own reserve count. At zoom 17.5 and above, up to three bundled hero sprites per occupied plot show role-specific base accents; the badge retains the complete count and DEF, and owners see reserve count and ATK. Military graphics are contained within the existing building marker and do not change H3 polygons or intercept map taps. Empty owned garrisons display zero defense. Opponent formations use only public defender data from the local bot model, never reserves. Blocked/empty plots have no military overlay. The current implementation is local, not live multiplayer; attack-dependent bonuses are calculated during battle. Phase 1's failing UI regression test is also corrected with uniquely keyed menu items and explicit scroll restoration; the assertions remain enabled.

## v0.8.14 — Enemy defense overview

Tap an occupied enemy tile → Verteidigung ansehen. The read-only overview shows every public defender with the bundled sprite, kind, tier, level, ATK/DEF and class ability; totals include the actual fortification and non-stacking commander bonuses. No reserves, account data, or private collection are exposed. Reading the overview costs nothing and does not mutate the game. Protection, active duels, GPS/motion, cooldowns, available heroes and gold/diamond requirements gate the local/remote preparation buttons. Opening the overview does not spend resources. A formation snapshot is checked again before attack selection and confirmation. Counter-specific bonuses are explicitly excluded from baseline DEF; the existing army selection calculates the actual battle. Bot data is local, not multiplayer. The prior garrison dropdown is replaced by direct role chips; the full assignment/role change/release/cancel regression remains enabled.

## v0.8.15 – Attack armies

Heldenkarten → Armeen manages up to 20 named reusable formations, each with 1–6 unique unit IDs, a source plot or the free collection, and current availability/power. Create, edit and delete templates without changing hero assignments. Names are unique case-insensitively, 1–32 characters. Templates serialize within HeroRoster without a schema bump; old saves start with no templates. Source-specific attacks include free units plus reserve units from exactly that owned, unlocked plot; no other reserves or defenders. Free collection mode uses only free units. Stale templates remain editable and cannot be launched until every selected unit is eligible again. Attack preparation supports loading or saving a template, current forecast and costs. Final combat revalidates source and units, plus existing target, safety and cost checks. No movement duration or physical relocation is introduced. Templates may reference the same unit as they are non-reserving presets. Guest demo uses its existing separate in-memory game. Existing direct model attack API remains for backward compatibility.

## v0.8.16 – Animated battle replay

Successful model resolution emits a detached BattleReplay with actual participants, final ATK/DEF, ownership outcome, fees, reward, victory XP, and player injuries. The UI shows this snapshot after the normal single transaction has already completed and been queued for saving. A full-screen battle scene displays both armies with bundled 2D sprites, approach motion, class-specific sword slashes, arrow trails, shield rings, cavalry charges, assassin dashes, paladin light, mage orbs and commander banners. Wounded player units fade and receive a medical marker only if the model actually injured them; enemy injuries are not invented. Animated power bars show formation power, not invented health. Skip, replay, exit and reduced-motion handling do not mutate the game. Includes attack, bot defense and free practice. Last real replay is retained for the current session in the hero center; text reports persist as before. No new 3D models, skeletal animations, combat rounds, or online multiplayer are introduced. Tests cover snapshot integrity, injuries, free practice and skip/replay behavior.

## v0.8.17 – Hospital and reinforcement

Heldenkarten → Lazarett or an owned plot → Lazarett displays all wounded heroes and live remaining recovery time. Build/upgrade hospital levels 1–3 for 250/600/1200 gold; maximum level is min(building level,3). Best owned non-blocked hospital reduces new wound duration by 15/30/45%, non-stacking. Base recovery remains 15 minutes on victory, 60 on loss. Existing injury deadlines are unchanged; healing completes automatically from the saved timestamp, including offline. Hospital belongs to the plot, transfers with ownership, and is clamped after conquest. No purchase with real money or extra treatment fees. Old plots load with level zero.

Heldenkarten → Verstärken or own plot → Verstärken lets players choose target, free collection or owned source, heroes, and defense/reserve role. Confirmed transfers are instantaneous and free in this local phase. They add to (never replace) the target formation, respect shared capacity and reject invalid/stale source, ownership, duel locks or wounded units atomically. Existing source defenders may be moved only after explicit confirmation. No movement timer, alliance support, or multiplayer backend is introduced. Demo uses its existing separate game. The previous v0.8.16 APK passed CI.

## v0.8.18 preparation

Separate Supabase staging migration and PostgreSQL CI added. Android remains local; see backend/README.md. Fix hospital UI test scroll settling without disabling assertions.

## v0.8.18 — Local military UX refresh (separate from online staging)

Compact searchable source/target selectors replace expanding plot-chip lists. Own plot names (max 32 chars) persist, clear on ownership transfer; IDs remain in details. Reinforcement preview shows exact whole-garrison before/after defense and reserve power, including non-stacking commander bonus. Shared comparison widget explains strength share (not probability), relative player margin, deterministic tie rule and exact calculation components (base, counters, commander, buildings). Both attack selection and replay use the same calculation engine. The battlefield uses larger active view, compact result view, procedural layered terrain/wall/flags/shadows, and existing original sprites. Results show real costs, net gold, wounds, XP and conquest protection. Roboto requested in app theme; device fallback applies. Online staging is not activated. Existing combat rules and six-hero limit retained.

## RC29 – Local strategic campaign foundation
New real saves: one sword, 500 gold, zero diamonds. Existing rosters retained; first verified claim 72h protection. Barracks and saved recruit queue, exclusive deployments, 24h siege / 12h raid, defense preparation, travel timers, profile inventory and HQ. Offline deadlines resolved on reopen. Sabotage, market/chests, challenge mode, server migration, full balancing and device QA remain open. Existing tutorial and isolated demo retained.

### RC29 follow-up
Daily hero market (10% discount, one offer/day), one-time milestone rewards, demo-only time advance, and sabotage (12h notice, 12h half passive income) added. Actual challenge remains free practice, not live player-vs-player. The server still uses the separate immediate remote staging model and must be migrated before launch.

## RC30 – Campaign map and balance
Saved march origin/departure with progress and illustrative straight-line map routes; siege countdown markers. Late reinforcements rejected. Six shared rival defense units per owner, at most two on L1, separate three-unit attack pool. Local simulation only; rivals redistribute on ownership changes. Overdue roster normalization uses battle time. Legacy marches with no source show a destination marker. Online not deployed.

## RC31 – Friendly challenges and defense scenarios
Local friendly bot challenge selects free units and a rival, no territory/currency/injury effects, first daily win grants 10 XP, persisted daily limit. Not real negotiated PvP. Simulated incoming attacks now support all three attack types. Old duel resolution normalizes at event time. Challenge replay remains read-only.
