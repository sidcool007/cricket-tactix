class_name Brand
extends RefCounted
## Studio and product identity in one place (splash, credits, settings, docs read from here).

const STUDIO := "The Nerd Fox Games Studio"
const STUDIO_SHORT := "THE NERD FOX"
const GAME := "Cricket Tactix"
const TAGLINE := "THE CRICKET STRATEGY SIMULATION"
const COPYRIGHT := "© 2026 The Nerd Fox Games Studio. All rights reserved."
const APP_ID := "com.nerdfoxgames.crickettactix"

static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.2.0"))
