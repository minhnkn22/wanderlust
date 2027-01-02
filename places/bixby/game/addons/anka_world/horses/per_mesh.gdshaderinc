#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// WebGL 2 holds instance shader parameters for 256 meshes. There each wears its own material.
#define PER_MESH uniform
#else
#define PER_MESH instance uniform
#endif
