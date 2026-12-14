class_name CharacterParams
extends RefCounted
## Plain-data container for every tweakable aspect of the avatar.
##
## It deliberately holds no scene references so it can be copied cheaply,
## serialized to JSON and handed to the UI or the character builder.

const HAIR_STYLES := ["bald", "short", "bob", "long", "ponytail", "curly"]
const ACCESSORIES := ["none", "glasses", "cap"]

var height: float = 1.78          # metres, floor to crown of head
var build: float = 0.5            # 0 = slim, 1 = broad / heavy
var head_size: float = 1.0        # multiplier on the head radius
var skin: Color = Color(0.70, 0.51, 0.38)
var hair_style: String = "short"
var hair_color: Color = Color(0.24, 0.16, 0.10)
var eye_color: Color = Color(0.24, 0.42, 0.72)
var top_color: Color = Color(0.32, 0.52, 0.92)
var bottom_color: Color = Color(0.22, 0.25, 0.34)
var sleeve_length: float = 0.55    # 0 = sleeveless, 1 = full length
var bottom_length: float = 1.0     # 0 = shorts, 1 = full trousers
var accessory: String = "none"     # none | glasses | cap


## Returns an independent copy so callers can mutate freely.
func duplicate() -> CharacterParams:
	var copy := CharacterParams.new()
	copy.height = height
	copy.build = build
	copy.head_size = head_size
	copy.skin = skin
	copy.hair_style = hair_style
	copy.hair_color = hair_color
	copy.eye_color = eye_color
	copy.top_color = top_color
	copy.bottom_color = bottom_color
	copy.sleeve_length = sleeve_length
	copy.bottom_length = bottom_length
	copy.accessory = accessory
	return copy


## Clamps every value into a sane range and coerces the enumerated fields.
func normalize() -> CharacterParams:
	height = clampf(height, 1.45, 2.05)
	build = clampf(build, 0.0, 1.0)
	head_size = clampf(head_size, 0.82, 1.18)
	sleeve_length = clampf(sleeve_length, 0.0, 1.0)
	bottom_length = clampf(bottom_length, 0.0, 1.0)
	if not hair_style in HAIR_STYLES:
		hair_style = "short"
	if not accessory in ACCESSORIES:
		accessory = "none"
	return self


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"height": height,
		"build": build,
		"head_size": head_size,
		"skin": skin.to_html(),
		"hair_style": hair_style,
		"hair_color": hair_color.to_html(),
		"eye_color": eye_color.to_html(),
		"top_color": top_color.to_html(),
		"bottom_color": bottom_color.to_html(),
		"sleeve_length": sleeve_length,
		"bottom_length": bottom_length,
		"accessory": accessory,
	}


## Rebuilds a parameter set from a dictionary produced by [method to_dict].
static func parse(data: Variant) -> CharacterParams:
	var params := CharacterParams.new()
	if typeof(data) != TYPE_DICTIONARY:
		return params
	var d: Dictionary = data
	if d.has("height"):
		params.height = float(d["height"])
	if d.has("build"):
		params.build = float(d["build"])
	if d.has("head_size"):
		params.head_size = float(d["head_size"])
	if d.has("skin"):
		params.skin = Color.from_string(str(d["skin"]), Color.BLACK)
	if d.has("hair_style"):
		params.hair_style = str(d["hair_style"])
	if d.has("hair_color"):
		params.hair_color = Color.from_string(str(d["hair_color"]), Color.BLACK)
	if d.has("eye_color"):
		params.eye_color = Color.from_string(str(d["eye_color"]), Color.BLACK)
	if d.has("top_color"):
		params.top_color = Color.from_string(str(d["top_color"]), Color.BLACK)
	if d.has("bottom_color"):
		params.bottom_color = Color.from_string(str(d["bottom_color"]), Color.BLACK)
	if d.has("sleeve_length"):
		params.sleeve_length = float(d["sleeve_length"])
	if d.has("bottom_length"):
		params.bottom_length = float(d["bottom_length"])
	if d.has("accessory"):
		params.accessory = str(d["accessory"])
	return params.normalize()
