class_name ChakraLiquidProfile
extends Resource
## Presentation only: refill catches up at a bounded speed; spending snaps immediately.
@export_range(0.05, 10.0, 0.05) var refill_per_second: float = 0.6
@export_range(0.0, 0.05, 0.001) var wave_amplitude: float = 0.012
@export_range(0.0, 8.0, 0.1) var wave_speed: float = 2.0
@export_range(0.0, 0.2, 0.005) var ring_width: float = 0.045
