# Emily's nixfiles

My personal [Nix](https://nixos.org) configuration: one [flake](https://wiki.nixos.org/wiki/Flakes) that builds every machine I use, across
[NixOS](https://nixos.org/), [NixOS-WSL](https://github.com/nix-community/NixOS-WSL) and [nix-darwin](https://nix-darwin.org/), with the user
environment managed by [home-manager](https://nix-community.github.io/home-manager/).

## Hosts

| Host           | Output                  | System           | Platform                   |
| -------------- | ----------------------- | ---------------- | -------------------------- |
| `athena`       | `darwinConfigurations`  | `aarch64-darwin` | macOS via nix-darwin       |
| `athena-nixos` | `nixosConfigurations`   | `aarch64-linux`  | NixOS VM (QEMU/SPICE), GNOME |
| `iris-nixos`   | `nixosConfigurations`   | `x86_64-linux`   | NixOS on WSL, GNOME        |

Each host lives in `hosts/<hostname>/` and is named after its hostname, so a rebuild with `--flake .#` picks the right one automatically.

## Usage

Common tasks are wrapped in a [`justfile`](./justfile). It picks `darwin-rebuild` on macOS and `nixos-rebuild` elsewhere.

```sh
just            # list recipes
just switch     # build and activate the current host's configuration
just build      # build without activating
just test       # offline dry-run build
just check      # nix flake check
just update     # update flake.lock
just inspect    # open the flake in nix repl
just nurse      # read-only health check of the running system (see below)
just show-versions  # diff closures across system generations
just clean      # remove ./result symlinks
```

On macOS there are also `just uninstall` and `just uninstall-latest` for removing nix-darwin.

A dev shell with `just` and `nixfmt` is provided by `shell.nix` and loaded automatically through [direnv](https://direnv.net/) (`.envrc`). Format with `nix fmt`.

## Health check

`scripts/nix-nurse.sh` is a read-only diagnostic for NixOS, NixOS-WSL and nix-darwin. It checks that the system generations and rollback targets are intact, that the running system's store paths have not been modified, and that the paths activation manages are in place: the `/bin` and `/usr` layout on NixOS, `/etc/synthetic.conf`, `/run` and `/etc` links on macOS. It also reports failed units, launchd jobs, activation errors in the journal and low disk space. Each line is PASS, WARN, FAIL, SKIP or INFO, with a hint for anything that is not a pass, and it exits 1 if anything failed.

```sh
just nurse                 # run as your user
just nurse -f .            # also report changes in this flake that are not applied yet
just nurse -b -1           # scan the previous boot's journal (NixOS)
sudo bash scripts/nix-nurse.sh --deep   # more detail, plus a full store hash check (slow)
```

If the system is too broken for `just` to run, run the script with an older generation's bash instead: `/nix/var/nix/profiles/system-<N>-link/sw/bin/bash scripts/nix-nurse.sh`.

## Layout

```
flake.nix          inputs and outputs (hosts, overlays, formatter, dev shells)
hosts/             one directory per machine: default.nix, home.nix, hardware config
modules/
  options/           custom `my.*` options shared by every host
  config-revision/   sets system.configurationRevision from the git revision
  distributions/     the OS layer
    common/            shared by every distribution: overlays, Lix, flake registry, base packages
    nixos/             NixOS defaults, plus gnome/ for the desktop
    nix-darwin/        macOS defaults
  platforms/         what the OS runs on
    virtualized/       SSH and nix-ld for VMs and containers
    vm/                systemd-boot, IP addresses on the tty
    wsl/               NixOS-WSL settings
  home-manager/      wires home-manager into NixOS and nix-darwin
  home/              the home-manager configuration (packages, programs)
overlays/          `pkgs.stable` channel, local packages and per-package pins
pkgs/              local packages: zsh-functional, the vim-transparent / xoria256 vim plugins, git-forkmap, dsc-depgraph
expressions/       standalone expressions (installer ISO, installed-package listing)
flakes/            standalone flakes, e.g. installer ISOs for a MacBookPro14,2
scripts/           helper scripts: nix-nurse.sh (system health check), watchchanges.sh to diff package lists live
```

A host is a combination of one distribution, optionally a platform, and anything host-specific. For example, `iris-nixos` imports
`distributions/nixos`, `platforms/wsl` and `distributions/nixos/gnome`.

### `my.*` options

`modules/options` defines the few values a host sets:

| Option              | Description                                      |
| ------------------- | ------------------------------------------------ |
| `my.username`       | the main user                                    |
| `my.home.config`    | path to that user's home-manager configuration   |
| `my.openssh.keys`   | authorized SSH keys                              |
| `my.openssh.ports`  | SSH ports (default `[ 22 ]`)                     |

These are also passed to home-manager as `my`.

### Package channels

`nixpkgs` follows `nixpkgs-unstable`. Four overlays, applied in `distributions/common`, sit on top of it:

- `stable-packages` exposes the current release channel as `pkgs.stable` (`nixos-26.05`, or `nixpkgs-26.05-darwin` on macOS).
- `pins` maps individual packages to another channel when unstable is broken, and holds temporary build fixes until they
  reach nixpkgs.
- `packages` adds the local derivations in `pkgs/`: `pkgs.zsh-functional`, `pkgs.vimPlugins.vim-transparent`,
  `pkgs.vimPlugins.xoria256`, `pkgs.git-forkmap` and `pkgs.dsc-depgraph`.
- The [scripts](https://github.com/emilywilder/scripts) flake's own overlay adds `pkgs.scripts`: `git-stash-backup`,
  `git-email-migrate` and `git-find-by-remote`.

Package sources: my own, actively developed tools (`scripts`, `git-forkmap`, `dsc-depgraph`) are flake inputs, so
`just update` moves them forward with no hashes to edit; `git-forkmap` and `dsc-depgraph` are `flake = false` inputs built
by the definitions in `pkgs/`. Sources that rarely change, such as `zsh-functional`, are pinned with `fetchFromGitHub` in
their `pkgs/` definition.

The nixpkgs inputs are also added to the nix registry (`nixpkgs`, `nixpkgs-nixos`, `nixpkgs-nixos-unstable`, `nixpkgs-darwin`), and
[Lix](https://lix.systems) is used as the Nix implementation.

## Dev shells

```sh
nix develop .#datascience   # Python with numpy, pandas, scipy, torch, plotly and friends, plus uv
```

## Adding a host

1. Create `hosts/<hostname>/default.nix` importing a distribution (and a platform if needed), set `my.username`, `my.home.config` and `networking.hostName`.
2. Add `hosts/<hostname>/home.nix` for the user environment, and `hardware-configuration.nix` for NixOS.
3. Register it under `nixosConfigurations` or `darwinConfigurations` in `flake.nix`.
4. Run `just switch` on the machine.

## Notes

- `nixos-rebuild repl` (or `just inspect`) is the quickest way to poke at an evaluated configuration.
- `expressions/installed.nix` lists installed system and home packages:
  `nix eval -f expressions/installed.nix --json | jq .packages.home`
