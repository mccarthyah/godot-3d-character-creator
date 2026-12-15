class_name Palettes
extends RefCounted
## Curated colour sets used by the randomizer and the swatch rows.
## Keeping them in one place makes it easy to keep the generated looks
## harmonious instead of producing clashing random colours.

const SKIN: Array[Color] = [
	Color(0.94, 0.82, 0.70),
	Color(0.87, 0.69, 0.55),
	Color(0.79, 0.58, 0.42),
	Color(0.70, 0.46, 0.32),
	Color(0.60, 0.36, 0.25),
	Color(0.47, 0.28, 0.20),
]

const HAIR: Array[Color] = [
	Color(0.09, 0.07, 0.05),
	Color(0.19, 0.13, 0.09),
	Color(0.36, 0.24, 0.15),
	Color(0.58, 0.36, 0.22),
	Color(0.84, 0.68, 0.44),
	Color(0.62, 0.60, 0.66),
	Color(0.20, 0.24, 0.42),
]

const EYES: Array[Color] = [
	Color(0.22, 0.34, 0.62),
	Color(0.26, 0.46, 0.36),
	Color(0.48, 0.34, 0.20),
	Color(0.18, 0.13, 0.10),
	Color(0.52, 0.30, 0.34),
	Color(0.30, 0.40, 0.58),
]

const TOPS: Array[Color] = [
	Color(0.32, 0.52, 0.92),
	Color(0.86, 0.42, 0.34),
	Color(0.44, 0.63, 0.46),
	Color(0.92, 0.78, 0.44),
	Color(0.62, 0.52, 0.74),
	Color(0.36, 0.39, 0.47),
	Color(0.90, 0.86, 0.82),
]

const BOTTOMS: Array[Color] = [
	Color(0.17, 0.19, 0.25),
	Color(0.28, 0.32, 0.42),
	Color(0.36, 0.28, 0.24),
	Color(0.22, 0.30, 0.31),
	Color(0.30, 0.26, 0.34),
]

## Coordinated top/bottom pairs used by the randomizer.
static var OUTFIT_PAIRS := [
	[Color(0.32, 0.52, 0.92), Color(0.17, 0.19, 0.25)],
	[Color(0.86, 0.42, 0.34), Color(0.28, 0.32, 0.42)],
	[Color(0.44, 0.63, 0.46), Color(0.22, 0.30, 0.31)],
	[Color(0.92, 0.78, 0.44), Color(0.36, 0.28, 0.24)],
	[Color(0.62, 0.52, 0.74), Color(0.30, 0.26, 0.34)],
	[Color(0.36, 0.39, 0.47), Color(0.17, 0.19, 0.25)],
	[Color(0.90, 0.86, 0.82), Color(0.28, 0.32, 0.42)],
	[Color(0.32, 0.52, 0.92), Color(0.22, 0.30, 0.31)],
]

const HAIR_STYLES := ["short", "bob", "long", "ponytail", "curly", "bald"]
