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
up to 256 ancestors including the node itself. Rotation and scale are pending.
