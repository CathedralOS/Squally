# Asset tools

Run these commands from the repository root on Windows. The game reads the original files directly. These tools are optional.

## Strings

```sh
omega build Source/tools/strings/build.omg
Source/tools/strings/build/omega-program.exe
```

Generates the legacy C++ `Strings.h` and `Strings.cpp` in `Source/tools/strings/build/generated` from the JSON files and templates in `Data/Strings`.

## Particle textures

```sh
omega build Source/tools/particles/build.omg
Source/tools/particles/build/omega-program.exe to-png Resources/Public/Particles
```

Use `to-tiff` for the reverse conversion. The converter rewrites matching particle plists in place, including subdirectories.

## Audio

```sh
omega build Source/tools/audio/build.omg
Source/tools/audio/build/omega-program.exe .mp3 Resources/Private
```

Use `.wav` for WAV sources. Install FFmpeg with the libvorbis encoder and put `ffmpeg.exe` on PATH. The converter searches subdirectories and writes an Ogg Vorbis file beside each input. Successful conversions replace existing files with the same stem and the `.ogg` extension.
