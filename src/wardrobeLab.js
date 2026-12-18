// Fixed views of the fitted hair, garments and shoes on street figures.
// ?lab=wardrobe&set=outfits|hair|pieces&shot=full|feet|head|back|torso|legs&stride=1&yaw=30
// Add &wear=off for the same view with the figure's generated clothes.
import * as T from "three";
import { walker } from "./walker";
import { wear, undress, outfits, garments, fitted } from "./garb";
import { hairStyles } from "./identity";

export function wardrobeLab() {
  const q = new URLSearchParams(location.search);
  const set = q.get("set") ?? "outfits",
    shot = q.get("shot") ?? "full",
    stride = +(q.get("stride") ?? 0);
  document.body.innerHTML =
    '<canvas id="wardrobe" style="position:fixed;inset:0;width:100%;height:100%"></canvas>';
  const canvas = document.getElementById("wardrobe");
  const renderer = new T.WebGLRenderer({ canvas, antialias: true });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.shadowMap.enabled = true;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  const scene = new T.Scene();
  scene.background = new T.Color(0x9fb3c2);
  const camera = new T.PerspectiveCamera(24, 1, 0.05, 60);
  scene.add(new T.HemisphereLight(0xeaf4ff, 0xcbb9a4, 1.7));
  const key = new T.DirectionalLight(0xfff0dd, 2.8);
  key.position.set(-3, 5, 4);
  key.castShadow = true;
  Object.assign(key.shadow.camera, {
    left: -5,
    right: 5,
    top: 3,
    bottom: -1,
    near: 0.1,
    far: 15,
  });
  key.shadow.mapSize.set(2048, 2048);
  key.shadow.normalBias = 0.005;
  scene.add(key);
  const floor = new T.Mesh(
    new T.PlaneGeometry(40, 40),
    new T.MeshStandardMaterial({ color: 0x8d949a }),
  );
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  scene.add(floor);

  const tones = [
    0xe7e2d6, 0xd9b45a, 0xa9483a, 0x35506b, 0x4f6b52, 0xc9785a, 0x8a6f9c,
    0xf1ede4, 0xb9c4cf, 0x6d6352, 0xe1cab6,
  ];
  const shirts = [
    0xe7e2d6, 0x35506b, 0xa9483a, 0x4f6b52, 0xd9b45a, 0x2c2f38, 0x8a6f9c,
    0xc9785a,
  ];
  const dyes = [0x304154, 0x23262d, 0x6d6352, 0x3f4a3c, 0x54657c];
  const skins = [0xaf7352, 0x764735, 0xe4aa8c, 0xc58c69];
  const single = Object.values(garments).map((g) => ({ [g.slot]: g.id }));
  const looks =
    set === "hair"
      ? Array.from({ length: hairStyles }, () => ({
          top: "tee",
          bottom: "jeans",
          shoes: "sneakers",
        }))
      : set === "pieces"
        ? single
        : outfits.map(([top, bottom, shoes]) => ({ top, bottom, shoes }));
  const gap = set === "hair" && shot === "head" ? 0.34 : 0.72;
  const rigs = looks.map((look, i) => {
    const rig = walker(tones[i % tones.length]);
    undress(rig.skin);
    wear(rig.skin, {
      ...look,
      skin: skins[(tones[i % tones.length] % 251) % 4],
      shirt: shirts[i % shirts.length],
      dye: dyes[i % dyes.length],
    });
    const head = rig.bones.Head.getObjectByName("Driver");
    if (set === "hair") {
      if (fitted)
        head.userData.cut(
          i,
          [0x35251d, 0x17120f, 0x5a3b26, 0x8a6a45, 0xb9975f][i % 5],
        );
      else head.userData.cut(i % 3);
    }
    rig.root.position.x = (i - (looks.length - 1) / 2) * gap;
    rig.root.rotation.y =
      (+(q.get("yaw") ?? 0) * Math.PI) / 180 + (shot === "back" ? Math.PI : 0);
    scene.add(rig.root);
    return rig;
  });
  const width = (looks.length - 1) * gap;
  const frame = {
    full: [0.92, 2.2],
    back: [0.92, 2.2],
    feet: [0.16, 0.62],
    head: [1.6, 0.5],
    torso: [1.15, 1.0],
    legs: [0.5, 1.2],
  }[shot];
  function draw(t) {
    for (const rig of rigs) rig.pose(t, stride ? 0.9 : 1.55, stride ? 1 : 0);
    const aspect = innerWidth / innerHeight;
    renderer.setSize(innerWidth, innerHeight, false);
    camera.aspect = aspect;
    const tall = frame[1] / 2 / Math.tan((camera.fov * Math.PI) / 360);
    const wide =
      (width + 0.9) / 2 / Math.tan((camera.fov * Math.PI) / 360) / aspect;
    camera.position.set(
      0,
      frame[0] + (shot === "feet" ? 0.25 : 0),
      Math.max(tall, wide),
    );
    camera.lookAt(0, frame[0], 0);
    camera.updateProjectionMatrix();
    renderer.render(scene, camera);
  }
  let frames = 0;
  renderer.setAnimationLoop(() => {
    draw(1.2);
    if (++frames > 20) document.documentElement.dataset.ready = "1";
  });
}
