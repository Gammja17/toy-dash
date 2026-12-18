## Made by tools/pack_extras.cjs. w, h: one cell in sheet texels (two per game pixel). pad: the clear gutter round it.
## ox, oy: the point drawn at the spot, in texels from the cell corner. fps: frames a second.
const LIST := {
	"crown_green": {"w": 64, "h": 64, "pad": 6, "frames": 1, "ox": 32, "oy": 32, "fps": 1},
	"crown_orange": {"w": 64, "h": 64, "pad": 6, "frames": 1, "ox": 32, "oy": 32, "fps": 1},
	"tin_lid": {"w": 56, "h": 56, "pad": 6, "frames": 8, "ox": 28, "oy": 28, "fps": 16},
	"track": {"w": 56, "h": 96, "pad": 6, "frames": 14, "ox": 28, "oy": 48, "fps": 24},
	"track_end": {"w": 56, "h": 32, "pad": 6, "frames": 14, "ox": 28, "oy": 16, "fps": 24},
	"ember": {"w": 68, "h": 68, "pad": 6, "frames": 14, "ox": 34, "oy": 34, "fps": 24},
	"card_stand": {"w": 48, "h": 72, "pad": 6, "frames": 22, "ox": 24, "oy": 61, "fps": 16},
	"spit_land": {"w": 80, "h": 80, "pad": 6, "frames": 10, "ox": 40, "oy": 40, "fps": 24},
	"spit_trail": {"w": 120, "h": 48, "pad": 6, "frames": 8, "ox": 120, "oy": 24, "fps": 24},
}
