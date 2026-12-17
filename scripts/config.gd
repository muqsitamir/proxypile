@tool
class_name PPConfig
extends RefCounted
## All study constants live here so they can be changed in one place.

const BUILD_VERSION := "0.17.0"

# --- Acceptance zone (step ends when the brick proxy is released inside it) ---
const ACCEPT_POS_MM := 20.0
const ACCEPT_ANGLE_DEG := 20.0
const NEXT_STEP_DELAY_S := 0.5
## Long enough to see the finished model before the next trial is prepared.
const FINAL_BUILD_DELAY_S := 2.5
## Tolerances (mm and deg) the experimenter menu cycles through for piloting.
const TOLERANCE_STEPS := [20.0, 30.0, 40.0]

# --- Scale: 3x toy scale, metres ---
const STUD_PITCH := 0.024
const BRICK_HEIGHT := 0.0288
const STUD_DIAMETER := 0.0144
const STUD_HEIGHT := 0.0051
const PLATE_HEIGHT := 0.0096 # baseplate / roof plate thickness (1/3 brick)
const BASEPLATE_STUDS := 16

# --- Layout (seat at the world origin, participant faces -Z) ---
const ROOM_SIZE := 20.0
const ROOM_CENTER := Vector3(0.0, 0.0, -1.5)
const ROOM_HEIGHT := 4.2
const TABLE_DISTANCE := 3.0
const TABLE_TOP := 0.75
const TABLE_SIZE := Vector2(1.0, 0.7)
const SHELF_DISTANCE := 5.0
const SHELF_ANGLE_DEG := 20.0 # to the right of straight ahead, clear of the table and status panel
const SHELF_LEVELS := [0.45, 0.8, 1.15] # top surface height of each board
const SHELF_SIZE := Vector3(1.0, 1.35, 0.35)
const SHELF_SPACING := 0.22 # between brick centres on one board

# --- Proxies ---
const PROXY_SCALE := 0.6
## Where the baseplate proxy sits relative to the grip that holds it, like a tray held by its
## near edge: x = toward the other hand, y = up, z = forward (horizontal, along the controller),
## all in metres, measured to the centre of the baseplate. The proxy is 0.6 x 0.384 = 0.23 m
## deep, so z = 0.155 puts its near edge about 4 cm beyond the grip.
const BASEPLATE_HOLD_OFFSET := Vector3(0.08, 0.0, 0.155)
## Brick proxies appear this far ahead of the grip (to the brick's centre), not inside the controller.
const BRICK_HOLD_OFFSET := 0.06
const PROXY_ALPHA := 0.7
const PROXY_FADE_S := 0.15
const PROXY_FLY_S := 0.2
const TOUCH_GRAB_RADIUS := 0.06
## Centre-to-ray allowance, about 0.84 degrees at the 5 m shelf.
const SHELF_ASSIST_RADIUS_M := SHELF_SPACING / 3.0
const ANCHOR_CONE_DEG := 3.0
const RAY_LENGTH := 14.0

# --- Hand tracking ---
const PINCH_PRESS := 0.02
const PINCH_RELEASE := 0.03
const PINCH_CONFIRM_S := 1.0
## Controller select/grab button: the index-finger trigger (analog, with hysteresis).
const TRIGGER_PRESS := 0.6
const TRIGGER_RELEASE := 0.4
const MENU_HOLD_S := 2.0

# --- Logging ---
const POSE_RATE_HZ := 30.0

# --- Colours. Halo colours are reserved: no brick uses yellow, red, blue or cyan. ---
const HALO_ANCHOR := Color(1.0, 0.85, 0.0)   # yellow, baseplate
const HALO_TARGET := Color(1.0, 0.1, 0.1)    # red, target brick
const HALO_IN_ZONE := Color(0.15, 0.35, 1.0) # blue, inside the acceptance zone
const HALO_PARKED := Color(0.0, 0.95, 0.95)  # cyan, released permanent proxy
const HALO_HOVER := Color(1.0, 1.0, 1.0)
const HALO_PROXY := Color(0.8, 0.8, 0.8)     # proxy of a non-task object

const BRICK_COLORS := {
	"green": Color(0.16, 0.55, 0.24),
	"orange": Color(0.95, 0.5, 0.12),
	"purple": Color(0.5, 0.25, 0.65),
	"white": Color(0.92, 0.92, 0.9),
	"charcoal": Color(0.22, 0.22, 0.24),
	"tan": Color(0.78, 0.66, 0.45),
}

## Top views, one row per local Z coordinate and one character per stud.
## These outlines drive the brick meshes, build guides and layout dimensions.
const BRICK_SHAPES := {
	"1x1": ["#"],
	"1x2": ["#", "#"],
	"1x3": ["#", "#", "#"],
	"1x4": ["#", "#", "#", "#"],
	"2x2": ["##", "##"],
	"2x3": ["##", "##", "##"],
	"2x4": ["##", "##", "##", "##"],
	"T": ["#.", "##", "#."],
	"L": ["#.", "#.", "#.", "##"],
	"Corner": ["#.", "##"],
	"Z": [".#", "##", "#."],
	"U": ["##", "#.", "#.", "##"],
}


static func shape_size(shape: String) -> Vector2i:
	var rows: Array = BRICK_SHAPES[shape]
	return Vector2i(rows[0].length(), rows.size())


## One supply piece per outline, in shelf order.
const SHELF_BRICKS := [
	{"id": "B01", "shape": "2x4", "color": "green"},
	{"id": "B02", "shape": "2x3", "color": "green"},
	{"id": "B03", "shape": "1x4", "color": "orange"},
	{"id": "B04", "shape": "1x2", "color": "orange"},
	{"id": "B05", "shape": "2x2", "color": "purple"},
	{"id": "B06", "shape": "T", "color": "purple"},
	{"id": "B07", "shape": "1x3", "color": "white"},
	{"id": "B08", "shape": "L", "color": "white"},
	{"id": "B09", "shape": "Corner", "color": "charcoal"},
	{"id": "B10", "shape": "1x1", "color": "charcoal"},
	{"id": "B11", "shape": "Z", "color": "tan"},
	{"id": "B12", "shape": "U", "color": "tan"},
]

## Participant order groups. P01=A, P02=B, P03=C, P04=D, then repeating.
const GROUP_ORDERS := {
	"A": [["T", "Low"], ["T", "High"], ["P", "High"], ["P", "Low"]],
	"B": [["T", "High"], ["T", "Low"], ["P", "Low"], ["P", "High"]],
	"C": [["P", "Low"], ["P", "High"], ["T", "High"], ["T", "Low"]],
	"D": [["P", "High"], ["P", "Low"], ["T", "Low"], ["T", "High"]],
}

const TECHNIQUE_NAMES := {"T": "Temporary proxies", "P": "Permanent proxies"}


static func group_for(participant: int) -> String:
	return ["A", "B", "C", "D"][(maxi(participant, 1) - 1) % 4]


static func participant_label(participant: int) -> String:
	return "P%02d" % participant


static func seat_to_shelf_dir() -> Vector3:
	var a := deg_to_rad(SHELF_ANGLE_DEG)
	return Vector3(sin(a), 0.0, -cos(a))


static func table_position() -> Vector3:
	return Vector3(0.0, TABLE_TOP, -TABLE_DISTANCE)


static func shelf_position() -> Vector3:
	return seat_to_shelf_dir() * SHELF_DISTANCE
