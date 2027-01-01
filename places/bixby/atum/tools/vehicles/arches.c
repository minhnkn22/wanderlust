/* Minimum clearance between stationary triangles and a spinning tyre.
 * All units metres. Coordinates are relative to the steered hub, X is its axis.
 * Each row (a,b,h) bounds the tyre by a*x + b*hypot(y,z) <= h, with b >= 0.
 * The normals (a,b) have unit length. The most violated plane at a point
 * gives a lower bound on the distance to rubber, valid at every wheel angle.
 */
#include <math.h>

typedef struct { double x, y, z; } Point;
typedef struct { double a, b, h; } Plane;
typedef struct {
    int count;
    const Plane *planes;
    double left, right, top, bore, gap;
    Point at;
    int face, found;
} Test;

static inline double min3(double a, double b, double c) {
    double d = a < b ? a : b;
    return d < c ? d : c;
}

static inline Point middle(Point a, Point b) {
    return (Point){.5*(a.x+b.x), .5*(a.y+b.y), .5*(a.z+b.z)};
}

static void triangle(Test *t, Point p, Point q, Point r, int depth) {
    /* Each separating plane has its minimum at a vertex. Start with the end
     * caps and a tangent to the cylinder facing the centre of this face. */
    if (min3(p.x, q.x, r.x) >= t->right + t->gap ||
        min3(-p.x, -q.x, -r.x) >= -t->left + t->gap) return;
    double y = p.y+q.y+r.y, z = p.z+q.z+r.z, length = sqrt(y*y+z*z);
    if (length > 0) { y /= length; z /= length; }
    double a = y*p.y+z*p.z, b = y*q.y+z*q.z, c = y*r.y+z*r.z;
    if (min3(a,b,c) >= t->top + t->gap) return;
    /* A caliper can sit inside the rim. A triangle's largest distance
     * from the axis is attained at one of its corners. */
    double square = -min3(-p.y*p.y-p.z*p.z, -q.y*q.y-q.z*q.z, -r.y*r.y-r.z*r.z);
    double lower = t->bore-sqrt(square);
    if (lower >= t->gap) return;
    for (int i=0; i<t->count; i++) {
        Plane w = t->planes[i];
        double h = min3(w.a*p.x+w.b*a, w.a*q.x+w.b*b, w.a*r.x+w.b*c)-w.h;
        if (h >= t->gap) return;
        if (h > lower) lower = h;
    }
    /* Compare that lower bound with the value at a known point on the
     * triangle. If they disagree, refine. Never accept an uncertain gap. */
    Point centre = {(p.x+q.x+r.x)/3, (p.y+q.y+r.y)/3, (p.z+q.z+r.z)/3};
    double upper = t->bore-length/3;
    for (int i=0; i<t->count; i++) {
        Plane w = t->planes[i];
        double h = w.a*centre.x+w.b*length/3-w.h;
        if (h > upper) upper = h;
    }
    if (depth == 0 || upper-lower < .00015) {
        t->gap = lower;
        t->at = centre;
        t->found = t->face;
        return;
    }
    Point u = middle(p,q), v = middle(q,r), w = middle(r,p);
    triangle(t,p,u,w,depth-1);
    triangle(t,u,q,v,depth-1);
    triangle(t,w,v,r,depth-1);
    triangle(t,u,v,w,depth-1);
}

void probe(int count, const Plane *planes, double left, double right, double radius, double bore,
           int n, const Point *v, const int *faces, double *out) {
    Test t = {count, planes, left, right, radius, bore, out[0], {0,0,0}, 0, -1};
    for (int i=0; i<n; i++, faces+=3) {
        t.face = i;
        triangle(&t, v[faces[0]],v[faces[1]],v[faces[2]],12);
    }
    out[0] = t.gap; out[1] = t.found;
    out[2] = t.at.x; out[3] = t.at.y; out[4] = t.at.z;
}
