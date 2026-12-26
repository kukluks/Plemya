shader_type spatial;
render_mode cull_disabled;
// То же самое, но прозрачные места картинки вырезаются: перья, бахрома, сетка.
#define CUT
#include "solid.gdshaderinc"
