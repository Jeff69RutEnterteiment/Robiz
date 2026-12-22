# Robiz player assets

This folder contains a procedural Three.js player starter.

## Files
- `player.js` — low-poly character model, materials, and four animation clips: idle, walk, run, jump.
- `textures/` — reserved for optional texture maps.
- `animations/` — reserved for separately exported animation files.
- `materials/` — reserved for material definitions.

## Use
```js
import * as THREE from "three";
import { createRobizPlayer } from "./assets/player.js";

const player = createRobizPlayer(THREE);
scene.add(player);

const mixer = player.userData.createMixer();
let activeAction;
function play(name) {
  if (activeAction) activeAction.fadeOut(0.12);
  activeAction = mixer.clipAction(player.userData.animations[name]);
  activeAction.reset().fadeIn(0.12).play();
}
play("idle");

// In the render loop:
mixer.update(deltaSeconds);
```

This is a procedural Three.js model, not yet an exported binary `.glb`. The animation clips are authored in Three.js. A GLB export can be added after the project confirms the desired character appearance and rig compatibility.
