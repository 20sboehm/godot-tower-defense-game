extends Node

# Enemies
signal enemy_killed(enemy: GameC.EnemyType)

# Tower building
signal update_building_selection(tower: GameC.TowerType)

# Level/Wave management
signal wave_start
signal done_spawning
signal castle_destroyed

# Tower selection
signal click_tower(tower: Tower)

# Tower upgrade. `path` picks the path at a tower's branch point; -1 otherwise.
signal upgrade_tower(path: int)

# Tower sell
signal sell_tower
