## Made by tools/pack_telegraph.cjs. w, h: one packed cell. pad: the clear gutter round it. across: cells in a row.
## light: name_light.webp lies beside it for the cartoon light.
const LIST := {
	"circle": {"w": 384, "h": 384, "pad": 4, "across": 6, "frames": 18, "light": false},
	"fan": {"w": 666, "h": 384, "pad": 4, "across": 6, "frames": 18, "light": false},
	"lane": {"w": 128, "h": 256, "pad": 2, "across": 14, "frames": 14, "light": false},
	"lane_start": {"w": 128, "h": 128, "pad": 2, "across": 14, "frames": 14, "light": false},
	"lane_end": {"w": 128, "h": 96, "pad": 2, "across": 14, "frames": 14, "light": false},
	"slam": {"w": 320, "h": 320, "pad": 4, "across": 5, "frames": 20, "light": true},
	"ring": {"w": 384, "h": 384, "pad": 4, "across": 6, "frames": 12, "light": true},
	"link": {"w": 64, "h": 64, "pad": 2, "across": 8, "frames": 8, "light": true},
}
