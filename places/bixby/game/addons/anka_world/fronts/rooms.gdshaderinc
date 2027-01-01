#define ANKA_ROOMS
// Whole rooms, 4.8 by 2.4 m, drawn by recipes/goods/rooms.py: for each kind its back wall with a counter, and two rows of what stands before that with nothing round it. Then what is over 2.4 m, and what
// hangs from the ceiling, two in a picture: alpha 1 shines. x: how many kinds, 0 for none, y: the first picture of those over 2.4 m, z: the first of those that hang.
uniform sampler2DArray anka_front_rooms : source_color, filter_linear_mipmap, repeat_disable;
uniform ivec3 anka_front_rooms_at = ivec3(0);
// Finer pictures of the two rows with people in them, twice as many pixels a metre, that a place brings itself: fronts.gd, guests. How many kinds of room have them.
uniform sampler2DArray anka_front_guests : source_color, filter_linear_mipmap, repeat_disable;
uniform int anka_front_guests_kinds = 0;
// For each trade: which kind of room it is, below zero for shelves, and what is over its head: the picture over 2.4 m, and four times that of what hangs.
uniform int anka_front_scene[16];
uniform int anka_front_upper[16];
