const approaches = Object.values(
  import.meta.glob('./builder/districts/*.json', {
    eager: true,
    import: 'default',
  }),
).filter((d) => d.junction)
export function opening(s, r = 18) {
  return approaches.some((d) => Math.abs(d.station - s) < r)
}
