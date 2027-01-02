#define ANKA_ROOMS
// Whole rooms, 4.8 by 2.4 m, drawn by recipes/goods/rooms.py: for each kind its back wall with a counter, and two rows of what stands before that with nothing round it. Then what is over 2.4 m, and what
// hangs from the ceiling, two in a picture: alpha 1 shines. x: how many kinds, 0 for none, y: the first picture of those over 2.4 m, z: the first of those that hang.
uniform sampler2DArray anka_front_rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform ivec3 anka_front_rooms_at = ivec3(0);
// Finer pictures of the two rows with people in them, twice as many pixels a metre, that a place brings itself: fronts.gd, guests. How many kinds of room have them.
uniform sampler2DArray anka_front_guests : source_color, filter_linear_mipmap, repeat_disable;
uniform int anka_front_guests_kinds = 0;
// Each kind of room has so many companies of guests, and who stands behind the counter lies in this layer, -1 for none: six beside each other and two rows, each 0.8 by 1.2 m.
uniform int anka_front_guests_sets = 1;
uniform int anka_front_guests_counter = -1;
// For each kind of room: where in its back wall that one stands, and the first of them and how many there are.
uniform vec4 anka_front_counters[4];
#ifdef ANKA_LIVING_GUESTS
// Data-driven head coordinates for animated shop guests: (u, v, facing_street >= 0, or -1 for absent).
// Four head slots per guest layer, up to 16 layers (64 entries), supplied beside the guest pictures via Fronts.guests()/guest_heads().
uniform vec3 anka_front_guest_heads[64];
uniform int anka_front_guest_head_rows = 0;
uniform vec3 anka_front_counter_head = vec3(0.54, 0.52, 1.0);
#endif
// For each trade: which kind of room it is, below zero for shelves, and what is over its head: the picture over 2.4 m, and four times that of what hangs.
uniform int anka_front_scene[16];
uniform int anka_front_upper[16];
