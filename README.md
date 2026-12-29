# Photo Check Buildkite Plugin

A phone writes the place into every photo. Build that photo into a website, and anybody can read where it was taken. This [Buildkite plugin](https://buildkite.com/docs/agent/v3/plugins) reads the pictures and videos in your checkout before the step's command runs, and stops the step when one of them says too much, or too little about who made it.

It reads files with [ExifTool](https://exiftool.org/) in a container that has no network. The log names the file and what is wrong, never the position, the serial number or a name.

## Example

Don't build the website while a photo carries a position:

```yml
steps:
  - label: "Build"
    command: "npm run build"
    plugins:
      - alexadams6ix/photo-check#v1.0.0:
          paths: static
```

Or take the notes out first, and build with the clean files. Your repository stays as it was:

```yml
steps:
  - label: "Build"
    command: "npm run build"
    plugins:
      - alexadams6ix/photo-check#v1.0.0:
          paths: static
          look-for: [location, owner]
          clean: true
```

A step of its own, only when something changed in these folders. It warns, and the build goes on. (`if_changed` works in a pipeline file that the agent uploads.)

```yml
steps:
  - label: "Photos"
    command: "echo Photos are fine"
    if_changed: "{content,static}/**"
    soft_fail:
      - exit_status: 1
    plugins:
      - alexadams6ix/photo-check#v1.0.0:
          paths: [content, static]
          skip: static/icons
          need: credit
```

## Configuration

Every setting is optional. Where a list fits, a text with commas works too.

### `paths` (string or list)

Folders, files or patterns to look at. `*` stays in one folder, `**` goes through all of them. A plain name that is not there stops the step. Default: everything but `.git` and `node_modules`.

### `skip` (string or list)

Folders, files or patterns to leave out.

### `look-for` (string or list)

What a file must not carry. Default: `location`.

- `location`: a GPS position, also in motion photos and in the track of drones and action cameras. A city typed into a caption is left alone.
- `owner`: the serial number of the camera or lens, or the name of the camera's owner.
- `nothing`: switches this off.

### `need` (string or list)

What a file must carry: `credit` (who made it), `copyright`, or `ai_mark` (the IPTC note that says AI made it).

### `ai-pictures` (string or list)

Folders with AI pictures. Files there need the `ai_mark`, the others don't. Use it instead of `need: ai_mark`.

### `clean` (boolean)

Takes out what `look-for` finds, in this checkout only. The picture is not compressed again. What can't be taken out, such as a drone's track, is reported and stops the step.

### `image` (string)

A copy of the container in your own registry. Default: `ghcr.io/alexadams6ix/woodpecker-photo-check`, pinned to the version this plugin was tested with.

## Good to know

- It looks at JPEG, PNG, WebP, HEIC, AVIF, TIFF, GIF, DNG, MP4, MOV and M4V. A file that can't be read is reported too: often it is a Git LFS pointer.
- It looks at what lies there at that moment. When another plugin brings pictures, such as [artifacts](https://github.com/buildkite-plugins/artifacts-buildkite-plugin), name that plugin first.
- The step ends with 1 when a file needs a look, and with 2 when a setting is wrong or a folder can't be read.
- A position that is already in your Git history stays there. Cleaning the newest version doesn't change that.
- The agent needs Linux or macOS and Docker, and Docker has to see the checkout. Without `clean` the checkout is handed over read-only.

## Developing

The tests run a real Buildkite agent with real pictures: `tests/run.sh`. They need Git, Docker, ExifTool and `buildkite-agent`. The check itself lives in [woodpecker-photo-check](https://github.com/alexadams6ix/woodpecker-photo-check), where its own tests are.

---

Made by the team of [Imagera](https://imagera.ai/), an AI image and video studio. MIT license. The code was written with AI assistance (Claude Code).
