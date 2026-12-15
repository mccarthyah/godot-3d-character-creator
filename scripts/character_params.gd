class_name CharacterParams
extends RefCounted
## Plain-data container for every tweakable aspect of the avatar.
##
## It deliberately holds no scene references so it can be copied cheaply,
## serialized to JSON and handed to the UI or the character builder.

const HAIR_STYLES := ["bald", "short", "bob", "long", "ponytail", "curly"]
const ACCESSORIES := ["none", "glasses"]
const FACE_SHAPES := {"classic": "Classic", "round": "Round", "oval": "Oval", "square": "Square", "heart": "Heart"}
const EYE_SHAPES := {"classic": "Classic", "round": "Round", "almond": "Almond", "relaxed": "Relaxed"}
const MOUTHS := {"smile": "Smile", "neutral": "Neutral", "smirk": "Smirk", "grin": "Grin",
	"laugh": "Laugh", "frown": "Frown", "surprise": "Surprised"}
const BROWS := {"soft": "Soft", "straight": "Straight", "arched": "Arched", "angled": "Angled",
	"worried": "Worried", "none": "None"}
const FACE_STYLES := {"face_shape": FACE_SHAPES, "eye_shape": EYE_SHAPES,
	"mouth_style": MOUTHS, "brow_style": BROWS}
const FACE_RANGES := {
	"jaw_width": Vector2(0.8, 1.16), "chin_length": Vector2(0.85, 1.15),
	"eye_size": Vector2(0.7, 1.2), "eye_spacing": Vector2(0.82, 1.18),
	"eye_tilt": Vector2(-18, 18), "mouth_width": Vector2(0.65, 1.35),
	"mouth_height": Vector2(-1, 1), "brow_height": Vector2(-1, 1),
	"brow_thickness": Vector2(0.45, 1.75), "brow_tilt": Vector2(-18, 18)
}
const Wardrobe = preload("res://scripts/wardrobe_catalog.gd")

var height: float = 1.78          # metres, floor to crown of head
var build: float = 0.5            # 0 = slim, 1 = broad / heavy
var head_size: float = 1.0        # multiplier on the head radius
var skin: Color = Color("e9a373")
var hair_style: String = "short"
var hair_color: Color = Color("503039")
var face_shape := "classic"
var jaw_width := 1.0
var chin_length := 1.0
var eye_shape := "classic"
var eye_size := 1.0
var eye_spacing := 1.0
var eye_tilt := 0.0
var mouth_style := "smile"
var mouth_width := 1.0
var mouth_height := 0.0
var brow_style := "soft"
var brow_thickness := 1.0
var brow_height := 0.0
var brow_tilt := 0.0
var eye_color: Color = Color("338c9a")
var top_color: Color = Color("138e95")
var bottom_color: Color = Color("33405e")
var sleeve_length: float = 1.0    # 0 = sleeveless, 1 = full length
var bottom_length: float = 1.0     # 0 = shorts, 1 = full trousers
var accessory := "none"
var hat := "none"
var outfit := "hoodie"
var cape := "none"
var footwear := "sneakers"
var gloves := "none"
var facial_hair := "none"
var shoe_color := Color("293147")
var glove_color := Color("783f30")
var beard_color := Color("503039")
var hat_color := Color("6640a7")
var cape_color := Color("a82652")


## Returns an independent copy so callers can mutate freely.
func duplicate() -> CharacterParams:
	var copy := CharacterParams.new()
	copy.height = height
	copy.build = build
	copy.head_size = head_size
	copy.skin = skin
	copy.hair_style = hair_style
	copy.hair_color = hair_color
	copy.copy_face(self)
	copy.top_color = top_color
	copy.bottom_color = bottom_color
	copy.sleeve_length = sleeve_length
	copy.bottom_length = bottom_length
	copy.accessory = accessory
	copy.hat = hat
	copy.outfit = outfit
	copy.cape = cape
	copy.footwear = footwear
	copy.gloves = gloves
	copy.facial_hair = facial_hair
	copy.shoe_color = shoe_color
	copy.glove_color = glove_color
	copy.beard_color = beard_color
	copy.hat_color = hat_color
	copy.cape_color = cape_color
	return copy


func copy_face(source: CharacterParams) -> void:
	eye_color = source.eye_color
	for prop in FACE_STYLES:
		set(prop, source.get(prop))
	for prop in FACE_RANGES:
		set(prop, source.get(prop))


## Clamps every value into a sane range and coerces the enumerated fields.
func normalize() -> CharacterParams:
	for prop in FACE_STYLES:
		if not FACE_STYLES[prop].has(get(prop)):
			set(prop, FACE_STYLES[prop].keys()[0])
	for prop in FACE_RANGES:
		var limits: Vector2 = FACE_RANGES[prop]
		set(prop, clampf(get(prop), limits.x, limits.y))
	height = clampf(height, 1.45, 2.05)
	build = clampf(build, 0.0, 1.0)
	head_size = clampf(head_size, 0.82, 1.18)
	sleeve_length = clampf(sleeve_length, 0.0, 1.0)
	bottom_length = clampf(bottom_length, 0.0, 1.0)
	if not hair_style in HAIR_STYLES:
		hair_style = "short"
	# In version 1, the baseball cap took the glasses slot.
	if accessory == "cap":
		hat = "cap"
		hat_color = top_color
	if not hat in Wardrobe.HATS:
		hat = "none"
	if not outfit in Wardrobe.OUTFITS:
		outfit = "hoodie"
	if not cape in Wardrobe.CAPES:
		cape = "none"
	if footwear not in Wardrobe.FOOTWEAR:
		footwear = "sneakers"
	if gloves not in Wardrobe.GLOVES:
		gloves = "none"
	if facial_hair not in Wardrobe.FACIAL_HAIR:
		facial_hair = "none"
	if not accessory in ACCESSORIES:
		accessory = "none"
	return self


func to_dict() -> Dictionary:
	var data := {
		"version": 4,
		"footwear": footwear,
		"gloves": gloves,
		"facial_hair": facial_hair,
		"shoe_color": shoe_color.to_html(),
		"glove_color": glove_color.to_html(),
		"beard_color": beard_color.to_html(),
		"hat": hat,
		"cape": cape,
		"outfit": outfit,
		"hat_color": hat_color.to_html(),
		"cape_color": cape_color.to_html(),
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
	for prop in FACE_STYLES:
		data[prop] = get(prop)
	for prop in FACE_RANGES:
		data[prop] = get(prop)
	return data


## Rebuilds a parameter set from a dictionary produced by [method to_dict].
static func parse(data: Variant) -> CharacterParams:
	var params := CharacterParams.new()
	if typeof(data) != TYPE_DICTIONARY:
		return params
	var d: Dictionary = data
	for prop in FACE_STYLES:
		if d.get(prop) is String:
			params.set(prop, d[prop])
	for prop in FACE_RANGES:
		if d.get(prop) is float or d.get(prop) is int:
			params.set(prop, float(d[prop]))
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
	params.hat = str(d.get("hat", params.hat))
	params.outfit = str(d.get("outfit", params.outfit))
	params.cape = str(d.get("cape", params.cape))
	params.hat_color = Color.from_string(str(d.get("hat_color", "")), params.hat_color)
	params.cape_color = Color.from_string(str(d.get("cape_color", "")), params.cape_color)
	params.footwear = str(d.get("footwear", params.footwear))
	params.gloves = str(d.get("gloves", params.gloves))
	params.facial_hair = str(d.get("facial_hair", params.facial_hair))
	params.shoe_color = Color.from_string(str(d.get("shoe_color", "")), params.shoe_color)
	params.glove_color = Color.from_string(str(d.get("glove_color", "")), params.glove_color)
	params.beard_color = Color.from_string(str(d.get("beard_color", "")), params.hair_color)
	return params.normalize()
