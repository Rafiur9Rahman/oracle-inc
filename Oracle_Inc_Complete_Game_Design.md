# ORACLE INC.

## Complete Game Design and Godot Production Blueprint

**Genre:** 2D narrative management simulation / strategy tycoon  
**Platform:** Windows PC first, Steam release  
**Engine:** Godot 4.x  
**Perspective:** Top-down GBA-style story RPG exploration, supported by dialogue, prophecy and management panels  
**Business model:** Premium single-player game; no microtransactions  
**Target price:** £9.99–£14.99 depending on final content and polish  
**Target session:** 20–45 minutes  
**Target campaign:** 8–12 hours for a first successful run, with replayable endings and challenge modes

---

# 1. High concept

You run a fortune-telling company in a fantasy city. Clients pay you to predict their future—but your real business is secretly manipulating people and events until your predictions come true.

The player begins as an unknown street oracle making harmless predictions for ordinary citizens. Over time, they recruit informants, bribe officials, influence merchants, manipulate elections, advise rulers and manufacture prophecies capable of reshaping the city.

Every prophecy is a contract. The more specific, dramatic and unlikely it is, the more reputation and money it can earn. However, it also becomes harder and more dangerous to fulfil. A failed prediction damages credibility. Evidence of manipulation increases suspicion. If the city concludes that the oracle is a fraud, the company can be destroyed.

The fantasy is not simply “guessing the future.” It is becoming powerful enough to create the future.

## One-sentence pitch

**Run an oracle business, sell prophecies, and secretly manipulate the world to make them come true.**

## Player promise

The game lets the player feel clever, devious and increasingly powerful while watching small decisions create interconnected consequences across a living city.

---

# 2. Design pillars

## 2.1 Predict, then engineer

The central mechanic must always remain visible. The player creates or accepts a prophecy and then uses information, influence, money and agents to make it happen.

## 2.2 Readable complexity

The simulation should produce surprising interactions without becoming an unreadable spreadsheet. Every important outcome must explain what contributed to it.

## 2.3 Tempting risk

Safe, vague predictions produce modest income. Specific and spectacular prophecies create the greatest rewards and the most dangerous situations.

## 2.4 A city that remembers

Clients, factions and districts remember what the player did. A fulfilled prophecy can affect prices, relationships, careers, public fear and future requests.

## 2.5 Dark humour with human consequences

The tone should be witty and theatrical, but clients are not disposable numbers. Their personal stories give meaning to the player's manipulation.

---

# 3. The player experience

## Opening

The campaign begins in a cramped market stall during heavy rain. The player controls the Oracle directly in a top-down pixel-art shop. They can walk behind the counter, inspect the crystal lens, light the candles and read the ledger inherited from their missing mentor. A hand-painted sign beside the entrance reads **FORTUNES — ONE COIN**.

The bell above the door rings. The first client, a nervous baker, physically enters from the rainy street, walks to the waiting area and approaches the desk. The player sits opposite her to begin the conversation. She asks whether the magistrate will approve a market permit. The tutorial teaches the player to move, interact, inspect clues, form a modest prophecy and spend a favour to influence the result.

The baker returns delighted. A gold coin lands on the table. The oracle writes the first successful prophecy into the ledger. Behind the final line is a note in the mentor's handwriting:

> A prediction is merely a future insufficiently encouraged.

This begins the campaign and its mystery.

## Long-term journey

1. **The Stall:** Learn readings, rumours and small interventions.
2. **The Parlour:** Serve wealthy clients and recruit the first agents.
3. **The House of Oracles:** Gain faction access and manipulate district events.
4. **The Royal Observatory:** Advise the court and influence city-wide outcomes.
5. **The Invisible Hand:** Decide whether to rule through truth, fraud, fear or self-fulfilling faith.

---

# 4. Core gameplay loop

The game has two connected layers:

- **Exploration layer:** The player directly walks around the shop, market and later city districts, speaks to people, follows leads, collects information and witnesses consequences.
- **Management layer:** Sitting at the consultation desk, opening the ledger or using an investigation board opens focused interfaces for readings, prophecies, staff, operations and finances.

The player is never a floating cursor managing a static screen. Menus support the physical world rather than replacing it.

Each in-game day is divided into morning, opening hours, afternoon and evening. Seven days create a weekly resolution cycle.

## Phase 1: Morning exploration and intelligence

The player wakes in the back room or arrives at the shop. Reports and letters are delivered as physical objects. The player can speak to employees before opening. They receive:

- Rumours from districts
- Agent reports
- Market and political changes
- Active prophecy updates
- Invitations, threats and opportunities
- A forecast of approaching public events

## Phase 2: Open the shop and receive clients

The player turns the sign to **OPEN**. Scheduled and walk-in clients enter through the door, navigate to a waiting point and react to the room. The player can greet them personally, make them wait, prioritise another client or close early. Time allows the player to see only some of them. Each client has:

- A public request
- Hidden motives
- Personal traits
- Relationships to other characters
- A budget
- A tolerance for vague or frightening predictions
- Potential importance to future storylines

The player chooses which clients to accept, postpone or reject.

## Phase 3: Desk consultation and prophecy construction

When the player and client sit at the consultation desk, the exploration view transitions into a close dialogue presentation while preserving the pixel-art portraits. During a reading, the player gathers limited clues and builds a prophecy using modular components:

- **Subject:** who or what will be affected
- **Outcome:** what will occur
- **Time window:** when it will happen
- **Condition:** what must precede it
- **Symbol:** optional poetic imagery that permits interpretation
- **Confidence:** how strongly the oracle states it

Example:

> Before the next full moon, the baker's petition will be approved after a voice from the harbour speaks in his favour.

Greater specificity increases potential credibility and payment, but lowers the natural probability of success and creates more evidence if manipulated.

## Phase 4: City exploration and operations

After appointments, the player can leave the shop and explore unlocked city locations. Some operations happen through direct conversations or environmental interactions; complex ones are planned from the ledger or map. The player spends limited time and action points to influence active prophecies. Actions include:

- Gather information
- Spread a rumour
- Bribe a minor official
- Persuade a contact
- Forge a letter
- Arrange a meeting
- Hire temporary help
- Sabotage an obstacle
- Plant evidence
- Delay an event
- Protect a person
- Do nothing and trust probability

Some operations resolve immediately. Others take several days or create follow-up decisions.

## Phase 5: Evening return and resolution

World events are simulated. Prophecies may:

- Come true exactly
- Come true through an acceptable interpretation
- Partially succeed
- Fail
- Be fulfilled but expose manipulation
- Produce an unintended consequence

The player receives a clear causal breakdown rather than a mysterious score.

## Phase 6: Shop management

The player handles:

- Finances and wages
- Agent assignments
- Office upgrades
- Research
- Public messaging
- Evidence removal
- Employee problems
- Personal story decisions

Then the calendar advances.

## Physical interaction loop

The repeated small-scale loop should feel like a story RPG:

1. Hear the shop-door bell.
2. Watch an NPC enter and find a waiting position.
3. Walk over and speak to them.
4. Lead them to the consultation desk or refuse service.
5. Sit down and conduct the reading.
6. Watch the client leave with a visible emotional reaction.
7. Explore the world to gather clues or engineer the prediction.
8. Meet the client again later and see the consequence in person.

NPC arrival and departure should never require a loading screen inside the shop.

---

# 5. Prophecy system

This is the game's signature system and must receive the most design and testing attention.

## 5.1 Prophecy anatomy

Every prophecy is stored as structured data, not free-form text alone.

```text
subject + outcome + target + deadline + condition + confidence + symbolic_clause
```

The game converts the selected components into grammatically varied sentences. Players may name the prophecy, but core mechanical meaning always comes from supported components.

## 5.2 Prophecy qualities

Each prophecy receives values for:

- **Specificity:** How precise the claim is
- **Difficulty:** How unlikely the outcome is without interference
- **Drama:** How interesting it is to the public
- **Plausibility:** Whether the client is likely to believe it
- **Profit:** Immediate fee and potential bonus
- **Exposure:** How suspicious fulfilment could appear
- **Interpretive flexibility:** How many outcomes could reasonably count as success

## 5.3 Confidence levels

- **Possibility:** Low reward and low credibility change
- **Omen:** Moderate risk with flexible language
- **Certain:** High reward and severe failure penalty
- **Sacred proclamation:** Public, highly profitable and extremely dangerous

## 5.4 Resolution calculation

Resolution should combine:

- Base probability of the event
- Known world state
- Client and NPC traits
- Completed operations
- Agent skill
- Faction interference
- Rival oracle activity
- Hidden complications
- A small seeded random factor

The result must be deterministic when loading the same saved state. Random values should be generated from a stored seed so saves cannot be rerolled merely by reopening the game.

## 5.5 Interpretive fulfilment

Symbolic language can save a prophecy in clever ways. If the player predicts that “a red bird will announce the merchant's fall,” this might resolve through:

- A messenger wearing the Red Finch guild emblem
- A ship named The Red Bird
- An actual trained bird
- A newspaper illustration

The player can intentionally create one interpretation, but excessive reliance on technical fulfilment frustrates clients and reduces trust.

## 5.6 Prophecy chains

Later in the game, one prophecy can create conditions for another. The player might predict a shortage, use the resulting panic to change market behaviour, and then predict the rise of a particular merchant.

The interface must visualise these dependencies as a compact node network.

---

# 6. Resources and statistics

## Primary resources

### Coin

Used for wages, upgrades, bribes and operations. Debt is allowed briefly, but sustained insolvency ends the company.

### Insight

Research currency gained from readings, reports and unusual outcomes. Used to unlock prophecy components, methods and passive bonuses.

### Favour

Separate relationship currency held with individual factions. Powerful operations consume favour.

### Action points

The player's weekly operational capacity. Office and staff upgrades increase or improve its use.

## Company statistics

### Credibility

Public belief in the oracle's accuracy. High credibility attracts richer clients and makes bold predictions believable.

### Suspicion

Accumulated belief that outcomes are being manipulated. Suspicion creates investigations, blackmail and raids. It should rise through traceable methods, not simply through success.

### Influence

The company's capacity to alter major events. It unlocks access but also makes factions treat the oracle as a political actor.

### Notoriety

How widely known the company is. Notoriety brings opportunities and danger; it is not purely beneficial.

## Desired tension

Credibility and suspicion are not opposites. The player can be both highly trusted and highly suspected. This creates the late-game fantasy of being too useful to remove but too dangerous to ignore.

---

# 7. City simulation

The city contains five districts and six factions in the initial release.

## Districts

### Lantern Market

Merchants, craftspeople and ordinary clients. Cheap information and rapidly changing prices.

### The Harbour

Shipping, foreign news, smugglers and weather-related events.

### Gilded Heights

Nobility, luxury businesses and private scandals.

### Temple Ward

Religious authorities, healers and rival interpretations of fate.

### Crown District

Government, courts, guards and the royal palace.

## Factions

- Merchant Compact
- Harbour Union
- Noble Houses
- Temple of the Unwritten Star
- City Watch
- Royal Court

Each faction tracks:

- Relationship with the player
- Power
- Fear
- Internal stability
- Relationships with other factions
- Current objectives
- Knowledge of the player's methods

## Simulation boundaries

The game should simulate only variables that produce player-facing decisions. It does not need thousands of autonomous citizens. Named characters, faction values and event chains can create the impression of a much larger world at a manageable development cost.

---

# 8. Clients and characters

## Character structure

Each named NPC contains:

- Name, portrait and occupation
- District and faction
- Wealth
- Trust in the oracle
- Courage, greed, loyalty and scepticism traits
- Relationships
- Secrets
- Current desire
- Memory tags from previous events
- Possible story arcs

## Example clients

### Mara Venn, the baker

The tutorial client. Kind but increasingly ambitious if helped. She may eventually control food supplies during a crisis.

### Captain Orso Vale

A superstitious harbour captain who becomes either a loyal informant or a dangerous smuggler.

### Lady Seraphine Dey

A noble widow who requests predictions about potential spouses while secretly testing whether the oracle can be recruited for political work.

### Investigator Elian Rook

A city official assigned to detect manufactured prophecies. Rook can become an enemy, reluctant ally or believer.

### Sister Calyx

A sincere temple oracle whose predictions appear genuinely supernatural. She challenges the player's understanding of whether fate exists.

### Chancellor Varo

A political strategist who views prophecy as a tool of government and attempts to control the player.

## Rival oracle system

Three rivals compete for clients and narrative authority:

- **The Golden Seer:** Wealthy, fashionable and commercially aggressive
- **Mother Ash:** Loved by ordinary citizens and difficult to discredit
- **The Silent Child:** Rarely speaks, but makes disturbingly accurate predictions

Rivals can contradict the player, steal clients, investigate operations or propose temporary alliances.

---

# 9. Agents and staff

The player may hire up to six active staff members, with a larger pool available later.

## Roles

### Reader

Improves client analysis and reveals hidden motives.

### Whisper

Spreads rumours and shifts public sentiment.

### Fixer

Handles bribery, sabotage and evidence removal.

### Scribe

Improves prophecy wording, flexibility and research.

### Envoy

Builds faction relationships and arranges meetings.

### Watcher

Collects intelligence and detects rival operations.

## Staff traits

Each employee has two strengths, one flaw and a loyalty value. Examples include discreet, theatrical, connected, greedy, devout and reckless.

Employees can form relationships, request raises, object to immoral operations, betray the company or become central characters. Staff should be authored characters with procedural variations, not disposable stat blocks.

---

# 10. Operations and evidence

## Operation properties

Every manipulation method has:

- Cost
- Duration
- Required access
- Success chance
- Suspicion risk
- Evidence type
- Potential collateral effect
- Relevant employee skill

## Evidence system

Manipulation can leave:

- Financial records
- Witnesses
- Forged documents
- Physical traces
- Rumour patterns
- Agent exposure

Suspicion represents public pressure, while evidence represents concrete investigative progress. The player can reduce suspicion through successful public work, but actual evidence must be destroyed, discredited or redirected.

An investigation screen shows separate evidence threads rather than one generic danger bar.

## Failure philosophy

Failed operations should create new situations instead of merely displaying “failed.” A bribe may be rejected, accepted at a higher price, reported to the Watch or used to blackmail the player later.

---

# 11. Research and progression

The research tree has four branches.

## Sight

Better readings, additional clues, improved probability estimates and detection of hidden conditions.

## Tongue

More persuasive prophecy language, public proclamations, rumours and damage control.

## Hand

Improved operations, agents, forgery, bribery and covert influence.

## Veil

Evidence protection, counter-investigation, false trails and mysterious late-game abilities.

Research unlocks options rather than simple percentage increases wherever possible.

## Office progression

### Market stall

One appointment slot, minimal storage, public exposure.

### Back-room parlour

Privacy, two appointment slots and first employee desk.

### House of Oracles

Specialised rooms, four staff stations and public reception.

### Royal Observatory

Large animated celestial instrument, map room, archive and six staff stations.

Upgrades appear visually in the main office scene so progress feels tangible.

---

# 12. Events and narrative structure

## Campaign acts

### Act I — Small truths

The player establishes the business, learns the city's relationships and finds evidence that the missing mentor manipulated a famous historical prophecy.

### Act II — Manufactured belief

Factions begin using predictions as political weapons. Rival oracles emerge, and the player chooses whether to remain neutral.

### Act III — The prophecy war

Conflicting public predictions destabilise the city. Markets, protests and elections respond to belief itself.

### Act IV — The final prediction

The player discovers that the mentor predicted the city's destruction. The final campaign asks whether to prevent it, cause it, reinterpret it or expose the entire prophecy industry.

## Event format

Events appear as illustrated cards containing:

- Short title
- Character portrait or scene illustration
- 80–180 words of text
- Two to four decisions
- Visible immediate costs
- Hidden or partially forecast consequences
- Optional skill, faction or employee-specific choices

## Endings

- **The Honest Oracle:** Expose manipulation and build an evidence-based advisory institution
- **The Power Behind the Crown:** Quietly control the government
- **The Living Prophet:** Convince the city that the player is sacred
- **The Great Fraud:** Escape with immense wealth before exposure
- **The Fulfilled Catastrophe:** Cause the mentor's final prophecy to occur
- **The Broken Wheel:** Destroy the city's dependence on prophecy
- **The True Seer:** Discover and embrace an apparently supernatural path

---

# 13. Difficulty and replayability

## Difficulty modes

- **Story:** Generous finances and clear probability information
- **Oracle:** Intended balanced experience
- **Charlatan:** Limited information, aggressive rivals and permanent consequences

## Replayability

- Randomised client order and traits
- Different faction objectives
- Procedurally assembled minor prophecies
- Multiple major story decisions
- Rival variation
- Unlockable starting backgrounds
- Challenge campaigns
- Ironman mode

## Starting backgrounds

- Former temple novice
- Disgraced court adviser
- Travelling performer
- Merchant's apprentice

Each changes starting resources, contacts and dialogue—not the entire campaign.

---

# 14. Visual identity

## Overall direction

The game should look like a **lost high-end GBA story RPG about a candlelit fortune-teller's shop**. The overworld is crisp, richly detailed pixel art. Illuminated-manuscript decoration appears in dialogue boxes, ledgers, prophecy cards and important transitions.

It should not look like generic modern pixel art or directly copy any existing game's tiles, characters or interface. Use original tilesets, strong silhouettes, small expressive animations, warm pools of candlelight and selective jewel-toned colour.

## Pixel specification

- Logical game resolution: **320×180**, displayed using integer scaling
- Tile size: **16×16 pixels**
- Standard character footprint: **16×16 pixels**
- Standard character artwork: approximately **16×24 or 24×32 pixels**, extending above the collision footprint
- Four directions: down, left, right and up
- Minimum walking animation: three frames per direction
- Additional key animations: idle, sit, interact, surprised and distressed
- Texture filtering: nearest-neighbour only
- Pixel snapping: enabled for 2D transforms and vertices
- Camera movement: whole-pixel positions with no sub-pixel shimmer
- Use a controlled palette per location while retaining the shared game colours

## Colour palette

- Near-black indigo: `#111322`
- Midnight blue: `#1B2038`
- Parchment: `#D8C9A5`
- Aged paper shadow: `#9C8965`
- Candle gold: `#D6A84B`
- Prophecy violet: `#7456A8`
- Omen crimson: `#9E3F4C`
- Success jade: `#4E8B72`
- Ink: `#29252B`

Gold should highlight interactive elements. Violet represents uncertain fate. Crimson represents danger and suspicion. Avoid bright saturated colours across entire screens.

## Art style

- Crisp 32-bit-era handheld pixel art with deliberate clusters and limited shading
- Compact characters with expressive heads and recognisable clothing silhouettes
- Tile-based interiors and streets enriched with animated props and lighting overlays
- Original character portraits in higher-resolution pixel art for major conversations
- Celestial diagrams, wax seals, thread and handwritten annotations in ledger interfaces
- Animation through blinking, breathing, footstep cycles, cloth movement, candle flicker, rain and particles
- Important prophecies illustrated as pixel-art tarot cards

## Main shop location

The shop is the game's visual home and a fully walkable map. It contains:

- Front door with bell and client spawn point
- Waiting area with a limited number of seats
- Oracle's consultation desk
- A navigable space behind and around the desk
- Crystal lens or scrying bowl on the desk
- Ledger placed on the desk
- Notice board on the wall
- Window showing the current district, weather and time
- Staff physically working, walking and reacting as the office expands
- A back room for sleeping, storage and private conversations

The player walks to objects and presses the interaction button:

- Ledger → active prophecies
- City map → districts and operations
- Crystal lens → readings and research
- Notice board → clients and opportunities
- Locked drawer → evidence
- Coin box → finances

During opening hours, clients use navigation paths to enter, queue, sit, approach the desk and leave. Their sprites display short emotes for impatience, anxiety, delight or suspicion.

## Screen layout

Use a 16:9 logical viewport of 320×180. Scale it by whole-number multiples where possible: 4× for 1280×720 and 6× for 1920×1080. Use letterboxing for unsupported aspect ratios rather than distorting pixels.

### Exploration HUD

- A compact top strip that can be hidden during story scenes
- Date and time period on the left
- Coin, Insight and remaining energy/action points in the centre
- Contextual interaction prompt near the player
- Credibility and Suspicion shown mainly in the ledger, not permanently dominating the world view

### World area

The centre is the walkable tile map. Dialogue boxes appear at the bottom. Full management panels appear only when the player interacts with the relevant object.

### Ledger navigation

Opening the ledger pauses the world and displays five diegetic tabs:

- Appointments
- Prophecies
- City
- Company
- Archive

## Prophecy construction screen

The client's portrait remains visible on the left. In the centre is a parchment sentence assembled from selectable phrases. Mechanical consequences update on the right.

Selected phrases should physically slide into the sentence. Ink spreads beneath newly selected words. When confirmed, the player presses a wax seal onto the page and the prophecy card moves into the active ledger.

## City map

The player explores individual tile-based locations and moves between them through an illustrated travel map. Districts glow when selected. Active prophecies appear as coloured threads connecting people, places and events. Multiple connected predictions gradually make the map resemble a conspiracy board.

## Walkable locations

The first release should include compact, meaningful maps rather than a huge empty world:

- Oracle shop and back room
- Lantern Market street
- Bakery
- Harbour office and dock
- Noble townhouse
- Temple courtyard and interior
- Watch office
- Palace antechamber and observatory

Every location must support at least one recurring gameplay purpose: meeting contacts, gathering evidence, performing an operation, buying an upgrade or witnessing a consequence.

## Audio

- Low strings, hammered dulcimer, frame drums, glass harmonics and quiet choir textures
- Music layers intensify with suspicion and political power
- Close, tactile interface sounds: paper, quill, coins, wax, thread and wooden drawers
- Sparse voice barks rather than full voice acting
- A distinct three-note motif when a prophecy is fulfilled

---

# 15. User experience principles

- Never hide why an important outcome happened
- Show predicted ranges rather than false precision early in the game
- Allow tooltips to be pinned
- Use colour plus icons, never colour alone
- Pause time whenever a decision panel is open
- Support remappable controls, text scaling, reduced motion and high-contrast mode
- Autosave at the start of every phase and keep three rotating autosaves
- Allow manual saves outside Ironman mode
- Keep ordinary turns fast; animated sequences must be skippable

---

# 16. Scope for the first commercial version

## Required for version 1.0

- Direct player movement and interaction
- NPC schedules, shop arrivals, queues and navigation
- Eight compact walkable locations
- Four campaign acts
- Five districts
- Six factions
- Three rival oracles
- 35–45 authored named characters
- Approximately 120 authored narrative events
- 150+ modular minor-client combinations
- Four office tiers
- Six staff roles
- Four research branches
- At least six endings
- Tutorial, settings, save system and accessibility options
- Steam achievements and cloud-save support after the core game is stable

## Explicitly out of scope

- Multiplayer
- Seamless or fully simulated open world
- Free text interpreted by an online AI service
- Voice acting for every line
- 3D environments
- Mobile version at initial launch
- Mod support before release
- Procedural generation of all narrative text

These exclusions protect the quality and prevent the project becoming impossible for a small developer.

---

# 17. Minimum viable prototype

Before building the whole campaign, create a 20–30 minute vertical slice containing:

- One walkable market-stall shop
- Responsive four-direction player movement, collision and interaction
- One client who enters, queues, approaches the desk and leaves using navigation
- One small exterior market map
- One district
- Five clients
- Ten prophecy combinations
- Four operations
- Credibility and suspicion
- One employee
- One investigator event chain
- One office upgrade
- One success and one failure ending

The prototype is successful if movement feels good, players understand the premise without explanation, the arriving client makes the shop feel alive, players enjoy constructing prophecies and can explain why their predictions succeeded or failed.

Do not produce all narrative content before this loop has been play-tested.

---

# 18. Godot technical architecture

## Recommended project structure

```text
res://
  autoload/
    game_state.gd
    event_bus.gd
    save_manager.gd
    audio_manager.gd
    scene_router.gd
  data/
    resources/
    clients/
    events/
    prophecies/
    operations/
    research/
    localisation/
  scenes/
    boot/
    main_menu/
    office/
    world/
    locations/
    player/
    npcs/
    dialogue/
    appointment/
    prophecy_builder/
    city_map/
    operations/
    company/
    archive/
    settings/
    shared/
  scripts/
    models/
    systems/
    ui/
    utilities/
  art/
    characters/
    environments/
    ui/
    icons/
    effects/
  audio/
    music/
    ambience/
    sfx/
  tests/
```

## Architecture principles

- Use Godot Resources for static design data
- Use plain serialisable dictionaries or dedicated state classes for mutable campaign state
- Keep simulation logic separate from Control-node UI scripts
- Use signals through a small EventBus for global state changes
- Avoid a single enormous GameManager
- Build screens as reusable scenes
- Use seeded `RandomNumberGenerator` instances
- Store stable string IDs rather than node references in save files
- Make content data-driven so new clients and events do not require code changes

## Core systems

### GameState

Owns the current campaign date, resources, company stats, staff IDs, relationships and active prophecy IDs.

### TimeSystem

Advances phases and weeks, triggers scheduled events and refreshes appointments.

### ExplorationSystem

Coordinates player transitions between walkable locations, interactable objects, doorways and scripted sequences without containing character movement itself.

### NPCScheduleSystem

Spawns scheduled visitors, assigns navigation targets and controls state transitions such as entering, waiting, approaching, consulting and leaving. Use `AStarGrid2D` or `NavigationAgent2D` only after comparing which is simpler and more deterministic for the tile maps.

### ProphecySystem

Validates prophecy components, calculates qualities, creates active prophecy state and resolves fulfilment.

### WorldSystem

Stores district, faction and character variables and applies world effects.

### OperationSystem

Checks costs and requirements, schedules operations, creates evidence and resolves consequences.

### EventSystem

Selects eligible authored events using conditions, priority, cooldowns and one-shot flags.

### StaffSystem

Handles assignments, traits, loyalty, wages and staff events.

### SaveManager

Uses versioned JSON saves with migrations. Save data should contain a schema version, game version and seed.

## Suggested data resources

```gdscript
class_name ProphecyTemplate
extends Resource

@export var id: StringName
@export var subject_tags: Array[StringName]
@export var outcome_id: StringName
@export var base_difficulty: float
@export var drama: int
@export var permitted_conditions: Array[StringName]
@export_multiline var sentence_pattern: String
```

```gdscript
class_name OperationDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var coin_cost: int
@export var action_cost: int
@export var duration_phases: int
@export var required_access: Array[StringName]
@export var evidence_type: StringName
@export var base_success_chance: float
```

## Save data rules

- Never serialise live Nodes
- Give every content object a stable ID
- Store completed and active event IDs
- Store the random seed and generator state where necessary
- Include save migrations from the first prototype onward
- Write saves atomically using a temporary file followed by replacement

## Testing priorities

- Prophecy scoring produces expected monotonic changes
- Save/load round-trips without losing state
- Seeded resolutions remain deterministic
- Events cannot trigger when conditions fail
- Resource costs cannot be paid twice
- A week can always progress without soft-locking
- Player cannot cross collision boundaries or become trapped by an NPC
- Client arrival, queuing, desk approach and departure complete reliably
- Cutscenes return control to the player and cannot leave movement locked
- UI works at supported resolutions
- Pixel art remains sharp and correctly aligned at every supported scale

Use GUT if adding an automated Godot test framework is acceptable; otherwise create headless test scenes and scripts.

---

# 19. Production roadmap

## Milestone 1 — Paper design and simulation harness

- Define the first ten prophecy outcomes
- Implement scoring and resolution as code without final UI
- Run automated simulation batches to detect dominant strategies

## Milestone 2 — Greybox vertical slice

- Walkable tile-based shop and small market exterior
- Player controller, collisions, doors and interaction prompts
- Client navigation, queue and consultation sequence
- Client appointment
- Prophecy builder
- Operations
- Weekly resolution
- Save/load

Use placeholder art and prove that the loop is fun.

## Milestone 3 — Visual vertical slice

- Final-quality office illustration
- Five finished portraits
- Animation, music and sound
- Tutorial and investigator chain
- Public demo build

## Milestone 4 — Content production

- Remaining districts, clients, factions and events
- Research and office progression
- Rival system
- Campaign acts

## Milestone 5 — Alpha

- Complete campaign playable
- Balance, event coverage and save migration testing
- Accessibility and settings

## Milestone 6 — Demo and Steam page

- Demo covering the stall chapter
- Trailer and screenshots focused on prediction/manipulation
- Wishlist campaign and creator outreach

## Milestone 7 — Beta and launch

- External playtesting
- Performance and compatibility
- Achievement integration
- Final balancing and localisation preparation

---

# 20. Commercial positioning

## Store description

**Predict the future. Then make it happen.**

Oracle Inc. is a 2D narrative management game about running a fortune-telling business in a city where belief moves markets and prophecies can topple kings. Read your clients, construct profitable predictions, recruit a network of agents and secretly engineer events before time runs out. Every fulfilled prophecy increases your credibility—but every bribe, forgery and convenient accident leaves evidence behind.

## Trailer structure

1. A client asks: “Will I become king?”
2. The player seals the prophecy.
3. Rapid shots of bribery, rumours, alliances and sabotage.
4. The prince is crowned.
5. Credibility rises.
6. A hidden evidence drawer opens.
7. Investigator Rook says: “Remarkable prediction. Almost too remarkable.”
8. Title: **ORACLE INC. — PREDICT THE FUTURE. THEN MAKE IT HAPPEN.**

## Marketable features

- Construct prophecies with meaningful risk and reward
- Manipulate a connected city of clients and factions
- Recruit spies, fixers, readers and professional rumourmongers
- Hide evidence from an investigator who learns your methods
- Choose what kind of oracle—and what kind of ruler—you become

---

# 21. Master prompt for Claude Code

Copy everything below into Claude Code after placing this design document in the project root.

```text
You are helping me build a commercial 2D PC game named Oracle Inc. in Godot 4.x using GDScript.

The complete game design is in `Oracle_Inc_Complete_Game_Design.md`. Read that file in full before proposing or changing anything. Treat it as the product direction, but challenge technical choices that would make the project fragile or unnecessarily difficult.

Oracle Inc. is a narrative management/tycoon game in which the player sells prophecies and then secretly manipulates the city to make them come true. Its defining loop is:

receive intelligence → choose clients → construct prophecies → perform operations → resolve outcomes → manage the company → advance time.

We are not building the entire final game at once. We are building a clean, data-driven vertical slice that can grow into the commercial game.

FIRST RESPONSE — DO NOT WRITE CODE YET

1. Inspect the existing repository completely.
2. Explain its current structure, what already works, the Godot version and any important project settings.
3. Identify conflicts between the repository and the design document.
4. Propose a vertical-slice implementation plan with small milestones and explicit acceptance criteria.
5. List the files you expect to create or modify.
6. Ask only questions that genuinely block the first milestone. Make sensible defaults for cosmetic details.

ENGINEERING RULES

- Use typed GDScript compatible with the repository's Godot 4.x version.
- Keep simulation logic independent from UI nodes.
- Use Godot Resource classes for static content definitions.
- Use stable StringName IDs for content and references.
- Use versioned, deterministic save data and seeded RNG.
- Prefer composition and focused systems over deep inheritance.
- Do not create a giant singleton that owns all behaviour.
- Autoloads should be few and have clearly defined responsibilities.
- Use signals deliberately and document important signal flows.
- No external online services are required.
- Do not introduce plugins or dependencies without explaining why.
- Do not silently replace existing working code.
- Preserve unrelated changes in the repository.
- Add concise comments for non-obvious logic, not for self-explanatory lines.
- Make UI responsive for 1920×1080 and 1280×720.
- Ensure keyboard and mouse navigation for core interfaces.

VERTICAL SLICE CONTENT

Implement only:

- One walkable market-stall shop and one small exterior market map
- Four-direction player movement, collision, camera and interaction system
- NPC navigation and state machine: enter → queue/wait → approach desk → consult → react → leave
- One district: Lantern Market
- Five clients, including Mara Venn and Investigator Elian Rook
- Ten supported prophecy combinations
- Four operations: gather information, spread rumour, bribe official and forge letter
- Coin, Insight, action points, Credibility and Suspicion
- One employee role: Watcher
- One short investigator event chain
- One office upgrade
- A seven-week scenario
- One successful ending and one failure ending
- Main menu, new game, continue, settings and save/load

VISUAL DIRECTION

Create a polished greybox using TileMapLayer, CharacterBody2D, AnimatedSprite2D and reusable Control scenes. The final visual identity is an original GBA-era story RPG inside a candlelit oracle's shop: midnight indigo, parchment, muted gold, prophecy violet and omen crimson. The player must be able to walk freely through the world. Avoid generic neon UI and do not copy existing game tiles, sprites or interfaces.

Use a 320×180 logical viewport, 16×16 tiles, nearest-neighbour texture filtering, integer scaling and pixel snapping. Use theme resources so placeholder UI can later be replaced globally. Make panels resemble layered parchment and dark wood. Use subtle transitions, but respect a reduced-motion setting. Clearly label placeholder artwork.

IMPLEMENTATION ORDER

1. Project foundations, pixel-perfect viewport and data models
2. Player movement, collisions, interactions and map transitions
3. NPC navigation, schedules, queuing and scripted consultation sequence
4. Time, resources and deterministic game state
5. Client appointment and dialogue flow
6. Prophecy builder and scoring
7. Operations, evidence and resolution breakdown
8. Event chain and endings
9. Save/load, settings, visual polish and accessibility
10. Automated/headless tests and export verification

For each milestone:

- State the goal and acceptance criteria before editing.
- Implement the smallest complete slice.
- Run relevant Godot validation or headless tests.
- Report exactly what changed, what was tested and any remaining risk.
- Stop after completing the milestone so I can review it before proceeding.

PROPHECY REQUIREMENTS

A prophecy must be structured data containing subject, outcome, target, deadline, optional condition, confidence and optional symbolic clause. It must calculate specificity, difficulty, drama, plausibility, reward, exposure and interpretive flexibility. The UI must show how selections affect these values.

Resolution must provide a player-readable causal breakdown. Given the same save and RNG state, it must produce the same result. Do not implement free-text AI interpretation.

CONTENT REQUIREMENTS

Store clients, operations, prophecy components and authored events as data rather than hard-coding them into UI scenes. Narrative events need conditions, choices, effects, priority, cooldown and one-shot support. Validate missing IDs and invalid references with useful errors.

SAVE REQUIREMENTS

Use versioned saves with a schema version, game version and seed. Never serialise Nodes. Use atomic writes, rotating autosaves and a migration entry point from the beginning.

DEFINITION OF DONE FOR THE VERTICAL SLICE

A new player can start a game, control the Oracle in four directions, walk around the shop and market, interact with objects, watch a client enter and approach the desk, conduct a conversation, inspect clues, construct a prophecy, explore to influence it, advance time, understand why it succeeded or failed, experience the investigator chain, reach an ending, close the game and continue from a valid save. There must be no known navigation failure or soft lock in the seven-week scenario.

Begin by inspecting the repository and responding with the requested assessment and plan. Do not write code in your first response.
```

---

# 22. Final creative rule

Every feature should reinforce the sentence:

> **I said it would happen—now I must make it happen without anyone discovering how.**

If a proposed system does not strengthen prediction, manipulation, consequence or the fantasy of growing influence, it should probably be removed.
