// Runtime bindings between a serving and its lift gesture. Never serialized.
export const cups = new WeakMap()
export const liftedCup = (action) => action && cups.get(action)
