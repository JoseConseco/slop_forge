# Slop Forge

Free Blender extensions, made by AI. Why they exist: [joseconseco.github.io/slop_forge](https://joseconseco.github.io/slop_forge/#why).

## The clones so far

| Extension | What it does | Blender | Docs and source |
|---|---|---|---|
| Sloppy Fire | Live GPU fire, smoke, explosions, clouds and liquids in the viewport; 119 presets; bake to OpenVDB | 5.2+ | [docs](https://joseconseco.github.io/sloppy_fire/), [source](https://github.com/JoseConseco/sloppy_fire) |
| TurboTiler | Seamless tiling textures, decals and traced curves with a local ComfyUI | 4.2+ | [source](https://github.com/JoseConseco/TurboTiler) |

## Wish for the next clone

Seen a paid "clone" add-on that should be free? Open a discussion in [Ideas](https://github.com/JoseConseco/slop_forge/discussions/categories/ideas): name the feature, link the add-on or the app it copies, and say what you would use it for. Upvote the wishes you want most.

## Help make them

Want to forge a clone yourself, or fix one? Say hello in [Discussions](https://github.com/JoseConseco/slop_forge/discussions) first, so two people don't build the same thing. Bugs in an extension go to the issues of that extension's own repository.

## Install

In Blender: `Edit > Preferences > Get Extensions > Repositories > + > Add Remote Repository`, and paste

    https://joseconseco.github.io/slop_forge/index.json

or drag an extension's button from https://joseconseco.github.io/slop_forge/ into Blender. Blender then shows updates for every extension here.

## For maintainers

`./release.sh <extension dir> <version>` builds the extension, puts its zip here, rebuilds `index.json` / `index.html` (from `template.html`) and makes the GitHub release.
