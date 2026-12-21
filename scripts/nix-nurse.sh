#!/usr/bin/env bash
#
# nix-nurse: read-only health check for a NixOS or nix-darwin system.
#
# Checks the things that may have gone wrong:
#   - generation / profile links resolve and agree; rollback targets exist
#   - the running system's store paths have not been modified in place,
#     nothing is mounted inside the store, store permissions are right
#   - disk space and (with --flake) unapplied configuration changes
#   NixOS only:
#   - the store is mounted read-only
#   - the FHS stubs (/bin, /sbin, /usr/bin, /usr/lib, /lib, ...) have the
#     shape activation expects, and none are symlinks into the store
#   - leftovers from a failed activation (/.bin.tmp) are gone
#   - activation and D-Bus errors in the journal, failed units, WSL stubs
#   nix-darwin only:
#   - /etc/synthetic.conf, the /nix volume and the /run link
#   - /etc files that macOS updates overwrite (e.g. /etc/zshrc)
#   - build users with clashing UIDs (macOS upgrades), launchd jobs
#
# It never changes anything. Most checks work as a normal user; a few give
# more detail as root. On macOS it runs with the stock /bin/bash (3.2) and
# BSD tools.
#
# USAGE
#   bash scripts/nix-nurse.sh [options]
#
#   -b, --boot ID      journal boot to scan (journalctl -b syntax; default 0,
#                      the current boot; use -1 for the previous one). NixOS only
#   -f, --flake DIR    also check whether DIR's configuration for this host
#                      evaluates to the running system (unapplied changes)
#       --host NAME    host name for --flake (default: hostname, or
#                      LocalHostName on macOS, as the rebuild tools use)
#   -d, --deep         also run `nix-store --verify --check-contents`
#                      (hashes the whole store: slow; best run with sudo)
#   -h, --help         show this help
#
# EXIT STATUS
#   0 no failures (warnings may be present), 1 at least one failure.
#
# IF THE SYSTEM IS TOO BROKEN TO RUN THIS (NixOS)
#   Run it with an older generation's bash, e.g.
#     /nix/var/nix/profiles/system-214-link/sw/bin/bash scripts/nix-nurse.sh
#   The script then finds working tools on its own (see find_tools below).
#   On macOS the base tools are part of the OS, so this does not come up.

set -u

# ---------------------------------------------------------------- options ---

boot=0
flake=""
host=""
deep=0

while [ $# -gt 0 ]; do
  case "$1" in
    -b|--boot)  boot="$2"; shift 2 ;;
    -f|--flake) flake="$2"; shift 2 ;;
    --host)     host="$2"; shift 2 ;;
    -d|--deep)  deep=1; shift ;;
    -h|--help)  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $1 (try --help)" >&2; exit 2 ;;
  esac
done

# --------------------------------------------------------------- platform ---

case "$(uname -s)" in
  Darwin) os=darwin; rebuild=darwin-rebuild ;;
  Linux)
    if [ -e /etc/NIXOS ] || [ -e /run/current-system/nixos-version ]; then
      os=nixos; rebuild=nixos-rebuild
    else
      echo "this does not look like NixOS (no /etc/NIXOS)" >&2; exit 2
    fi ;;
  *) echo "unsupported OS: $(uname -s)" >&2; exit 2 ;;
esac

# ------------------------------------------------------------------ tools ---

# Lesson from the repair: when the current generation's sw/bin is damaged,
# nothing works. Use the first generation whose tools are actually present,
# newest first, and say so if it is not the current one.
find_tools() {
  local d
  # shellcheck disable=SC2012  # generation link names are fixed-format
  for d in /run/current-system/sw/bin \
           $(ls -d /nix/var/nix/profiles/system-*-link 2>/dev/null \
               | sort -t- -k2,2nr | sed 's|$|/sw/bin|'); do
    if [ -x "$d/ls" ] && [ -x "$d/readlink" ] && [ -x "$d/grep" ]; then
      echo "$d"; return 0
    fi
  done
  return 1
}

toolbin=""
if [ $os = nixos ]; then
  if ! toolbin=$(find_tools); then
    echo "FATAL: no generation has usable coreutils/grep; nothing can be checked" >&2
    exit 1
  fi
  export PATH="$toolbin:/run/wrappers/bin:$PATH"
else
  # macOS tools first so behaviour does not depend on whether GNU coreutils
  # is installed; nix tools from the system (nix.enable) or the default
  # profile (e.g. Determinate Nix).
  export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:$PATH"
fi

# GNU and BSD stat differ. st_perm prints "MODE OWNER GROUP" with the mode
# like GNU %a (755, 1775); st_mtime prints seconds since the epoch.
if stat -c %a / >/dev/null 2>&1; then
  st_perm()  { stat -c '%a %U %G' "$1"; }
  st_mtime() { stat -c %Y "$1"; }
else
  st_perm()  { local m; m=$(stat -f '%Mp%Lp' "$1"); echo "${m#0} $(stat -f '%Su %Sg' "$1")"; }
  st_mtime() { stat -f %m "$1"; }
fi

# readlink -f exists in GNU coreutils and macOS 12.3+; realpath as a fallback.
# Prints nothing if the path does not exist (readlink -f would still print it).
resolve() {
  [ -e "$1" ] || return 0
  readlink -f "$1" 2>/dev/null || realpath "$1" 2>/dev/null || true
}

# All mount points, one per line.
mount_points() {
  if command -v findmnt >/dev/null 2>&1; then findmnt -rn -o TARGET
  else mount | sed -n 's/^.* on \(.*\) (.*$/\1/p'; fi
}

in_store() { case "$1" in /nix/store/*) return 0 ;; *) return 1 ;; esac; }

# ----------------------------------------------------------------- output ---

if [ -t 1 ]; then
  c_pass=$'\e[32m' c_warn=$'\e[33m' c_fail=$'\e[31m' c_skip=$'\e[90m'
  c_head=$'\e[1m' c_off=$'\e[0m'
else
  c_pass="" c_warn="" c_fail="" c_skip="" c_head="" c_off=""
fi

n_pass=0 n_warn=0 n_fail=0 n_skip=0

section() { printf '\n%s== %s ==%s\n' "$c_head" "$1" "$c_off"; }
pass()    { n_pass=$((n_pass+1)); printf '  %sPASS%s  %s\n' "$c_pass" "$c_off" "$1"; }
skip()    { n_skip=$((n_skip+1)); printf '  %sSKIP%s  %s\n' "$c_skip" "$c_off" "$1"; }
info()    { printf '  %sINFO%s  %s\n' "$c_skip" "$c_off" "$1"; }
# warn/fail take a message and an optional "why / what to do" hint
warn()    { n_warn=$((n_warn+1)); printf '  %sWARN%s  %s\n' "$c_warn" "$c_off" "$1"
            [ $# -gt 1 ] && printf '        -> %s\n' "$2"; return 0; }
fail()    { n_fail=$((n_fail+1)); printf '  %sFAIL%s  %s\n' "$c_fail" "$c_off" "$1"
            [ $# -gt 1 ] && printf '        -> %s\n' "$2"; return 0; }
indent()  { sed 's/^/          /'; }

is_root=0; [ "$(id -u)" = 0 ] && is_root=1
is_wsl=0
if [ $os = nixos ] && { [ -n "${WSL_DISTRO_NAME:-}" ] \
     || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; }; then
  is_wsl=1
fi

case "$os/$is_wsl" in
  darwin/*) platform="nix-darwin, macOS $(sw_vers -productVersion 2>/dev/null)" ;;
  nixos/1)  platform="NixOS, WSL" ;;
  *)        platform="NixOS" ;;
esac
printf '%snix-nurse%s on %s (%s)%s\n' "$c_head" "$c_off" "$(hostname)" "$platform" \
  "$([ $is_root = 1 ] && echo ', as root' || echo ', as user; run with sudo for more detail')"
if [ -n "$toolbin" ] && [ "$toolbin" != /run/current-system/sw/bin ]; then
  warn "current generation's tools are unusable; using $toolbin" \
       "/run/current-system/sw/bin is missing basic commands: check 'Store integrity' below"
fi

# ------------------------------------------------------------ generations ---
section "Generations and profile links"

current=$(resolve /run/current-system)
booted=$(resolve /run/booted-system)   # NixOS only; empty on nix-darwin
profile=$(resolve /nix/var/nix/profiles/system)
profile_link=$(readlink /nix/var/nix/profiles/system 2>/dev/null || true)

if [ -n "$current" ] && [ -d "$current" ]; then
  pass "/run/current-system -> $current"
elif [ $os = darwin ] && [ ! -e /run ]; then
  fail "/run does not exist, so /run/current-system cannot either" \
       "/etc/synthetic.conf needs 'run<TAB>private/var/run' (nix-darwin adds it); then reboot"
else
  fail "/run/current-system does not resolve" \
       "activation never finished: run an older generation's activate script, or $rebuild --rollback"
fi

if [ -n "$profile" ] && [ -d "$profile" ]; then
  pass "system profile -> $profile_link"
  if [ "$profile" != "$current" ]; then
    # Normal right after 'nixos-rebuild boot', otherwise a half-done switch.
    warn "profile and /run/current-system differ" \
         "the profile was updated but not activated ($rebuild boot, or a failed switch)"
  fi
else
  fail "system profile /nix/var/nix/profiles/system does not resolve"
fi

if [ -n "$booted" ] && [ "$booted" != "$current" ]; then
  info "booted-system differs from current-system (a reboot would apply kernel/systemd changes)"
fi

# Oldest first. A while loop instead of mapfile: macOS ships bash 3.2.
gens=()
# shellcheck disable=SC2012
while IFS= read -r g; do gens+=("$g"); done \
  < <(ls -d /nix/var/nix/profiles/system-*-link 2>/dev/null | sort -t- -k2,2n)
bad_gens=()
for g in ${gens[@]+"${gens[@]}"}; do [ -e "$g" ] || bad_gens+=("$g"); done
if [ ${#gens[@]} -ge 2 ]; then
  pass "${#gens[@]} generations available for rollback (oldest $(basename "${gens[0]}"))"
elif [ ${#gens[@]} -eq 1 ]; then
  warn "only one generation exists: no rollback target" \
       "keep at least one known-good generation (watch nix.gc --delete-older-than)"
else
  fail "no system generations found"
fi
if [ ${#bad_gens[@]} -gt 0 ]; then
  fail "dangling generation links: ${bad_gens[*]}" \
       "their store paths were garbage-collected or deleted"
fi

# Older generations must be intact for them to be a safety net. On NixOS
# that includes a usable shell; on macOS the shell comes with the OS.
if [ -n "$current" ]; then
  for g in $(printf '%s\n' ${gens[@]+"${gens[@]}"} | sort -t- -k2,2nr); do
    t=$(resolve "$g")
    [ "$t" = "$current" ] && continue
    if [ ! -x "$t/activate" ]; then
      warn "newest older generation ($g) has no activate script" \
           "$rebuild --rollback would not work"
    elif [ $os = darwin ]; then
      pass "rollback target intact: $g"
    elif [ -x "$t/sw/bin/bash" ] && [ -x "$t/sw/bin/ls" ]; then
      pass "rollback target intact, fallback shell: $g/sw/bin/bash"
    else
      warn "newest older generation ($g) has no usable sw/bin" \
           "it cannot serve as a rescue shell"
    fi
    break
  done
fi

if [ $os = nixos ]; then
  if systemctl is-enabled nix-gc.timer >/dev/null 2>&1; then
    info "nix-gc.timer is enabled: old generations are deleted on its schedule"
  fi
elif [ -e /Library/LaunchDaemons/org.nixos.nix-gc.plist ]; then
  info "nix-gc launchd job is installed: old generations are deleted on its schedule"
fi

# --------------------------------------------------------- store integrity ---
section "Store integrity"

if [ $os = nixos ]; then
  store_mnt=$(findmnt -n -o TARGET --target /nix/store 2>/dev/null || true)
  store_opts=$(findmnt -n -o OPTIONS --target /nix/store 2>/dev/null || true)
  if [ "$store_mnt" = /nix/store ]; then
    case ",$store_opts," in
      *,ro,*) pass "/nix/store is mounted read-only" ;;
      *)      fail "/nix/store is mounted read-write ($store_opts)" \
                   "someone remounted it rw; that is how store paths get damaged. Reboot (or 'mount -o remount,ro,bind /nix/store')" ;;
    esac
  else
    warn "/nix/store is not a separate (read-only) mount" \
         "boot.readOnlyNixStore normally bind-mounts it ro; anything running as root can edit it"
  fi
else
  info "macOS has no read-only store mount: only permissions and the daemon protect it, so root can edit it"
fi

perm=$(st_perm /nix/store)
if [ "$perm" = "1775 root nixbld" ]; then
  pass "/nix/store permissions: $perm"
else
  fail "/nix/store permissions are '$perm' (expected '1775 root nixbld')"
fi

inner_mounts=$(mount_points | grep '^/nix/store/' || true)
if [ -z "$inner_mounts" ]; then
  pass "nothing is mounted inside /nix/store"
else
  fail "mounts inside /nix/store (usually a mountpoint that was a symlink into the store):" \
       "fix the symlinked directory, then reboot"
  printf '%s\n' "$inner_mounts" | indent
fi

if ! command -v nix-store >/dev/null 2>&1; then
  fail "nix-store not found in the system or default profile" \
       "the nix installation or nix.package is missing"
elif nix-store -q --hash /run/current-system >/dev/null 2>&1; then
  pass "nix daemon reachable"
elif [ $os = nixos ]; then
  fail "nix-store cannot query the store (daemon down?)" \
       "systemctl status nix-daemon.socket nix-daemon.service"
else
  fail "nix-store cannot query the store (daemon down?)" \
       "sudo launchctl kickstart -k system/org.nixos.nix-daemon (Determinate: systems.determinate.nix-daemon)"
fi

# Store paths are created with mtime 1 and never touched again. A different
# mtime on a store directory means its entries were added/removed in place.
# verify-path compares the contents with the recorded hash.
check_store_path() {
  local label="$1" p="$2"
  [ -n "$p" ] && [ -e "$p" ] || { skip "$label: does not exist"; return; }
  local mt; mt=$(st_mtime "$p")
  local out; out=$(nix-store --verify-path "$p" 2>&1); local rc=$?
  if [ $rc -eq 0 ] && [ "$mt" = 1 ]; then
    pass "$label unmodified: $(basename "$p")"
  elif [ $rc -ne 0 ]; then
    fail "$label was modified: $(basename "$p")" \
         "repair with: nix-store --realise --repair \$(nix-store -q --deriver $p)"
    [ -n "$out" ] && printf '%s\n' "$out" | indent
  else
    warn "$label hash OK but directory mtime is $mt, not 1: $(basename "$p")" \
         "something wrote to it; run with --deep to be sure"
  fi
}

if [ -n "$current" ] && command -v nix-store >/dev/null 2>&1; then
  check_store_path "current system" "$current"
  sw=$(resolve "$current/sw")
  check_store_path "current system-path (sw)" "$sw"

  # The rescue link from the repair: sw pointing at another generation's
  # system-path. A store path may only point at its own references.
  if [ -n "$sw" ] && nix-store -q --references "$current" | grep -qxF "$sw"; then
    pass "current system's sw is its own system-path"
  elif [ -n "$sw" ]; then
    fail "current system's sw points at $sw, which it does not reference" \
         "sw was relinked by hand (e.g. to another generation); repair the toplevel path"
  fi

  missing=()
  if [ $os = nixos ]; then
    for b in bash sh ls systemctl nix-store nixos-rebuild; do
      [ -x "$current/sw/bin/$b" ] || missing+=("$b")
    done
    [ -x "$current/bin/switch-to-configuration" ] || missing+=("bin/switch-to-configuration")
  else
    [ -x "$current/sw/bin/darwin-rebuild" ] || missing+=("darwin-rebuild")
  fi
  [ -x "$current/activate" ] || missing+=("activate")
  if [ ${#missing[@]} -eq 0 ]; then
    pass "core commands present ($(find "$current/sw/bin/" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ') in sw/bin)"
  else
    fail "missing from the current system: ${missing[*]}"
  fi
fi
if [ -n "$booted" ] && [ "$booted" != "$current" ]; then
  check_store_path "booted system" "$booted"
fi

if [ $deep = 1 ]; then
  info "running nix-store --verify --check-contents (slow)..."
  out=$(nix-store --verify --check-contents 2>&1); rc=$?
  if [ $rc -eq 0 ] && ! printf '%s' "$out" | grep -q 'was modified'; then
    pass "full store content check"
  else
    fail "full store content check reported problems" \
         "repair each path with nix-store --realise --repair <its .drv>"
    printf '%s\n' "$out" | grep -vE '^(reading|checking)' | head -30 | indent
  fi
fi

# ------------------------------------------------------------- root and etc ---
section "Root directory and /etc"

root_perm=$(st_perm / | cut -d' ' -f1,2)
if [ "$root_perm" = "755 root" ]; then
  pass "/ is mode 755, owned by root"
else
  fail "/ is '$root_perm' (expected '755 root')" \
       "an odd mode on / can break sandboxed builds and services: chmod 0755 /"
fi

if [ -L /etc/static ] && [ -d /etc/static ] && in_store "$(resolve /etc/static)"; then
  pass "/etc/static -> store"
else
  fail "/etc/static is missing or broken" "the etc activation step did not run"
fi

# -------------------------------------------------------------- FHS stubs ---
if [ $os = nixos ]; then
section "Filesystem layout (FHS stubs made by activation)"

# None of these may be symlinks into the store: 'rm -rf /usr/bin' through such a
# link deletes store contents (this is what destroyed system-path).
for p in /bin /sbin /usr /usr/bin /usr/sbin /usr/lib /usr/lib64 /lib /lib64 /etc; do
  [ -e "$p" ] || [ -L "$p" ] || continue
  if [ -L "$p" ]; then
    t=$(resolve "$p")
    if in_store "$t"; then
      fail "$p is a symlink into the store ($t)" \
           "replace it with a real directory and re-run activation; never rm -rf through it"
    fi
  fi
done

if [ -d /usr ] && [ ! -L /usr ]; then pass "/usr is a real directory"
else fail "/usr is not a real directory" "rm the link, mkdir -m 0755 /usr, re-run activation"; fi

if [ -L /bin ]; then
  t=$(readlink /bin)
  if [ "$t" = usr/bin ] || [ "$t" = /usr/bin ]; then
    pass "/bin -> $t (merged-/usr layout)"
    if [ -d /usr/bin ] && [ ! -L /usr/bin ]; then pass "/usr/bin is a real directory"
    else fail "/usr/bin is not a real directory"; fi
  else
    fail "/bin is a symlink to '$t' (expected usr/bin)"
  fi
elif [ -d /bin ]; then
  info "/bin is a real directory (pre-merge layout; nixpkgs-unstable converts it on activation)"
else
  fail "/bin is missing"
fi

if [ -e /.bin.tmp ] || [ -L /.bin.tmp ]; then
  fail "/.bin.tmp exists: leftover from an interrupted /bin -> usr/bin conversion" \
       "this made the 'binsh' activation snippet fail. Inspect it, move it aside, re-run switch"
else
  pass "no leftover /.bin.tmp"
fi

if [ -e /sbin ] || [ -L /sbin ]; then
  if [ -L /sbin ]; then pass "/sbin -> $(readlink /sbin)"
  else info "/sbin is a real directory"; fi
fi

for p in /usr/lib /lib /lib64; do
  [ -e "$p" ] || continue
  [ -L "$p" ] || pass "$p is a real directory"
done

if [ -x /bin/sh ] && /bin/sh -c 'exit 0' 2>/dev/null; then pass "/bin/sh runs"
else fail "/bin/sh is missing or broken" "most scripts and system() calls depend on it"; fi

if [ -x /usr/bin/env ] && in_store "$(resolve /usr/bin/env)"; then pass "/usr/bin/env -> store"
else fail "/usr/bin/env is missing or not managed by NixOS" "re-run activation"; fi

# Anything else in /usr/bin was put there by hand (or by an old activation).
expected="env sh"
[ $is_wsl = 1 ] && expected="$expected bash init login mount mount.drvfs nixos-wsl-recovery systemctl true wslinfo wslpath"
extra=() dangling=()
for f in /usr/bin/* /usr/bin/.[!.]*; do
  [ -e "$f" ] || [ -L "$f" ] || continue
  n=$(basename "$f")
  case " $expected " in *" $n "*) ;; *) extra+=("$n") ;; esac
  [ -L "$f" ] && [ ! -e "$f" ] && dangling+=("$n")
done
if [ ${#extra[@]} -eq 0 ]; then pass "/usr/bin contains only NixOS-managed entries"
else warn "unexpected entries in /usr/bin: ${extra[*]}" "check who put them there; NixOS does not manage them"; fi
if [ ${#dangling[@]} -gt 0 ]; then
  warn "dangling symlinks in /usr/bin: ${dangling[*]}" "re-run activation to refresh them"
fi
fi

# ------------------------------------------------------------------ WSL ---
if [ $is_wsl = 1 ]; then
  section "WSL"
  for f in /bin/mount.drvfs /bin/wslinfo; do
    if [ -e "$f" ]; then pass "$f present"
    else warn "$f missing" "WSL recreates it at boot: wsl --shutdown, then start again"; fi
  done
  if [ -x /sbin/init ]; then pass "/sbin/init present ($(resolve /sbin/init | sed 's|/nix/store/[^-]*-||'))"
  else fail "/sbin/init missing or not executable" "WSL cannot boot the distro without it"; fi
  for m in /usr/lib/wsl/lib /usr/lib/wsl/drivers; do
    if findmnt -n "$m" >/dev/null 2>&1; then pass "$m is mounted"
    else info "$m is not mounted (only matters with wsl.useWindowsDriver / GPU)"; fi
  done
fi

# ------------------------------------------------------------------ macOS ---
if [ $os = darwin ]; then
  section "macOS integration"

  # The root volume is read-only, so /nix and /run only exist because
  # synthetic.conf asks macOS to create them at boot.
  if grep -qE '^nix([[:space:]]|$)' /etc/synthetic.conf 2>/dev/null; then
    pass "/etc/synthetic.conf creates /nix"
  else
    fail "/etc/synthetic.conf has no 'nix' entry" \
         "the /nix mount point disappears on reboot; re-run the Nix installer's volume step"
  fi
  if grep -qE '^run[[:space:]]+private/var/run' /etc/synthetic.conf 2>/dev/null; then
    pass "/etc/synthetic.conf links /run"
  else
    fail "/etc/synthetic.conf has no 'run<TAB>private/var/run' entry" \
         "nix-darwin needs /run for /run/current-system; darwin-rebuild switch adds it, then reboot"
  fi
  if [ -L /run ] && [ "$(resolve /run)" = /private/var/run ]; then
    pass "/run -> private/var/run"
  else
    fail "/run is not a link to private/var/run" "reboot after fixing /etc/synthetic.conf"
  fi

  nix_mnt=$(mount | grep ' on /nix (' || true)
  if [ -n "$nix_mnt" ]; then
    pass "/nix is a mounted volume (${nix_mnt#* (}"
  else
    fail "/nix is not mounted" \
         "the Nix APFS volume did not mount: check /etc/fstab and 'diskutil info /nix'; the store is unreachable"
  fi

  # nix-darwin links /etc/X -> /etc/static/X. macOS updates replace some of
  # these (/etc/zshrc, /etc/bashrc), which silently drops Nix from PATH.
  replaced=()
  for s in /etc/static/*; do
    [ -e "$s" ] && [ ! -d "$s" ] || continue
    n=$(basename "$s")
    [ -e "/etc/$n" ] || continue
    [ "$(readlink "/etc/$n" 2>/dev/null)" = "/etc/static/$n" ] || replaced+=("/etc/$n")
  done
  if [ ${#replaced[@]} -eq 0 ]; then
    pass "/etc files managed by nix-darwin are still links to /etc/static"
  else
    warn "replaced by something else (often a macOS update): ${replaced[*]}" \
         "move each to <name>.before-nix-darwin, then darwin-rebuild switch"
  fi

  # macOS 15 added system users in the UID range Nix build users used to
  # take (301+); a clash breaks builds in confusing ways.
  nixbld=$(dscl . -list /Users UniqueID 2>/dev/null | awk '$1 ~ /^_nixbld/')
  if [ -z "$nixbld" ]; then
    fail "no _nixbld build users found" "the daemon cannot build; re-run the installer or let nix-darwin create them"
  else
    dups=$(dscl . -list /Users UniqueID | awk '{print $2}' | sort | uniq -d)
    clash=$(printf '%s\n' "$nixbld" | awk -v d=" $(echo "$dups" | tr '\n' ' ') " \
              'index(d, " " $2 " ") {print $1 " (uid " $2 ")"}')
    if [ -z "$clash" ]; then
      lo=$(printf '%s\n' "$nixbld" | awk '{print $2}' | sort -n | head -1)
      pass "$(printf '%s\n' "$nixbld" | wc -l | tr -d ' ') _nixbld build users, no UID clashes (lowest $lo)"
    else
      fail "build users share a UID with another account: $(echo "$clash" | tr '\n' ' ')" \
           "see the Nix 'macOS 15 Sequoia' migration notes (move build users to UID 351+)"
    fi
  fi
fi

# ------------------------------------------------------------- services ---
if [ $os = nixos ]; then
  section "systemd and D-Bus"

  state=$(systemctl is-system-running 2>&1)
  case "$state" in
    running)  pass "system state: running" ;;
    degraded) fail "system state: degraded" ;;
    *)        warn "system state: $state" ;;
  esac

  failed=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}')
  if [ -z "$failed" ]; then pass "no failed units"
  else
    fail "failed units:" "journalctl -b -u <unit> for details"
    printf '%s\n' "$failed" | indent
  fi

  # Goes over the system bus even as root. "Access denied" here was the D-Bus
  # policy cached mid-repair; fixed by a restart.
  if bus=$(busctl get-property org.freedesktop.systemd1 /org/freedesktop/systemd1 \
             org.freedesktop.systemd1.Manager Version 2>&1); then
    pass "D-Bus calls to systemd work"
  else
    fail "D-Bus call to systemd failed: $bus" \
         "if it says Access denied, the bus policy is stale or incomplete: restart (wsl --shutdown / reboot)"
  fi
else
  section "launchd"

  if pgrep -x nix-daemon >/dev/null 2>&1; then
    pass "nix-daemon is running"
  else
    warn "no nix-daemon process" \
         "sudo launchctl kickstart -k system/org.nixos.nix-daemon (Determinate: systems.determinate.nix-daemon)"
  fi

  # launchctl list shows only the caller's domain: system daemons as root,
  # the login session's agents otherwise.
  if [ $is_root = 1 ]; then
    plists=$(ls /Library/LaunchDaemons/org.nixos.*.plist /Library/LaunchDaemons/systems.determinate.*.plist 2>/dev/null)
    what="nix-darwin launchd daemons"
  else
    plists=$(ls /Library/LaunchAgents/org.nixos.*.plist "$HOME"/Library/LaunchAgents/org.nixos.*.plist \
                "$HOME"/Library/LaunchAgents/org.nix-community.home.*.plist 2>/dev/null)
    what="nix-darwin/home-manager launchd agents"
  fi
  jobs=$(launchctl list 2>/dev/null)
  not_loaded=() bad_exit=()
  for p in $plists; do
    label=$(basename "$p" .plist)
    line=$(printf '%s\n' "$jobs" | awk -v l="$label" '$3 == l')
    if [ -z "$line" ]; then
      not_loaded+=("$label")
    else
      st=$(echo "$line" | awk '{print $2}')
      [ "$st" = 0 ] || [ "$st" = - ] || bad_exit+=("$label=$st")
    fi
  done
  if [ -z "$plists" ]; then
    info "no $what installed"
  elif [ ${#not_loaded[@]} -eq 0 ] && [ ${#bad_exit[@]} -eq 0 ]; then
    pass "all $(echo "$plists" | wc -l | tr -d ' ') $what loaded with a clean last exit"
  fi
  if [ ${#not_loaded[@]} -gt 0 ]; then
    warn "installed but not loaded: ${not_loaded[*]}" "darwin-rebuild switch, or log out and in for agents"
  fi
  if [ ${#bad_exit[@]} -gt 0 ]; then
    warn "last exit status not 0: ${bad_exit[*]}" \
         "launchctl print <domain>/<label>; negative numbers are signals"
  fi
  [ $is_root = 1 ] || info "run with sudo to check system launchd daemons instead of agents"
fi

# --------------------------------------------------------------- journal ---
if [ $os = nixos ]; then
section "Journal (boot $boot)"

if journal=$(journalctl -b "$boot" --no-pager -q -o short 2>/dev/null) && [ -n "$journal" ]; then
  scan() {  # label, regex, hint
    local hits; hits=$(printf '%s\n' "$journal" | grep -E "$2" | tail -5)
    if [ -z "$hits" ]; then pass "no $1"
    else fail "$1 found (last 5):" "$3"; printf '%s\n' "$hits" | cut -c1-200 | indent; fi
  }
  scan "activation script failures" \
       "Activation script snippet .* failed|Failed to run activate script|switching to system configuration .* failed" \
       "the first error above the 'snippet failed' line is the real cause"
  scan "/.bin.tmp errors" "/\\.bin\\.tmp" "see the /.bin.tmp check above"
  scan "D-Bus policy denials" "dbus-broker.*(denied|Denied)|A security policy denied" \
       "restart after repairs so the bus reloads a complete policy"
  scan "store corruption messages" "path .* was modified|hash mismatch|is not valid" \
       "run with --deep and repair the paths it lists"
else
  skip "cannot read the journal for boot $boot (need wheel/systemd-journal group or sudo)"
fi
fi

# ------------------------------------------------------------------ disk ---
section "Disk"

# df -Pk is the same on GNU and BSD; convert KiB to GiB here.
read -r size avail pct <<<"$(df -Pk /nix/store | awk 'NR==2 {printf "%d %d %s", $2/1048576, $4/1048576, $5}')"
pct=${pct%\%}
if [ "$pct" -ge 95 ] || [ "$avail" -lt 2 ]; then
  fail "/nix/store filesystem ${pct}% full (${avail}G free)" "builds and activation will fail; nix-collect-garbage"
elif [ "$pct" -ge 85 ] || [ "$avail" -lt 10 ]; then
  warn "/nix/store filesystem ${pct}% full (${avail}G free)"
else
  pass "/nix/store filesystem ${pct}% used (${avail}G free of ${size}G)"
fi

# ------------------------------------------------------------ config drift ---
if [ -n "$flake" ]; then
  section "Configuration drift"
  if [ $os = darwin ]; then
    host=${host:-$(scutil --get LocalHostName 2>/dev/null || hostname -s)}
    attr="darwinConfigurations.\"$host\".system.outPath"
  else
    host=${host:-$(hostname)}
    attr="nixosConfigurations.\"$host\".config.system.build.toplevel.outPath"
  fi
  errf=$(mktemp)
  if ! want=$(nix --extra-experimental-features 'nix-command flakes' eval --raw \
                "$flake#$attr" 2>"$errf"); then
    fail "could not evaluate $flake for $host"; tail -5 "$errf" | indent
  elif [ "$want" = "$current" ]; then
    pass "$flake#$host matches the running system"
  else
    info "$flake#$host evaluates to a different system (unapplied changes):"
    printf 'want %s\nhave %s\n' "$want" "$current" | indent
    # A flake that records its git revision in the system (e.g.
    # system.configurationRevision = self.rev or self.dirtyRev) changes with
    # every commit and every uncommitted edit to a tracked file.
    if [ -d "$flake/.git" ] && [ -n "$(git -C "$flake" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      info "the flake has uncommitted changes; if it records its git revision, that alone makes the systems differ"
    fi
  fi
  rm -f "$errf"
fi

# --------------------------------------------------------------- summary ---
printf '\n%sSummary:%s %s%d pass%s, %s%d warn%s, %s%d fail%s, %d skip\n' \
  "$c_head" "$c_off" "$c_pass" $n_pass "$c_off" "$c_warn" $n_warn "$c_off" \
  "$c_fail" $n_fail "$c_off" $n_skip
[ $n_fail -eq 0 ]
