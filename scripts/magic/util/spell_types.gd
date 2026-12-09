class_name SpellTypes extends RefCounted

## A spell only supports the attributes declared in its attributes dictionary.
enum Attribute {
	FORCE_SCALE,
	SHAPE,
	PROJECTILE_SIZE,
	PROJECTILE_COUNT,
	PROJECTILE_SPEED_SCALE,
	SPAWN_REGION,
	DAMAGE,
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

enum MagicSchool {
	ELEMENTAL,
	BLOOD,
}
