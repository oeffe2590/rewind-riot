extends Resource

@export_range(0, 999999999, 1) var seed_value: int = 2590
@export_range(1, 4) var copy_count: int = 2
@export_range(0.25, 4.0, 0.25) var delay_seconds: float = 1.5
@export_range(40, 260, 1) var player_speed: float = 122.0
@export_range(0.5, 15.0, 0.5) var shots_per_second: float = 4.0
@export_range(1, 15) var damage: int = 1
@export_range(1, 30) var max_health: int = 6
@export_range(80, 650, 5) var projectile_speed: float = 325.0
@export_range(0.5, 5.0, 0.25) var enemy_density: float = 1.0
@export_range(0.5, 25.0, 0.5) var spawns_per_second: float = 3.0
@export_range(1, 30) var start_wave: int = 1
@export_range(0.25, 2.0, 0.25) var game_speed: float = 1.0
@export_range(16, 36, 1) var jinx_steal_radius: float = 23.0
