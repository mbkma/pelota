## What an opponent has learned about the user's player over the career: where they serve and hit to
## and which plans they came with. Whoever has seen a plan before is ready for it.
class_name OpponentStudy
extends Resource

## Most serves or shots of a kind noted, so that new habits count
const MOST: int = 40

@export var tendencies := MatchTendencies.new()
## Matches played with each plan
@export var plans: Dictionary[Tactic, int] = {}


## Notes a match played with `plan` (null without one) and what the player showed in it (null if it
## was simulated).
func note_match(plan: Tactic, shown: MatchTendencies) -> void:
	if plan:
		plans[plan] = plans.get(plan, 0) + 1
	if shown:
		_add(tendencies.deuce_serves, shown.deuce_serves)
		_add(tendencies.ad_serves, shown.ad_serves)
		_add(tendencies.forehands, shown.forehands)
		_add(tendencies.backhands, shown.backhands)


func times_seen(plan: Tactic) -> int:
	return plans.get(plan, 0)


## Lets `memory` begin the match with what is known.
func recall(memory: OpponentMemory) -> void:
	for spot: OpponentMemory.ServeSpot in OpponentMemory.ServeSpot.values():
		for from_side: int in [1, -1]:
			var seen: Array[int] = (
				tendencies.deuce_serves if from_side == 1 else tendencies.ad_serves
			)
			for i in _samples(seen, spot):
				memory.see_serve(from_side, spot)
	for i in 2:
		for shot in _samples(tendencies.forehands, i):
			memory.see_shot(AiPointContext.BallSide.FOREHAND, i == 0)
		for shot in _samples(tendencies.backhands, i):
			memory.see_shot(AiPointContext.BallSide.BACKHAND, i == 0)


## A few shots that show the share of `counts[index]`
static func _samples(counts: Array[int], index: int) -> int:
	var total: int = 0
	for count in counts:
		total += count
	return 0 if total == 0 else roundi(5.0 * counts[index] / total)


static func _add(counts: Array[int], more: Array[int]) -> void:
	for i in counts.size():
		counts[i] += more[i]
	if counts.max() > MOST:
		for i in counts.size():
			counts[i] = roundi(counts[i] * 0.5)
