# Car Flipper Prototype — Improvement Roadmap

A step-by-step checklist of high-impact upgrades for the project, ordered from quick wins to deeper systems and polish. Check off items (`- [x]`) as you complete them.

---

## Phase 1: Quick Wins & Code Fixes

Fast, low-risk fixes that immediately improve accuracy, stability, and maintainability.

- [x] **1.1 Fix marketplace listing thumbnails**
  - **Files:** `listing_card.gd` (reusing `workshop_3d.gd`)
  - Replace the narrow string checks (`"Coupé"`, `"Insignia"`, `"Tesla"`, `"Transit"`) in `listing_card.gd` with `Workshop3DScript.detect_body_type(data)`.
  - Map `"hatchback"`, `"coupe"`, `"sedan"`, and `"van"` directly to `res://sprites/<type>.jpg` so all 120+ car templates show matching thumbnails.
  - **Done when:** Coupes, sedans, hatchbacks, and vans in the marketplace all display the correct body-style image.

- [x] **1.2 Fix midnight time rollover**
  - **Files:** `global.gd`, `main.gd`
  - Add a shared helper in `global.gd` (e.g., `advance_time(mins: int)`) that wraps `current_time_mins >= 1440` by incrementing `current_day` (or triggers an end-of-day rollover/fatigue warning past late evening).
  - Route time deductions in `main.gd` (`try_consume_energy_and_time`, `_on_minigame_completed`, `_on_3d_dirt_scrub_progress`) through this helper instead of mutating `current_time_mins` directly.
  - **Done when:** Passing `23:59` cleanly advances to Day N+1 and triggers due deliveries on schedule.

- [x] **1.3 Allow editing asking prices & delisting cars**
  - **Files:** `inventory.gd`, `global.gd`
  - In the `For Sale (AutoTrader)` tab of `inventory.gd`, add an **Update Price** input/button to adjust `asking_price` on listed vehicles without waiting forever on overpriced ads.
  - Add a **Delist / Move to Bay** button (enabled when `Global.has_empty_bay()`) that removes the car from `Global.listed_cars`, removes its pending messages, and restores it to an open garage bay.
  - **Done when:** Players can lower/raise an ad price or pull a listed car back into the garage cleanly.

- [x] **1.4 Deduplicate offer logic & clean up legacy 2D code**
  - **Files:** `global.gd`, `marketplace.gd`, `inventory.gd`, `main.gd`
  - Move offer accept/decline logic (`_on_accept_offer`/`_on_decline_offer` in `marketplace.gd` and `_accept`/`_decline` in `inventory.gd`) into `Global.accept_offer(msg)` and `Global.decline_offer(msg)`.
  - Remove unused legacy 2D workshop remnants in `main.gd` (`_on_dirt_gui_input`, `pending_offers`, `offer_timer`, and unused `dirt_visuals` handling).
  - **Done when:** Accepting/declining offers shares a single code path and `main.gd` has no dead 2D dirt/offer code.

---

## Phase 2: Interactive 3D Workshop Upgrades

Make the existing 3D lift, opening hood, engine bay, and `CarPaint` setup actively drive gameplay.

- [x] **2.1 Tie part markers and repairs to the hood & 2-post lift**
  - **Files:** `workshop_3d.gd`, `main.gd`
  - Assign each part in `PART_COORDS` / a new metadata map to a zone: `"engine_bay"` (`water_pump`, `timing_chain`, `spark_plugs`, `ignition_coils`, `onboard_charger`, etc.), `"undercarriage"` (`exhaust_backbox`, `brake_lines`, `clutch_assembly`, `dpf_filter`, `haldex_pump`, `front_upper_control_arm`), or `"exterior"`.
  - Position markers accurately inside the engine bay or beneath the car (removing the flat `base_y := 0.72` / `no_depth_test = true` hack so they sit physically on the vehicle).
  - Require opening the hood for engine-bay parts and raising the lift for undercarriage parts, smoothly orbiting/framing the camera toward the active zone when selected or toggled.
  - **Done when:** Players open the hood to work on engine/EV parts, raise the lift for underbody repairs, and the camera frames each area nicely.

- [x] **2.2 Add 3D hover tooltips/labels for part markers**
  - **Files:** `workshop_3d.gd`
  - Raycast or screen-space project hovered markers in `_gui_input` / `_process` and display a clean floating label showing the part name and status (`Needs Order`, `In Transit`, `Ready to Install`, or `OK`).
  - Slightly enlarge/pulse the hovered marker for tactile click feedback.
  - **Done when:** Hovering any glowing marker identifies the part and its repair state before clicking.

- [x] **2.3 Connect fluid servicing visually to hood & underbody zones**
  - **Files:** `main.gd`, `workshop_3d.gd`, `fluid_panel.gd`
  - Link engine oil, coolant, brake fluid, and washer fluid actions to the open hood (and oil drain to the raised lift for extra realism, if desired).
  - Highlight the matching bay component (e.g., `OilCap`, `CoolantTank`) or spawn simple visual/HUD cues when the player selects a fluid from the dropdown.
  - **Done when:** Selecting/servicing a fluid highlights where it lives on the car and ties naturally into the 3D bay.

- [x] **2.4 Add cosmetic detailing, paint polishing & wheel swaps**
  - **Files:** `workshop_3d.gd`, `main.gd`, `global.gd`
  - Add a **paint condition/oxidation** attribute (starting dull/high-roughness) that turns glossy as the player polishes panels with a buffer tool.
  - Expand `set_car_paint_from_id` in `workshop_3d.gd` to support custom resprays stored on the car dictionary (`paint_color`), with trending colors earning higher buyer offers.
  - Add optional **alloy wheel swaps** (stock vs. upgraded sets) that boost visual appeal and resale value.
  - **Done when:** Polishing, respraying, and upgrading wheels visibly change the 3D car and persist across save/load.

- [x] **2.5 Automatic Before & After SubViewport snapshots**
  - **Files:** `workshop_3d.gd`, `global.gd`, `inventory.gd`, `past_projects.gd`
  - Capture a `SubViewport` image when a car first enters the workshop (before repairs/cleaning) and another when it is listed for sale, saving them to `user://snapshots/<car_id>_before.png` and `_after.png`.
  - Display the Before / After thumbnails side-by-side on the AutoTrader listing in `inventory.gd` and on completed flip cards in `past_projects.gd`.
  - **Done when:** Every flipped vehicle keeps a visual Before & After record in your listings and past projects history.

- [x] **2.6 Articulated manual 2-post lift arms & alignment damage**
  - **Files:** `workshop_3d.gd`, `main.gd`, `global.gd`
  - Replace short static lift arms with 4 articulated 2-stage telescoping arms with manual floor-plane drag IK and per-vehicle jacking points (`hatchback`, `coupe`, `sedan`, `van`).
  - Arms start stowed on every new vehicle so players must position them per car; pads rise to kiss frame rails before lifting.
  - Attempting to raise the lift with misaligned/unset arms triggers a tilted emergency stop, sparks, and resale-value damage (`EV Battery Undertray Scraped!` / `Sill & Floorpan Crushed!` / `Car Slipped Off Unset Lift Arms!`).
  - **Done when:** All 4 arms reach every body type's jacking points, drag smoothly with snapping, persist per car, and punish unsafe lifts.

---

## Phase 3: Economy, Risk & Progression Depth

Give flipping real strategic decisions, meaningful risk-reward, and long-term goals.

- [x] **3.1 Scale cleaning value with vehicle price**
  - **Files:** `global.gd`, `main.gd`
  - Replace the flat `£15` per dirt spot penalty/bonus with a percentage of the vehicle's resale value (e.g., `1%–2%` per spot, plus a **Showroom Clean** bonus when 0 spots remain).
  - Update both car generation in `global.gd` and scrub completion payouts in `main.gd` to use the same shared calculation.
  - **Done when:** Detailing a £50,000 EV or sports car is just as financially worthwhile as detailing a £2,000 hatchback.

- [x] **3.2 Pre-purchase inspections & alternative sourcing channels**
  - **Files:** `marketplace.gd`, `global.gd`
  - Let players spend time/energy or a small fee to **Inspect / Test Drive** a listing before buying—uncovering hidden faults or exposing dishonest seller descriptions.
  - Add higher-risk, higher-reward sourcing options alongside normal listings (e.g., **Salvage Auctions** with bidding or **Barn Finds** needing heavy restoration).
  - **Done when:** Buying blindly carries real risk while inspecting smartly protects your profit margins.

- [x] **3.3 Buyer counter-offers & rotating weekly market trends**
  - **Files:** `global.gd`, `marketplace.gd`, `inventory.gd`
  - Add a **Counter-Offer** option on buyer offer messages so players can negotiate upward instead of only accepting or declining.
  - Introduce rotating **weekly market trends** (e.g., *"Fuel price spike: EVs +20%"*, *"Summer heatwave: Coupes in demand"*, *"Courier boom: Vans +15%"*) displayed in the hub/marketplace and factored into `resale_value` and offer frequency.
  - **Done when:** Market trends shift periodically and players can haggle back with interested buyers.

- [x] **3.4 Workshop & Tool Upgrade Shop**
  - **Files:** `garage_hub.gd`, `global.gd`, `main.gd`, `workshop_3d.gd`, `install_minigame.gd`
  - Add persistent upgrade levels in `global.gd` (saved to `savegame.json`) and a **Workshop Upgrades** UI next to garage bay expansion in `garage_hub.gd`:
    - **Impact Wrench:** Wider torque zone / fewer bolts in `install_minigame.gd`.
    - **Pressure Washer / Rotary Buffer:** Larger `SPONGE_BRUSH_RADIUS_M` and lower scrub energy cost in `workshop_3d.gd` / `main.gd`.
    - **Pro Diagnostic Tablet:** Combines OBD scanner + multimeter into a single faster/cheaper scan.
    - **Trade Parts Account:** Discounts part prices and cuts delivery times.
  - **Done when:** Each upgrade can be purchased once funds allow, persists across saves, and noticeably speeds up flips.

- [x] **3.5 Trader Reputation system (1–5 stars)**
  - **Files:** `global.gd`, `marketplace.gd`, `inventory.gd`, `garage_hub.gd`
  - Track a player reputation rating (1.0–5.0 stars) affected by repair quality (new OEM vs. risky used parts), cleanliness at sale, and fair pricing.
  - Tie higher reputation to stronger buyer offers, more inquiries per day, and unlocking luxury/exotic car tiers.
  - **Done when:** Reputation is visible in the hub/marketplace and directly rewards clean, reliable restorations.

---

## Phase 4: Polish, Audio, Time Flow & UI

Elevate game feel, clarity, and overall presentation.

- [x] **4.1 Audio pool, pitch variation & workshop SFX**
  - **Files:** `global.gd`, `workshop_3d.gd`, `main.gd`, `fluid_panel.gd`, `install_minigame.gd`
  - Replace the single `sfx_player` in `global.gd` with a small pool of `AudioStreamPlayer` nodes and subtle random `pitch_scale` variation so overlapping sounds never cut each other off.
  - Add SFX for lift hydraulics, hood latch, wrench ratchets, fluid pouring, notification chimes (new offers/deliveries), and optional garage ambience/radio with a mute toggle.
  - **Done when:** Rapid interactions sound crisp and layered, and every major workshop action has audio feedback.

- [x] **4.2 End-of-Day Summary Modal & "Wait 1 Hour" button**
  - **Files:** `global.gd`, `garage_hub.gd`, `main.gd`
  - Show an **End-of-Day Summary Modal** after `end_day()` detailing daily rent paid, parts delivered, new buyer messages received, and net worth change.
  - Add a **Wait 1 Hour** button in the garage/workshop so players can pass time for same-day deliveries without sleeping a full day.
  - **Done when:** Ending a day gives clear feedback and waiting for express deliveries feels smooth.

- [x] **4.3 Parts & Deliveries tab in Inventory**
  - **Files:** `inventory.gd`
  - Add a third tab showing owned items in `Global.part_inventory` (new vs. used counts) and active shipments in `Global.pending_orders` with arrival day/time ETAs and linked vehicles.
  - **Done when:** Players can inspect all stocked parts and track incoming deliveries from one place.

- [x] **4.4 Upgraded global UI theme & visual hierarchy**
  - **Files:** `global.gd`, `garage_hub.gd`, `marketplace.gd`, `main.gd`, `inventory.gd`, `past_projects.gd`
  - Upgrade `apply_global_theme()` in `global.gd` with a cohesive automotive/workshop palette, custom font, clean borders, and consistent spacing/button states.
  - Add visual progress bars for Energy and Car Repair Completion, EV/ICE badges, and color-coded profit-margin indicators across listings and inventory cards.
  - **Done when:** Every screen shares a unified, polished garage/AutoTrader look.

- [x] **4.5 Polish install minigames**
  - **Files:** `install_minigame.gd`
  - Upgrade the torque-bolt minigame with wrench/bolt visuals, screen shake/flash on hit or miss, and clearer target-zone feedback.
  - Add spark/glow FX on wrong/correct connections in the wiring minigame, and connect Impact Wrench perks (or an optional fast-install perk for repeat low-tier parts).
  - **Done when:** Both minigames feel snappy, readable, and rewarding to play.

- [x] **4.6 Richer Garage Hub overview**
  - **Files:** `garage_hub.gd`, `garage_hub.tscn`
  - Evolve the hub into a clearer workshop dashboard (or interactive 3D multi-bay overview) surfacing occupied bays, active flip progress, incoming deliveries, unread offers, active market trend, and reputation at a glance.
  - **Done when:** Returning to the hub immediately communicates what needs attention next.
