## Somebody who can work for the player: what for, how well and for how much. The resources in
## scenes/season/career/staff are the people to choose from; they are made up.
class_name StaffMember
extends Resource

enum Role { COACH, FITNESS_TRAINER, PHYSIO, MENTAL_COACH, MANAGER }

const ROLE_NAMES: Dictionary[Role, String] = {
	Role.COACH: "Coach",
	Role.FITNESS_TRAINER: "Fitness Trainer",
	Role.PHYSIO: "Physio",
	Role.MENTAL_COACH: "Mental Coach",
	Role.MANAGER: "Manager",
}
## What gets better by the strength of somebody in the role
const ROLE_EFFECTS: Dictionary[Role, String] = {
	Role.COACH: "Your strokes improve faster in training.",
	Role.FITNESS_TRAINER: "Fitness training and health work bring more.",
	Role.PHYSIO: "You recover faster and get injured less.",
	Role.MENTAL_COACH: "Mental training brings more, and you play in better form.",
	Role.MANAGER: "Sponsors pay more, and players rather train with you.",
}

@export var full_name: String = ""
@export var country_code: String = ""
@export var role: Role = Role.COACH
## How much better things get, as a share
@export_range(0.0, 1.0, 0.05) var strength: float = 0.25
## Wage per week ($)
@export var wage: int = 1000
## World ranking the player needs for them to come; 0: any
@export var needed_rank: int = 0
@export var personality: Personality
## The skill they are best at, null for none (see CareerRules.specialty_bonus)
@export var specialty: Skill


func role_name() -> String:
	return TranslationServer.translate(ROLE_NAMES[role])
