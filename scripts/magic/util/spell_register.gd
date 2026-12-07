class_name SpellRegister extends RefCounted

## A spell only supports the attributes declared in its attributes dictionary.
enum Attribute {
	FORCE_SCALE,
	SHAPE,
	PROJECTILE_SIZE,
	PROJECTILE_COUNT,
	PROJECTILE_SPEED_SCALE,
	SPAWN_REGION,
}

enum SpawnRegion { STANDARD, CLOSE }

## Branch fields an elementary spell can read or produce during its own eval.
enum Field {
	ANCHOR = 1 << 0,
	IMPULSE = 1 << 1,
	TARGETS = 1 << 2,
	SUBJECTS = 1 << 3,
	REMAINING_IMPACT = 1 << 4,
}

static var _register: Array[Script] = []

static func register_all(path: String = "res://scripts/magic/spells") -> void:
	for file in DirAccess.open(path).get_files():
		if file.get_extension() == "gd":
			var spell: Script = ResourceLoader.load(path.path_join(file), "Script")
			# TODO: avoid new (?)
			_register.append(spell)
	_register.make_read_only()

class SpellInfo:
	var _school: MagicSchool
	var _input: int
	var _output: int

	var school: MagicSchool:
		get: return _school
	var input: int:
		get: return _input
	var output: int:
		get: return _output

	func _init(magic_school: MagicSchool, input_fields: int = 0, output_fields: int = 0) -> void:
		_school = magic_school
		_input = input_fields
		_output = output_fields

enum MagicSchool {
	ELEMENTAL,
	BLOOD,

	SIZE
}
