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
