/* Ambient occlusion for occlude_cpu.py. One tree per scene, one scene at a
   time. Trace cosine-weighted directions until a triangle blocks the ray
   or the sampling distance is exceeded. */
#include <math.h>
#include <stdlib.h>

typedef struct {
    float lo[3], hi[3];
    int a, n;  /* n > 0: leaf of n triangles from a. Otherwise: children a, a+1. */
} Box;

static const float *T;
static int *I;
static Box *B;
static int used;

static void grow(Box *b, const float *t) {
    for (int k = 0; k < 9; k++) {
        int d = k % 3;
        if (t[k] < b->lo[d]) b->lo[d] = t[k];
        if (t[k] > b->hi[d]) b->hi[d] = t[k];
    }
}

/* Three times the centroid along one axis. */
static float mid(int t, int d) {
    const float *p = T + t * 9;
    return p[d] + p[d + 3] + p[d + 6];
}

static void build(int at, int a, int n, int depth) {
    Box *b = B + at;
    for (int d = 0; d < 3; d++) {
        b->lo[d] = 1e9f;
        b->hi[d] = -1e9f;
    }
    for (int i = a; i < a + n; i++) grow(b, T + I[i] * 9);
    /* Leave room for siblings on the traversal stack even for skewed geometry. */
    if (n <= 4 || depth >= 62) {
        b->a = a;
        b->n = n;
        return;
    }

    /* Split at the midpoint of the longest span of triangle centres. */
    float lo[3] = {1e9f, 1e9f, 1e9f}, hi[3] = {-1e9f, -1e9f, -1e9f};
    for (int i = a; i < a + n; i++) {
        for (int d = 0; d < 3; d++) {
            float m = mid(I[i], d);
            if (m < lo[d]) lo[d] = m;
            if (m > hi[d]) hi[d] = m;
        }
    }
    int d = 0;
    if (hi[1] - lo[1] > hi[d] - lo[d]) d = 1;
    if (hi[2] - lo[2] > hi[d] - lo[d]) d = 2;
    float c = (lo[d] + hi[d]) / 2;
    int i = a, j = a + n - 1;
    while (i <= j) {
        if (mid(I[i], d) < c) {
            i++;
        } else {
            int q = I[i];
            I[i] = I[j];
            I[j--] = q;
        }
    }
    int l = i - a;
    if (l == 0 || l == n) l = n / 2;
    int kid = used;
    used += 2;
    b->a = kid;
    b->n = 0;
    build(kid, a, l, depth + 1);
    build(kid + 1, a + l, n - l, depth + 1);
}

static int blocked(const float *o, const float *d, float reach) {
    float v[3];
    for (int k = 0; k < 3; k++) v[k] = 1.f / (fabsf(d[k]) < 1e-9f ? 1e-9f : d[k]);
    int stack[64], top = 0;
    stack[top++] = 0;
    while (top) {
        /* Clip the segment to each axis of this box. */
        Box *b = B + stack[--top];
        float a = 0, z = reach;
        for (int k = 0; k < 3; k++) {
            float p = (b->lo[k] - o[k]) * v[k], q = (b->hi[k] - o[k]) * v[k];
            if (p > q) {
                float t = p;
                p = q;
                q = t;
            }
            if (p > a) a = p;
            if (q < z) z = q;
        }
        if (a > z) continue;
        if (!b->n) {
            stack[top++] = b->a;
            stack[top++] = b->a + 1;
            continue;
        }
        /* Test both sides of each triangle in this leaf. */
        for (int i = b->a; i < b->a + b->n; i++) {
            const float *t = T + I[i] * 9;
            float e[3], f[3], s[3];
            for (int k = 0; k < 3; k++) {
                e[k] = t[k + 3] - t[k];
                f[k] = t[k + 6] - t[k];
                s[k] = o[k] - t[k];
            }
            float p[3] = {d[1] * f[2] - d[2] * f[1],
                          d[2] * f[0] - d[0] * f[2],
                          d[0] * f[1] - d[1] * f[0]};
            float det = e[0] * p[0] + e[1] * p[1] + e[2] * p[2];
            if (fabsf(det) < 1e-14f) continue;
            float u = (s[0] * p[0] + s[1] * p[1] + s[2] * p[2]) / det;
            if (u < 0 || u > 1) continue;
            float q[3] = {s[1] * e[2] - s[2] * e[1],
                          s[2] * e[0] - s[0] * e[2],
                          s[0] * e[1] - s[1] * e[0]};
            float w = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) / det;
            if (w < 0 || u + w > 1) continue;
            float g = (f[0] * q[0] + f[1] * q[1] + f[2] * q[2]) / det;
            if (g > 0 && g < reach) return 1;
        }
    }
    return 0;
}

int begin_scene(const float *tri, int nt) {
    T = tri;
    I = malloc(nt * sizeof(int));
    B = malloc(2 * (size_t)nt * sizeof(Box));
    if (!I || !B) {
        free(I);
        free(B);
        return 0;
    }
    for (int i = 0; i < nt; i++) I[i] = i;
    used = 1;
    build(0, 0, nt, 0);
    return 1;
}

void end_scene(void) {
    free(I);
    free(B);
}

void shade(const float *v, const float *n, int nv, int rays, float reach, float *out) {
    for (int i = 0; i < nv; i++) {
        /* Move the origin 40 micrometres off the surface. A larger
           offset can jump through the other side of a thin lining. */
        const float *m = n + i * 3;
        float a[3] = {fabsf(m[0]) < .8f, fabsf(m[0]) >= .8f, 0};
        float x[3] = {a[1] * m[2] - a[2] * m[1],
                      a[2] * m[0] - a[0] * m[2],
                      a[0] * m[1] - a[1] * m[0]};
        float l = 1.f / sqrtf(x[0] * x[0] + x[1] * x[1] + x[2] * x[2] + 1e-12f);
        for (int k = 0; k < 3; k++) x[k] *= l;
        float y[3] = {m[1] * x[2] - m[2] * x[1],
                      m[2] * x[0] - m[0] * x[2],
                      m[0] * x[1] - m[1] * x[0]}, o[3];
        for (int k = 0; k < 3; k++) o[k] = v[i * 3 + k] + m[k] * 4e-5f;

        /* Golden-angle disc with a repeatable rotation at each vertex. */
        int open = 0;
        unsigned h = (unsigned)i * 2654435761u;
        float turn = (h >> 8) / 16777216.f;
        for (int r = 0; r < rays; r++) {
            float s = (r + .5f) / rays, q = sqrtf(s);
            float t = 6.2831853f * (r * .61803399f + turn);
            float c = q * cosf(t), e = q * sinf(t), g = sqrtf(1 - s), d[3];
            for (int k = 0; k < 3; k++) d[k] = x[k] * c + y[k] * e + m[k] * g;
            open += !blocked(o, d, reach);
        }
        out[i] = (float)open / rays;
    }
}
