# TheRock - Debian packages

This is a modified repository for AMD's [TheRock](README-TheRock.md) driver/library suite,
which builds .deb packages for Debian Trixie.
The archive includes debian packages for [JAX](https://docs.jax.dev/) and [PyTorch](https://pytorch.org/)
which play nice with the system python and the ROCM libraries of this archive.
It bundles all .debs into a PPA archive, so all packages can be installed via apt.


## Configuration
1. Modify the containerEnv settings in [devcontainer-feature.json](.devcontainer/shared/devcontainer-feature.json)


## Compiling the sources, creating the PPA archive

1. ./build_tools/fetch_sources.py
2. In [VSCode](https://code.visualstudio.com/) open this folder
3. Press `re-open in container`
4. Press `build` (at the bottom toolbar)

Instead of steps 2 .. 4, running [build.sh](build.sh) gives the same result, without requiring VScode.
It will automatically start a docker container if needed.


## Installing the resulting PPA Archive

1. Create the file `/etc/apt.sources.list.d/therock.sources` containing:
  ```
  Types: deb
  URIs: file:/home/.../TheRock/build/${OS_ID_VERSION}/linux-release-package/apt-repo
  Enabled: yes
  Suites: stable
  Components: main
  Architectures: amd64
  Signed-By: /etc/apt/keyrings/rpi.public.asc
  ```
2. Copy `./build/${OS_ID_VERSION}/linux-release-package/apt-repo/rpi.public.asc` to `/etc/apt/keyrings`.


## Saving diskspace

If TheRock is cloned on a btrfs filesystem, diskspace can be saved by both compression and de-duplication.
Both steps only apply to existing files, so need to be re-run after a build.
Alternatively, use `sudo btrfs property set . compression zstd` on a BTRFS subvolume.
```
sudo apt install btrfs-compsize rmlint jdupes

sudo rmlint -g -c sh:clone --types="duplicates" -s 4k --keep-hardlinked -o sh:- | sudo sh -s -- -d
sudo jdupes -r -B -H -M .
sudo btrfs filesystem defragment -r -czstd .
```

The combined disk savings can be checked with `sudo compsize .`
