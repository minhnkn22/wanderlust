// Long boards span X. Local -Z is the forward direction at angle zero.
// Length includes both seats, while the parasol clears standing height.
export const picnicSize = { width: 2.24, length: 1.86 }
export function picnicSeats() {
  return [-0.72, 0.72].flatMap((z) =>
    [-0.56, 0.56].map((x) => ({ x, z, angle: z < 0 ? Math.PI : 0 })),
  )
}
