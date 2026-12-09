@tool
class_name StaticSpellData extends StaticItemData

@export var school: SpellTypes.MagicSchool
@export_flags("Anchor", "Impulse", "Targets", "Subjects", "Remaining Impact") var input: int
@export_flags("Anchor", "Impulse", "Targets", "Subjects", "Remaining Impact") var output: int

static func create(script: Script, item_id: int) -> StaticSpellData:
	var data := StaticSpellData.new()
	data.id = item_id
	data.implementation = script
	return data
