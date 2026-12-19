export const quantile = (sorted, q) => sorted[Math.ceil(sorted.length * q) - 1]
export function statistics(frames) {
  if (frames.length < 2 || !frames.every((t) => Number.isFinite(t) && t > 0))
    throw Error('Insufficient frame callbacks')
  const sorted = frames.slice().sort((a, b) => a - b)
  const ms = sorted.reduce((a, b) => a + b, 0)
  return {
    frames: frames.length,
    ms,
    fps: (1000 * frames.length) / ms,
    p95: quantile(sorted, 0.95),
    p99: quantile(sorted, 0.99),
    worst: sorted.at(-1),
    over50: sorted.filter((t) => t > 50).length,
  }
}
export function validate(run, course) {
  if (
    run?.version !== 2 ||
    run.course !== course.hash ||
    !['Godot Web', 'Three.js', 'Forward+', 'Cinematic'].includes(run.engine) ||
    ![720, 1080, 1440].includes(run.height) ||
    run.width !== (run.height * 16) / 9 ||
    ![8, 24, 48].includes(run.extras) ||
    run.stages?.length !== course.stages.length
  )
    throw Error('Choose a complete report from this build')
  for (const [i, stage] of course.stages.entries()) {
    const item = run.stages[i]
    if (item.id !== stage.id || !Array.isArray(item.intervals))
      throw Error('Unexpected test route')
    const stats = statistics(item.intervals)
    if (stats.ms < course.seconds * 1000 - 1 || stats.frames < 12)
      throw Error('Incomplete or undersampled test')
    Object.assign(item, stats)
  }
  return run
}
