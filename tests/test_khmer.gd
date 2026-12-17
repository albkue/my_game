extends Node
## Khmer text check, before any Khmer translation work: the text server can shape Khmer, a Khmer
## font is available, and shaped Khmer text has no missing glyphs (no empty boxes).
## Uses the Khmer font that ships with Windows ("Khmer UI") through SystemFont, so nothing is
## bundled yet. Before release, bundle an open-licence font (for example Noto Sans Khmer).
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_khmer.tscn

## "Khmer" and "The water in the baray is very low": consonant clusters (coeng), vowel signs and
## a final sign, the parts of Khmer that need real shaping.
const SAMPLES: Array[String] = ["ខ្មែរ", "ទឹកនៅបារាយណ៍ទាបណាស់"]

var _failed := false


func _ready() -> void:
	var server := TextServerManager.get_primary_interface()
	_check(server.has_feature(TextServer.FEATURE_SHAPING), "the text server shapes complex scripts (%s)" % server.get_name())

	var khmer := SystemFont.new()
	khmer.font_names = PackedStringArray(["Khmer UI", "DaunPenh", "Leelawadee UI"])
	for text in SAMPLES:
		var covered := true
		for i in text.length():
			covered = covered and khmer.has_char(text.unicode_at(i))
		_check(covered, "the Khmer font has every character of \"%s\"" % text)
		_check(_missing_glyphs(text, khmer) == 0, "\"%s\" shapes with no missing glyphs" % text)

	# Control: a font without Khmer and without system fallback must show missing glyphs, or the
	# check above would pass for any font.
	var latin := SystemFont.new()
	latin.font_names = PackedStringArray(["Arial"])
	latin.allow_system_fallback = false
	_check(_missing_glyphs(SAMPLES[0], latin) > 0, "control: a font without Khmer shows missing glyphs")

	# The game's own UI font falls back to a system font for scripts it lacks, as Godot does by
	# default: Khmer dialogue would render today, even before a Khmer font is bundled.
	var ui_font: Font = ThemeDB.fallback_font
	_check(_missing_glyphs(SAMPLES[1], ui_font) == 0, "the default UI font renders Khmer through system fallback")
	get_tree().quit(1 if _failed else 0)


## Number of glyphs no font could supply after shaping `text` with `font`. Godot marks them with an
## empty font RID and draws them as boxes with the character's hex code.
func _missing_glyphs(text: String, font: Font) -> int:
	var line := TextLine.new()
	line.add_string(text, font, 24)
	var missing := 0
	for glyph: Dictionary in TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid()):
		var font_rid: RID = glyph["font_rid"]
		if not font_rid.is_valid():
			missing += 1
	return missing


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
