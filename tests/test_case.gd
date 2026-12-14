class_name TestCase
extends RefCounted

var failures: Array[String] = []
var check_count: int = 0

var _current_test: String = ""


func run() -> void:
	for method_info in get_method_list():
		var method_name: String = method_info["name"]
		if not method_name.begins_with("test_"):
			continue
		_current_test = method_name
		call(method_name)


func assert_true(condition: bool, message: String = "") -> void:
	check_count += 1
	if condition:
		return
	_record_failure(message, "expected true, got false")


func assert_false(condition: bool, message: String = "") -> void:
	check_count += 1
	if not condition:
		return
	_record_failure(message, "expected false, got true")


func assert_equal(actual: Variant, expected: Variant, message: String = "") -> void:
	check_count += 1
	if actual == expected:
		return
	_record_failure(message, "expected %s, got %s" % [expected, actual])


func _record_failure(message: String, details: String) -> void:
	var text := details
	if not message.is_empty():
		text = "%s (%s)" % [message, details]
	failures.append("%s: %s" % [_current_test, text])
