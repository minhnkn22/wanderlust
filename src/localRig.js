import { Matrix4, DetachedBindMode } from 'three'

// The root still follows the surveyed route. Convert poses into the rig's
// moving frame in double precision before uploading 32-bit skin matrices.
// All garments sharing this skeleton are in the same unscaled bind space.
export function localRig(mesh) {
  const skeleton = mesh.skeleton,
    inverse = new Matrix4(),
    relative = new Matrix4()
  mesh.bindMode = DetachedBindMode
  skeleton.update = function () {
    inverse.copy(mesh.matrixWorld).invert()
    for (let i = 0; i < this.bones.length; i++) {
      relative.multiplyMatrices(inverse, this.bones[i].matrixWorld)
      relative.multiply(this.boneInverses[i]).toArray(this.boneMatrices, i * 16)
    }
    if (this.boneTexture) this.boneTexture.needsUpdate = true
  }
}
