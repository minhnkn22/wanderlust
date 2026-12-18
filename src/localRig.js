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
    // An imported mesh may have a non-identity bind matrix.
    inverse.copy(mesh.matrixWorld).invert().premultiply(mesh.bindMatrix)
    for (let i = 0; i < this.bones.length; i++) {
      if (this.bones[i]) relative.multiplyMatrices(inverse, this.bones[i].matrixWorld)
      else relative.copy(inverse)
      relative.multiply(this.boneInverses[i]).toArray(this.boneMatrices, i * 16)
    }
    if (this.boneTexture) this.boneTexture.needsUpdate = true
  }
}

// SkeletonUtils clones own their bone textures, but share the template's
// materials and geometry. Only release the private GPU resources.
export function removeRig(model) {
  model.removeFromParent()
  model.traverse((o) => {
    if (o.isSkinnedMesh) o.skeleton.dispose()
  })
}
