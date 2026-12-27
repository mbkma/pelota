## A group of tests: every method whose name starts with "test_" is one, and may await. A test fails
## with the first check that does not hold, or with any error the engine or a script reports.
class_name TestSuite
extends Node

## What went wrong in the running test
var failures: PackedStringArray = []


## Runs before every test.
func before_each() -> void:
	pass


## Runs after every test.
func after_each() -> void:
	pass


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [message, expected, actual])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(
		absf(actual - expected) <= tolerance,
		"%s: expected %.3f ± %.3f, got %.3f" % [message, expected, tolerance, actual]
	)
