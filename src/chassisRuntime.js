import moduleURL from '../node_modules/@dimforge/rapier3d-compat/dist/rapier.mjs?url'
import { chassis } from './chassis.js'

// Lazy, local and optional. Never hold up steering, the first frame or the
// low-cost fallback for a WASM fetch, compile or instantiation.
export function playerChassis(models, cars) {
  const mounts = cars.map(({ wheels }) =>
    wheels.map(({ position, userData }) => ({
      x: position.x,
      z: position.z,
      radius: userData.radius ?? position.y,
    })),
  )
  let R,
    loading,
    rig,
    active,
    failed = false
  const reset = () => {
    rig?.dispose()
    rig = undefined
    active = undefined
  }
  function fallback(e) {
    failed = true
    console.warn('Using lightweight suspension', e)
    reset()
  }
  function solve(index, dt, forward, left, surface, impacts, light) {
    if (light || failed || typeof WebAssembly === 'undefined') {
      if (rig) reset()
      return null
    }
    if (!R) {
      loading ??= import(/* @vite-ignore */ moduleURL)
        .then(async (module) => {
          await module.default.init()
          R = module.default
        })
        .catch(fallback)
      return null
    }
    try {
      if (active !== index) {
        reset()
        rig = chassis(R, models[index], mounts[index])
        active = index
      }
      const state = rig.update(dt, forward, left, surface.patches, impacts)
      if (!Number.isFinite(state.height + state.pitch + state.bank))
        throw Error('Invalid chassis pose')
      return state
    } catch (e) {
      fallback(e)
      return null
    }
  }
  return {
    solve,
    reset,
    get active() {
      return active
    },
  }
}
