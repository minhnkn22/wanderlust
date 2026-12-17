import assert from 'node:assert/strict'
import * as T from 'three'
import { glassLighting } from '../src/cabinLight.js'

const geometry = new T.PlaneGeometry(1,1)
const pose = new T.Vector3(-.394,1.35,.28)
const near = (a,b)=>assert(a.distanceTo(b)<1e-7)

for (const heading of [0,1.56]) {
  const scene = new T.Scene()
  scene.userData.sun = new T.Vector3(0,1,.8).normalize()
  scene.userData.skyState = {day:1, sunset:0, cloud:.25, direct:.8}
  scene.environment = new T.CubeTexture()
  const root = new T.Group(), shell=new T.Group()
  root.position.set(-645600,0,-159070)
  root.rotation.y=heading
  scene.add(root)
  root.add(shell)
  const eye = new T.PerspectiveCamera()
  eye.position.copy(root.localToWorld(pose.clone()))
  const display = new T.Mesh(new T.PlaneGeometry(.35,.22), new T.MeshBasicMaterial())
  display.position.set(-.006,.96,-.72)
  display.rotation.y=.35
  const visor=new T.Group()
  visor.name='leftVisor'
  visor.position.set(-.48,1.64,-.65)
  const surface = new T.Mesh(geometry,new T.MeshStandardMaterial())
  const pane = new T.Mesh(geometry,new T.MeshBasicMaterial())
  pane.material.userData.cabinPane='front'
  shell.add(display, surface, pane,visor)
  const light = glassLighting(scene,root,[shell,new T.Group()],display)
  const shader = {uniforms:{},fragmentShader:T.ShaderLib.standard.fragmentShader}
  surface.material.onBeforeCompile(shader)
  assert(shader.fragmentShader.includes('directLight.color*=mix'))
  assert(shader.fragmentShader.includes('getPointLightInfo'))
  assert(pane.material.isShaderMaterial && pane.material.forceSinglePass)
  assert(pane.material.receiveShadow === undefined && pane.receiveShadow)
  const u=pane.material.uniforms
  assert.equal(u.outside.value,scene.environment)
  assert.equal(u.carInverse,shader.uniforms.carInverse)
  light({hour:15,aperture:.4})
  light.eye(eye)
  near(u.localEye.value,pose)
  near(u.leftVisor.value,visor.position)
  near(display.position.clone().applyMatrix4(u.panelFromCabin.value),new T.Vector3())
  near(u.carSun.value.clone().applyQuaternion(root.quaternion),scene.userData.sun)
  const bright=display.material.color.g
  scene.userData.skyState={day:0,sunset:1,direct:0,cloud:0}
  visor.rotation.x=.74
  light({hour:21,aperture:0})
  light.eye(eye)
  assert.equal(u.visorAngle.value.x,.74)
  assert.equal(u.sideOpen.value,0)
  assert.equal(u.lightCycle.value.z,0)
  assert(display.material.color.g<bright)
}
console.log('Cabin sun direction, visor, display and far-coordinate eye checks passed')
