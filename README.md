Squally
=========
2D Platformer Game for Teaching Game Hacking.

Language: [Omega](https://github.com/CathedralOS/Omega)

Engine: [Squally Engine](Source/squally-engine) (software rendering)

Platform: Windows x86-64

[Steam Page](https://store.steampowered.com/app/770200/Squally/) / Discord: https://discord.gg/3maVXN5

This port is in development. Screenshots are from the [original game](https://github.com/Squalr/Squally).

![Squally Gameplay 1](https://i.imgur.com/M2KMSZ9.png) | ![Squally Gameplay 2](https://i.imgur.com/8jsCkX2.png)
------------ | -------------
![Squally Gameplay 3](https://i.imgur.com/1hvYk3K.png) | ![Squally Gameplay 4](https://i.imgur.com/bOSKa7p.png)
![Squally Gameplay 5](https://i.imgur.com/D9aIKSJ.png) | ![Squally Gameplay 6](https://i.imgur.com/iYUfJGq.png)
![Squally Gameplay 7](https://i.imgur.com/wGVSBFR.png) | ![Squally Gameplay 8](https://i.imgur.com/U7C2fXh.png)

Contributing
------------
To show support and help us finish development, [get the game on Steam](https://store.steampowered.com/app/770200/Squally/).

To help with development, check out the [open issues](https://github.com/CathedralOS/Squally/issues).

To edit maps, download [Tiled](https://www.mapeditor.org/). Maps are kept in [Resources/Public/Platformer/Maps](Resources/Public/Platformer/Maps).

Compiling Squally
------------
Use a development build of [Omega](https://github.com/CathedralOS/Omega) with workspace support.

```sh
git clone git@github.com:CathedralOS/Squally.git
cd Squally
```

Copy `Resources/Private` into the checkout as described below. If you already have a complete resource tree, you can set `SQUALLY_RESOURCES` to its `Resources` directory instead. The forest packer also needs `Data/Strings` alongside that directory.

Build the game, pack the menus and maps, then launch from the game’s build directory.

```sh
omega build Source/squally/build.omg
omega build Source/tools/menus/build.omg
./Source/tools/menus/build/omega-program.exe
omega build Source/tools/forest/build.omg
./Source/tools/forest/build/omega-program.exe
cd Source/squally/build
./omega-program.exe
```

Getting the Resource Folder
------------
We could not include the `Squally/Resources/Private` folder in this repository, because a lot of the art in this game comes from asset stores. This means we have non-exclusive rights to the art, and cannot redistribute it for free. This means the Resources must be copied from a legally purchased copy of the game.

![Squally resource folder](https://i.imgur.com/5PaDZiG.png)

Additional learning resources
------------
Learning game hacking? Check out content from our partner [Guided Hacking](https://guidedhacking.com/)
