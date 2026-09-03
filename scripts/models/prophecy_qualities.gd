class_name ProphecyQualities
extends RefCounted
## The seven derived values a prophecy is judged on (design doc §5.2).
## Computed by ProphecySystem.score(); never authored.

var specificity: float = 0.0   ## how precise the claim is
var difficulty: float = 0.0    ## how unlikely without interference
var drama: float = 0.0         ## how interesting to the public
var plausibility: float = 0.0  ## whether the client will believe it
var reward: int = 0            ## coin fee + potential bonus
var exposure: float = 0.0      ## how suspicious fulfilment could look if manipulated
var flexibility: float = 0.0   ## how many outcomes could reasonably count as success

func to_dict() -> Dictionary:
	return {
		"specificity": specificity,
		"difficulty": difficulty,
		"drama": drama,
		"plausibility": plausibility,
		"reward": reward,
		"exposure": exposure,
		"flexibility": flexibility,
	}
