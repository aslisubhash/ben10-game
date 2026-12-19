class_name DevScenarios
extends RefCounted
## Development-only staging for screenshots and manual checks. Never used by
## normal play.

const FLAGS := {
	"start": ["prologue_done"],
	"bridge": ["prologue_done"],
	"cinder": ["prologue_done"],
	"latch": ["prologue_done", "power_off"],
	"escort": ["prologue_done", "power_off", "latch_open", "bus_braced"],
	"race": ["prologue_done", "power_off", "latch_open", "bus_braced", "escort_done", "passenger_safe_0", "passenger_safe_1", "passenger_safe_2"],
	"sentry": ["prologue_done", "power_off", "latch_open", "bus_braced", "escort_done", "passenger_safe_0", "passenger_safe_1", "passenger_safe_2", "north_road_open"],
	"wheel": ["prologue_done", "power_off"],
	"catalogue": ["prologue_done", "power_off"],
	"map": ["prologue_done", "power_off"],
	"team": ["prologue_done", "power_off", "latch_open", "bus_braced"],
}
const XP := {"latch": 100, "escort": 200, "race": 300, "sentry": 400, "wheel": 300, "catalogue": 300, "map": 100, "team": 500}


static func apply_flags(sc: String) -> void:
	for f in FLAGS.get(sc, []):
		GameState.flags[f] = true
	GameState.xp = int(XP.get(sc, 0))
	GameState.discovered_stops = ["rig_depot"]


static func stage(sc: String, main: Node) -> void:
	var w: GameWorld = main.world
	var p := w.player
	match sc:
		"bridge":
			p.teleport(Vector3(-3, 0, 30))
			p.pitch = -0.05
		"cinder":
			p.teleport(Vector3(-4, 0, 26))
			p.form_id = "cinder"
			p.rebuild_body()
			p.pitch = 0.18
		"latch":
			p.teleport(Vector3(-2, 0, 14))
			p.form_id = "cinder"
			p.rebuild_body()
			p.yaw = 0.5
			p.pitch = -0.25
		"escort":
			GameState.set_team("tess", "jax")
			w.apply_team()
			p.teleport(Vector3(-4.5, 0, 10.5))
			p.yaw = -0.6
			p.pitch = -0.05
		"race":
			p.teleport(Vector3(6, 0, 22))
			p.form_id = "velocis"
			p.rebuild_body()
		"sentry":
			p.teleport(Vector3(-14, 0, -88))
			p.form_id = "facet"
			p.rebuild_body()
			p.yaw = 0.2
			p.pitch = -0.1
		"wheel":
			p.teleport(Vector3(-4, 0, 30))
			main.wheel.show_wheel()
			main.wheel.cursor = Vector2(60, -150)
		"catalogue":
			main.catalogue.show_catalogue()
		"map":
			main.map.show_map()
		"team":
			main.team.show_menu()
