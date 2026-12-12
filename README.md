# Squally

An Omega port of Squally. The C++ game is the reference for gameplay.
The engine follows the Rust port's arena and handle design.

## Workspace

- `squally-engine` stores nodes by stable handle. Slot zero is null.
  Insertion accepts an existing parent or null and returns null on failure.
  Move spans in draw order to change layers without moving nodes.
- `squally-tests` exercises the engine in a headless application.
  A failed expectation traps. The game itself is not runnable yet.

## Build and test

Use a development build of Omega with workspace support. Tested on Windows
x86-64 with a local development compiler from checkout `8926c0b1bb671`.
The installed alpha.3 release predates this build syntax.

```powershell
omega --check build.omg
omega run squally-tests/build.omg
omega squally-tests/build.omg
./squally-tests/build/omega-program.exe
```

The initial arena holds 4,095 live nodes. It uses fixed inline storage until
the engine has a page allocator. World positions sum local translations for
up to 256 ancestors including the node itself. Per-node rotation and scale are pending.

## Software rendering

Use `sprites.upload` with straight RGBA bytes, a sprite arena and a writable
pixel pool. Keep that pool with its arena for the scene lifetime. Handles
start at one. Failed uploads return zero and leave the arena unchanged.

Set a node's sprite handle and opacity (255 for full strength). Both render
paths write to a caller-supplied row-major `0x00RRGGBB` buffer. They preserve
pixels behind transparent areas and support horizontal and vertical flips.

- `renderer.blit` takes top-left pixel coordinates with positive Y down.
- `renderer.render` takes an active camera. World coordinates use positive Y
  up. Each sprite is centered on its node's accumulated world position.
  A null camera node places the eye at the world origin. Parent translations
  also apply to the camera. Set `render_at_camera` on HUD nodes to position
  them relative to the screen center at 1:1 scale, independent of the eye.

`camera.orthographic` applies uniform zoom. `camera.perspective` defaults to
a vertical field of view of 60 degrees. Its scale is the camera zoom at
the eye's Z plane and falls to half that value one focal length behind it.
The renderer clips to the viewport and samples scaled sprites with nearest
neighbors. It snaps unit-scale sprites as a whole to preserve every texel.

Tests inspect in-memory pixels. Asset decoding and window presentation
remain to be implemented.
