# Images and updates

This page covers images: the read-only installs templates share, how sbx
installs and updates them, how to define your own, and the home images new
sandboxes start with.

## What an image is

An image is a directory of files, e.g. a program's install, with its versions
side by side and `current` pointing to the newest:

```text
~/.local/share/sbx/images/brave-browser/
  <older version>/
  <newer version>/
  current -> <newer version>
```

Images are looked up by name in `~/.local/share/sbx/images`, then in
`$SBX_LIB/images`, see [SBX_LIB](#var-sbx-lib).  A sandbox uses one in two
ways:

- **Bound**, read-only, with [bind](#action-bind)'s `image`.  E.g. the `brave`
  template binds the `brave-browser` image at `/opt/brave`:

  ```yaml
  - bind: {image: brave-browser, dst: /opt/brave}
  ```

- **Copied**, into a new home, by the `private-home` and `tmp-home` rules.
  The image is the sandbox's [home](#key-home), `skel` by default, which is
  `/etc/skel`.

## Installing and updating

Binding a missing image installs it with its definition's `update-hook`, so a
program is installed on the first run.  If several sandboxes start together,
the image is installed once.

```sh
sbx update brave                 # The images the sandbox binds
sbx image update brave-browser   # The images given
sbx image list                   # Images installed or defined
sbx image delete brave-browser   # Installed images, after asking
```

[update](#cli-update) updates the images a sandbox binds which have a
definition, in all its containers.  `sbx image list` shows each image's
current version and definition.  `sbx image delete` deletes installed images
in `~/.local/share/sbx/images` and keeps their definitions, so a sandbox
binding one installs it again on its next run.  See [image](#cli-image).

`current` is resolved when a sandbox starts, so paths stay the same and an
update does not disturb running sandboxes.  A sandbox locks the versions it
binds, which updates keep until it exits.  `sbx image delete` refuses to
delete an image a running sandbox uses.

## Defining an image

An image's definition installs and updates it.  It is `<name>.yml` or
`<name>/config.yml` in `~/.config/sbx/images`, then in `$SBX_LIB/images`, so
yours replace those installed with sbx.  The name is the image's, so each
image has one definition, shared by every template binding it.

A definition may contain only:

- [update-hook](#key-update-hook): a shell script, run with `bash`, which
  installs or updates the image.
- [update-use](#key-update-use): rules to add to the hook's sandbox.
- [imports](#key-imports) and [rules](#key-rules), as in a sandbox's config,
  e.g. for `update-use`.

E.g. the definition of the `mindustry` image, shipped with sbx:

```yaml
update-hook: |
  app=mindustry
  . "$SBX_LIB/app.sh"

  # The latest release, without pre-releases, and the jar's digest from GitHub
  info=$(curl -fsS --proto =https \
    https://api.github.com/repos/Anuken/Mindustry/releases/latest |
    python3 -c '
  import json, sys
  release = json.load(sys.stdin)
  jar = next(a for a in release["assets"] if a["name"] == "Mindustry.jar")
  print(release["tag_name"].removeprefix("v"), jar["browser_download_url"],
        jar["digest"].removeprefix("sha256:"))')
  read -r version url sha <<< "$info"

  check "$version"

  mkdir "$tmp/unpacked"
  fetch "$url" "$tmp/unpacked/Mindustry.jar"
  log "Verifying"
  echo "$sha  $tmp/unpacked/Mindustry.jar" | sha256sum -c --quiet
  activate "$version" "$tmp/unpacked"
```

A definition in a directory may keep its scripts next to it, which the hook
calls by name.  E.g. one installing wheels built in `~/src/myapp`:

```yaml
# ~/.config/sbx/images/myapp/config.yml, next to its "install" script
update-hook: install
update-use: [_wheels] # pip install --target in the update-hook
rules:
  _wheels:
    - bind: {path: ~/src/myapp/dist, dst: /wheels}
```

A template then binds the image, as `brave` does above.

## The hook's sandbox

The hook runs in a sandbox, since it handles downloads, with the `update` rule
and those in `update-use`:

- It may write only its image, `$SBX_IMAGES/<image>`.
- It reads `$SBX_LIB` and its definition's directory, whose scripts it can
  call by name.
- It gets `SBX_LIB`, `SBX_IMAGES` and `SANDBOX`, which is `image/<image>`.
- It has a temporary home and the internet, as an `isolated` sandbox does.

A non-zero exit code aborts the operation.

## Install scripts

Install scripts set `app` to the image's name and source `$SBX_LIB/app.sh`,
which locks the image, creates a temporary directory, `$tmp`, removed on exit,
and provides:

| Helper | Does |
|---|---|
| `fetch <url> [<file>]` | Downloads over HTTPS, by default into `$tmp`. |
| `arch <x86_64 name> <aarch64 name>` | Prints the name for this machine's architecture. |
| `check <version>` | Exits if the version is already current. |
| `root <dir>` | Prints an archive's top directory, if it has only one. |
| `activate <version> <dir>` | Makes the directory the current version and removes older ones, but the previous one and those running sandboxes use. |
| `log <message>` | Prints a message. |

:::{warning}
Install scripts must verify downloads, e.g. by checksum or signature, before
unpacking them, and never run anything downloaded.
:::

The definitions in `$SBX_LIB/images` are examples, e.g. `brave-browser` checks
GPG signed checksums and `claude-desktop` a signed apt repository.

## Home images

A new home, made by `private-home` on the first run, is filled from the
sandbox's [home](#key-home) image.  [template](#cli-template) saves a
sandbox as a template you can create others from:

```sh
sbx template brave mybrave
sbx create work -t mybrave
```

It copies the sandbox's config directory to `~/.config/sbx/templates/mybrave`
and its home to a new version of the image `mybrave`, and sets the template's
`home` to it.  New sandboxes made from `mybrave` start with a copy of that
home.  `-f` replaces an existing template.
