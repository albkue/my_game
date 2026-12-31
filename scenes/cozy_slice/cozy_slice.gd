extends Node3D

## Root bootstrapper for Phases 1-3 Cozy Slice (Before the Fire).

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var world: CozyWorldBuilder = $World
@onready var player: CozyPlayer = $Player
@onready var mood_mgr: CozyMoodManager = $MoodManager
@onready var ambience: CozyAmbience = $Ambience
@onready var activities: CozyActivities = $Activities
@onready var mystery: CozyMystery = $Mystery
@onready var hud: CozyHud = $Hud


func _ready() -> void:
	player.setup(world)
	player.washed_ashore.connect(ambience.play_splash.bind(0.9))
	ambience.setup_places(world.spout_pos)
	mood_mgr.setup(world_env, sun, world, ambience)
	activities.setup(world, player, ambience)
	mystery.setup(world, player, ambience, activities)
	hud.setup(player, world, mood_mgr, activities, mystery)
