@tool
class_name StaticModifierData extends StaticItemData

static func create(script: Script, item_id: int) -> StaticModifierData:
	var data := StaticModifierData.new()
	data.id = item_id
	data.implementation = script
	return data
