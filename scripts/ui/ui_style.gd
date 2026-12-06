extends RefCounted
## Compatibility accessor; visual defaults are authored in the shared Theme.
static func build() -> Theme:
	return preload("res://assets/ui/pastel_theme.tres")
