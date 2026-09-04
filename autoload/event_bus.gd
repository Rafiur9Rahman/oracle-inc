extends Node
## EventBus — the one place cross-system signals are declared.
##
## RULES
##   - EventBus holds NO state and NO logic. It only declares signals.
##   - Systems (scripts/systems/*) emit. Screens (scripts/ui/*) and other
##     systems listen. A screen never reaches into a system's internals.
##   - Signal names are past-tense facts ("phase_advanced"), never commands.
##   - Every signal here is documented in docs/SIGNALS.md with emitter/listener.
##
## Signals are added per milestone as systems that emit them arrive. The set
## below covers M0 (flow) plus the imminent M1/M2 contract so listeners can be
## written against a stable surface.

# --- Application flow -------------------------------------------------------
## A brand-new campaign has been created. seed_value is the master RNG seed.
signal game_started(seed_value: int)
## A saved campaign has been loaded into GameState.
signal game_loaded(slot: StringName)
## The player has left an active campaign and returned to the main menu.
signal returned_to_menu

# --- Time (TimeSystem, M2) ------------------------------------------------
## A phase boundary was crossed. phase is 0..5.
signal phase_advanced(week: int, phase: int)
## A new week began (emitted after the week's first phase_advanced).
signal week_advanced(week: int)
## The 7-week scenario finished. outcome_id names the ending reached.
signal scenario_ended(outcome_id: StringName)

# --- Resources (CompanyState, M2) ---------------------------------------
## Any tracked resource changed. snapshot carries the full current set:
## {coin, insight, action_points, credibility, suspicion}.
signal resources_changed(snapshot: Dictionary)

# --- Appointments (AppointmentSystem, M3) ------------------------------
## A client was accepted / postponed / rejected. Listeners re-read the campaign.
signal appointments_changed

# --- Prophecy (M4) ---------------------------------------------------
## The player wants to open the builder for this accepted client.
signal build_prophecy_requested(client_id: StringName)
## A prophecy draft was sealed into the campaign.
signal prophecy_sealed(prophecy_id: StringName)
## A prophecy was resolved (M6). report is a ResolutionReport.to_dict().
signal prophecy_resolved(prophecy_id: StringName, report: Dictionary)

# --- Operations & evidence (OperationSystem, M5) ----------------------
signal operation_scheduled(operation_id: StringName)
signal operation_resolved(operation_id: StringName)
signal evidence_changed

# --- Narrative / staff / office (M7) ---------------------------------
signal event_triggered(event_id: StringName)
signal event_resolved(event_id: StringName, choice_id: StringName)
signal staff_changed
signal office_upgraded(tier_id: StringName)

# --- Accessibility (M9, declared early so UI can bind now) --------------
signal reduced_motion_changed(enabled: bool)

# --- Exploration (M11) --------------------------------------------------
## The player entered a different walkable location.
signal location_changed(location_id: StringName)
## Movement/interaction lock state flipped (dialogue, menu, cutscene, transition).
signal movement_lock_changed(locked: bool)
## Contextual interaction prompt text; "" hides it.
signal interaction_prompt_changed(text: String)
## The player walked onto a door tile.
signal door_entered(location_id: StringName, spawn_id: StringName, facing: StringName)
## Something wants a dialogue box shown. Holds a &"dialogue" lock until dismissed.
signal dialogue_requested(lines: PackedStringArray, speaker: String)
## An interactable wants a ledger-overlay tab opened (appointments/prophecies/
## city/company/archive). game_root mounts the overlay.
signal ledger_requested(route: StringName)
## The player rested / closed up — fade and advance one phase.
signal rest_requested
## The shop OPEN/CLOSED sign was flipped.
signal shop_open_changed(is_open: bool)
## A dialogue box just closed (last page dismissed).
signal dialogue_dismissed

# --- NPC lifecycle (NPCScheduleSystem / ClientActor, M13) -------------
signal client_arrived(client_id: StringName)
signal client_departed(client_id: StringName)
signal client_state_changed(client_id: StringName, state: StringName)

# --- Field sites (FieldSite / FieldSiteSystem, M20) -------------------
## The player is standing at a field site. game_root mounts the field-site panel.
signal field_site_requested(site_id: StringName)

## A town rite was performed on a prophecy (temple reading, public proclamation).
signal town_rite_performed(rite_id: StringName, prophecy_id: StringName)
## The player is standing at a town rite's place. game_root mounts its panel.
signal town_rite_requested(rite_id: StringName)

# --- Informant (Informant / InformantSystem, M15b) -------------------
## The player spoke to the street informant. game_root mounts the informant panel.
signal informant_requested
## A prophecy dossier was bought — its hidden reading is now visible in the ledger.
signal informant_intel_bought(prophecy_id: StringName)
