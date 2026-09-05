# Oracle Inc. production art direction

## Why the concept currently loses quality

The Oracle shop concept is 1572×1001 pixels. M16 reduced the complete image to
352×224 in one operation so it could fit the existing 320×180 world camera.
That is a reduction of roughly 4.5 source pixels per game pixel on each axis.
Fine colour shifts, bottle highlights, wood grain, fabric edging and small
silhouette details are therefore averaged together before Godot displays the
map. Nearest-neighbour scaling then enlarges those already-collapsed pixels.

This is not a Godot compression fault: the imported PNG uses lossless texture
compression with mipmaps disabled. The loss happened when a detailed concept
illustration was treated as a finished whole-room game texture.

## Locked technical frame

- Engine: Godot 4.7, GL Compatibility.
- View: top-down three-quarter orthographic RPG interior.
- Gameplay viewport: 320×180; integer-scaled presentation.
- World grid: 16×16 pixels.
- Character cells: 32×32 pixels, bottom-centre foot anchor.
- Runtime filtering: nearest-neighbour for cleaned pixel assets.
- Background rule: no further whole-room concept downscales.
- Depth layers: ground, rear structure, furniture/body, actors, foreground lip,
  local light/weather.
- Collision rule: authored from the visible base/footprint of each chunk, never
  from its upper silhouette.

Increasing the native viewport would preserve more illustration detail, but it
would also require rebuilding every character, UI/world scale assumption and
map asset. The controlled first step is to prove a richer palette and clearer
materials within the existing frame. A resolution migration is a later product
decision, not a hidden side effect of this art pass.

## Visual system

- Shape: sturdy carved furniture, tall narrow storage, soft upholstered seats,
  angular celestial ornament.
- Silhouette: object bases and walkable gaps must remain obvious at native size.
- Edge: deliberate hard pixel clusters; no blurred pseudo-pixels or noisy
  single-pixel texture.
- Light: cool rainy cobalt ambient light from windows, warm amber practical
  lights, restrained gold highlights.
- Detail: concentrate detail on interactable objects and the upper third of
  furniture; keep the central walking floor quieter.
- Materials: dark walnut uses warm brown ramps; glass uses cobalt highlights;
  cloth uses violet/crimson ramps; plants use muted jade; paper uses parchment.

### Palette roles

| Role | Starting colour |
|---|---|
| Deep ink shadow | `#121124` |
| Indigo environment shadow | `#24213F` |
| Dark walnut | `#4B2E35` |
| Oracle violet | `#5A3C88` |
| Rain/cobalt glass | `#2F65B5` |
| Muted jade | `#4F8A58` |
| Crimson upholstery | `#8D3F4D` |
| Restrained gold | `#D89A3D` |
| Candle highlight | `#FFD36A` |
| Parchment | `#D8C59D` |

These are semantic anchors, not a ten-colour limit. Each material may use a
small controlled ramp, but new near-duplicate colours need a visible purpose.

## Shop chunk order

Each chunk must pass collision, depth and native-scale visual review before the
next one is integrated.

1. North-wall cupboard/bookshelf module.
2. Rain windows, curtains and structural wall bays.
3. Notice board, back-room doorway and right storage.
4. Consultation desk, crystal, books and client-chair foreground.
5. Waiting nook: chairs, table, rug, plants and seat masks.
6. Right-wall evidence/coin storage and prop clusters.
7. Floorboards, runner and low-detail ground variation.
8. Final foreground edges and local lighting integration.

## Approved family target: cupboard 01

The north-wall cupboard is the first approved runtime chunk and the reference
for the remaining shop family.

- Runtime canvas: 80×96 (5×6 tiles), placed at room position `(16, 0)`.
- Visible content keeps its source proportions and is bottom-centred; it is not
  stretched to fill the canvas.
- Body palette: 91 controlled colours after deterministic reduction.
- Separate files: body, eight-pixel front rail and warm local-light mask.
- Layering: every wall-mounted cupboard layer stays behind actors. The front
  rail is independently authored but is not placed over the player because the
  player can only approach this fixture from the south.
- Collision: the fixture group ends at world y=96; the player's foot collider
  stops below that visible base.
- Rebuild command: `tools/art/normalize_shop_cupboard.py` converts the saved
  source target into the three runtime PNGs and a native-scale room preview.

The rainy window bays are the second approved runtime chunk.

- Runtime canvas: 160×96 (10×6 tiles), placed at room position `(80, -32)`.
- Separate material layers: walnut rear structure, cobalt window body, violet
  curtain foreground and a restrained additive rain/amber light mask.
- The one-row negative offset deliberately places the bottom beam at world y=64.
  The initial y=-16 candidate overlapped the consultation desk and was rejected
  after the live capture even though its standalone preview looked acceptable.
- Opaque material layers contain 54, 44 and 20 controlled colours respectively;
  their union recreates the complete source silhouette without duplicate pixels.
- Rebuild command: `tools/art/normalize_shop_window_bays.py`. The accompanying
  native room preview and checkerboard layer sheet are stored beside the source.

The notice-board, back-room-door and storage module is the third approved
runtime chunk.

- Runtime canvas: 128×96 (8×6 tiles), placed at room position `(208, 0)`.
- The open arch is centred over the existing back-room gameplay entrance at
  world `(280, 72)`; a dedicated live capture verifies the player on its
  threshold and the world smoke route verifies the transition still fires.
- Separate files hold the deep doorway shadow, 97-colour structural body,
  15-colour foreground trim and a restrained additive amber light mask.
- The generated source returned a baked neutral checkerboard twice, including
  after a built-in background-removal edit. The saved source was recovered with
  deterministic border-connected backdrop extraction; runtime alpha was then
  hardened and verified rather than treating checker pixels as transparency.
- Rebuild command: `tools/art/normalize_shop_notice_door_storage.py`. Source,
  prompt, extracted master, native room preview and layer sheet remain together
  under `art/source/shop/` for reproducible review.

The consultation desk is the fourth approved runtime chunk.

- Runtime canvas: 128×96 (8×6 tiles), placed at room position `(112, 48)`.
- The desktop layout follows the existing gameplay anchors: ledger `(152,104)`,
  crystal `(176,104)` and appointment book `(200,104)`. The client-chair centre
  remains over the established consultation point at `(168,120)`.
- The 118-colour body keeps the celestial rug, walnut desk, crimson chair and
  tabletop props together. A separate 27-colour chair-front band occupies only
  world y=112..134, matching the old prototype mask while using the new art.
- The first live foreground candidate also raised the desk lip above actors and
  hid the approaching Oracle almost completely. That candidate was rejected;
  fixed-z occlusion is now limited to the chair front so a character's head and
  upper body remain readable.
- The generated RGB checkerboard was removed by connected-border extraction,
  then all three runtime layers passed exact-size and alpha checks. Rebuild with
  `tools/art/normalize_shop_consultation_desk.py`.

The waiting nook is the fifth approved runtime chunk.

- Runtime canvas: 112×112 (7×7 tiles), placed at room position `(16, 80)`.
- Two inward-facing chairs are centred on the established usable-seat anchors
  `(56,120)` and `(88,120)`, with the tea table over its existing solid cells.
  The rug remains walkable and both chair cells remain available to the player
  and client occupancy system.
- Separate ground, 98-colour furniture body, 46-colour chair-front and local
  candle-light layers keep the rug behind neighboring furniture while each
  seated character is occluded only across their lower body.
- The first live furniture scale and a later full-canvas rug were both rejected:
  the former dwarfed the character and the latter crowded the desk. The approved
  furniture is normalized to 82px visible width over an 88×72 rug.
- Chunk 7's continuous floor now clears the retired vertical chair arrangement.
  The nook ground layer consequently owns only its authored 88×72 rug; the
  earlier mirrored clean-floor bridge has been removed from the rebuild.
- Rebuild with `tools/art/normalize_shop_waiting_nook.py`. The furniture source,
  separate genuine-alpha rug source, both prompts, native preview and four-layer
  sheet are retained under `art/source/shop/`.

The right-wall evidence and coin storage is the sixth approved runtime chunk.

- Runtime canvas: 64×128 (4×8 tiles), placed at room position `(288, 64)`.
  The narrow evidence drawers sit against the structural east wall while the
  runner-covered console projects left into the room at character scale.
- The existing evidence and coin interaction anchors remain `(312,104)` and
  `(296,168)`. Live captures verify both prompts against their painted objects.
  A new 2×2-tile console footprint stops the player at the reachable front edge;
  the original east-wall solids continue to cover the cabinet and outer frame.
- Separate 35-colour clean-ground, 116-colour body, 50-colour console-front and
  additive amber-light layers preserve the indigo, blue ceramic, parchment and
  aged-brass separation that was missing from the prototype room.
- The first generated composition was rejected because its tall inventory-pile
  silhouette could not preserve both gameplay anchors at 32px character scale.
  The selected second composition is a compact L-shaped workstation. Its baked
  neutral checkerboard was removed by deterministic border-connected extraction.
- The first live front mask covered the Oracle's head and torso. It was rejected
  and narrowed from local y=77..96 to only the lowest y=88..96 brass/front band;
  the accepted capture keeps the character readable while their feet tuck behind
  the console.
- Chunk 7 now removes the retired whole-room props with one continuous authored
  floor. The storage ground layer consequently owns only a compact contact
  shadow; its earlier same-row clean-floor bridge has been removed. Rebuild with
  `tools/art/normalize_shop_right_storage.py`.

The continuous floor and entrance runner are the seventh approved runtime chunk.

- Runtime canvas: 320×144 (20×9 tiles), placed at room position `(16, 64)` so
  it covers only the walkable interior. The structural side walls and southern
  threshold remain visible from the original room frame.
- A 25-colour full-alpha floorboard layer uses horizontal plum-walnut planks,
  midnight-indigo window reflections and restrained chestnut wear. A separate
  85-colour runner layer places a 56×112 violet-and-aged-gold celestial rug at
  local `(132,32)`, centred from the street threshold toward the desk.
- The floor source was generated at 1870×841, effectively the exact 20:9 target
  aspect, so normalization does not stretch its plank rhythm. The 887×1774
  genuine-alpha runner similarly matches the intended 1:2 visible footprint.
- This layer permanently clears the obsolete whole-room chairs, plants, coin
  table and floor clutter under the production furniture. WaitingNookChunk01
  now keeps only its rug in Ground; RightStorageChunk01 keeps only its contact
  shadow. No copied-floor patches remain in either rebuild.
- Floor art is visual only and introduces no collision. The room's existing
  solid-cell dictionary still builds both physics and navigation. The complete
  smoke route and seated live capture pass over the new floor unchanged.
- Rebuild with `tools/art/normalize_shop_floor.py`. Both generated sources,
  prompts, native room preview and two-layer sheet remain under
  `art/source/shop/`.

The unified edge-depth and ambient-light pass is the eighth approved runtime
chunk and closes the shop vertical slice.

- Runtime canvas: 352×224 (the complete 22×14 room), placed at `(0,0)` as two
  non-interactive presentation layers.
- `EdgeShade` uses a 76-colour violet-black alpha ramp at z=-2. It reinforces
  the north fixture bases, structural side walls and lower corners while staying
  behind every actor, so it cannot hide a character near a wall.
- `AmbientLight` uses smooth authored gradients for cool rain-window spill and
  restrained warm pools at the cupboard, consultation desk, notice storage and
  coin workstation. It is additive at z=7 with 0.34 scene modulation, allowing
  the same colour atmosphere to touch characters and foreground lips without
  repainting any source sprite.
- The integration is deliberately static: reduced-motion presentation remains
  identical, no flicker is introduced, and deterministic captures remain stable.
  It changes no interaction, collision, navigation or simulation state.
- Rebuild with `tools/art/normalize_shop_finish.py`. The native composite and
  two-layer sheet are retained under `art/source/shop/`; final live captures are
  archived as `runtime_m19_shop_final*.png` in the concept-art workspace.

All eight shop chunks have now passed the per-chunk gate. This visual family is
the production reference for later exterior work. That work is currently paused
while the beginning room receives a focused usability and character pass.

## Beginning-room additions (M22)

The owner chair is a ninth, tightly scoped shop asset rather than a repaint of
the complete room. It restores the red velvet chair present in the original
shop concept but erased by the later opaque consultation-desk layer.

- Runtime canvas: 32×48 (2×3 tiles), placed at room `(152,40)` with its seat
  anchor at world `(168,72)`.
- The 43-colour body retains the approved crimson velvet, plum shadow, walnut
  and aged-gold family. A separate 17-colour foreground rail covers only the
  lower seated silhouette.
- The body is clipped below the desk overlap so no chair pixels paint over the
  consultation tabletop. At rest it reads behind the desk; when occupied the
  Oracle remains visible between the chair back and desk edge.
- Rebuild with `tools/art/normalize_shop_oracle_desk_chair.py`. Generated
  source, prompt and native preview remain under `art/source/shop/`.
- The first live captures approved both the empty chair and the occupied desk
  pose. Dedicated seated character frames remain the next character-art gate;
  the current lowered idle is mechanically correct but provisional.

The HUD now follows `oracle_inc_gameplay_mockup.png`: one brass-edged time
plaque, then icon-led values with no full-width backing slab. The dark indigo
chip backgrounds stay translucent so the saturated room remains visible. Coin
is gold, insight violet, actions amber, credibility jade and suspicion crimson.
Labels are carried by tooltips rather than permanently widening the tracker.
The location banner must be reviewed with this row during transitions and may
not overlap it in the final beginning-room polish pass.

## Market Street production rebuild (M21 — paused at 1 of 7)

The north frontage is the first approved exterior chunk and establishes the
street family for every piece that follows.

- `street_shopfronts_01` is an exact 480×112 / 30×7-cell canvas at room `(0,0)`.
  It replaces only the painted north facade; the existing whole-room concept
  remains underneath until the later ground and finish chunks replace it.
- `RearWall` (139 colours, z=-9) carries roof and upper masonry. `FacadeBody`
  (156 colours, z=-8) carries doors, windows, planters, steps and the bakery
  display. `AwningForeground` (121 colours, z=5) contains only the cloth edges
  that may pass over an actor. `LocalLight` is a restrained smooth amber mask,
  additive at z=6 with 0.38 scene modulation.
- The painted Oracle entrance is locked to cell `(12,6)` / world `(200,104)`
  and is the facade's only opening. The bakery display is locked to its examine
  at cell `(24,6)` / world `(384,104)`. The live capture proves the prompt reads
  on the painted window, and the collision capture proves closed facade cells
  stop the Oracle at the visible building edge.
- Rebuild with `tools/art/normalize_street_shopfronts.py`. Generated source,
  extracted source, prompt, native composite and layer sheet remain under
  `art/source/street/`; the three `runtime_m21_street_chunk01*.png` live reviews
  are archived in the concept-art workspace.

When room focus is lifted, the next family is `street_west_stall_01`. It copies
this chunk's cold wet masonry, violet/crimson fabric, walnut, brass and
concentrated amber lighting; it does not copy or rescale the facade itself.

## Per-chunk acceptance gate

1. Source concept is saved separately from the runtime asset.
2. Final dimensions are exact multiples of 16 and the object base aligns to the
   room grid.
3. Back/body and foreground lip are separate images or atlas regions.
4. Alpha, pivot, colour ramps and nearest filtering are verified.
5. Collision follows the base and the interaction probe names the visible item.
6. The player cannot appear inside it and can pass in front/behind only where
   the depth layers make sense.
7. A native 320×180 in-engine capture is reviewed before marking it approved.
