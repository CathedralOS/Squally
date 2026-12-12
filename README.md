# Squally

An Omega port of Squally. The C++ game is the reference for gameplay.
The engine follows the Rust port's arena and handle design.

## Workspace

- `squally-engine` stores nodes by stable handle. Slot zero is null.
  Insertion accepts an existing parent or null and returns null on failure.
  Move spans in draw order to change layers without moving nodes.
- `squally-tests` exercises the engine in a headless application.
  A failed expectation traps.
- squally is the Windows x86-64 application. It opens the title menu.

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

## Run the menus on Windows

From the repository root, build with the development compiler and prepare
the local assets. The packer defaults to the sibling C++ checkout. Pass
`-Resources` to select another checkout's `Resources/Private` directory.

```powershell
omega run --tests squally/build.omg
omega squally/build.omg
./tools/Prepare-Title.ps1
./tools/Test-Title.ps1
Start-Process ./squally/build/omega-program.exe -WorkingDirectory ./squally/build
```

The app reads `title.rgba` and `save-select.rgba` from its working directory. The packer uses
Windows System.Drawing to resize individual PNG layers and bake English
labels and icons into the button states. The generated packs stay in the
ignored build directory. No game artwork is included in this repository.

Omega loads the sprites into page-backed storage, draws a 960x540 frame
and presents it through the Windows GUI host. Click Story Mode or press
Enter or Space to open the save selector. Click Return, the red X, or press
Escape to return to the title. Exit or Escape on the title closes the game.

The selector shows three empty slots. Clicking one requests a zero-based
profile ID. Existing saves are untouched. Profile persistence, map loading,
other menu destinations, animation and audio are still pending.

The Omega menu tests check the slot IDs and hover sprites with a small
in-memory pack. The Windows smoke test checks startup errors, mismatched
clicks, and all three ways into and out of the selector.
