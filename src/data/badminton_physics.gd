class_name BadmintonPhysics
extends Resource

@export var gravity: float = 14.5
@export var shuttle_drag_x: float = 1.45        # Strong feather drag: shoots fast, then brakes & drops steep!
@export var shuttle_drag_y: float = 1.35        # Terminal fall velocity ~ -g/k = -10.7 m/s (super readable!)
@export var shuttle_radius: float = 0.14
@export var net_height: float = 1.55            # Regulation BWF 1.55m net!
@export var net_thickness: float = 0.12

@export var move_speed: float = 7.4
@export var sprint_mult: float = 1.32
@export var jump_velocity: float = 8.4
@export var player_gravity: float = 24.0

@export var stand_hit_reach_x: float = 1.75
@export var stand_hit_reach_y: float = 2.05
@export var air_hit_reach: float = 2.05
@export var hit_cooldown: float = 0.24
@export var hit_buffer_window: float = 0.18
@export var hitstop_smash: float = 0.048
