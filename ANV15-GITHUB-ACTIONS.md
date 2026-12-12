# LatSOFAudio ANV15 fork + remote build

This overlay contains the four ANV15 source files supplied for the current
work and a macOS GitHub Actions build workflow. It does not include the SOF
firmware binary.

## Fork and branch

1. Fork `https://github.com/shubhambanekar/LatSOFAudio` to your GitHub account.
2. Create a development branch named `anv15-dev` from the fork's `main` branch.
3. Copy the four files from `kext/LatSOFAudio/` in this overlay into the same
   path in the fork. Add `kext/build.sh` and
   `.github/workflows/build-latsof-audio.yml`.
4. Push or commit to `anv15-dev`. The Actions workflow then builds the kext on
   a GitHub-hosted macOS Intel runner and publishes a downloadable artifact.

## Private firmware dependency

The upstream repository's `kext/LatSOFAudio/Firmware/README.txt` says the
`sof-cml.ri` firmware is not redistributed in that repository. Do not put a
non-redistributable firmware blob in a public fork.

Recommended setup:

1. Create a separate **private** repository you control for the firmware file.
2. Put `sof-cml.ri` at the repository root (or record its relative path).
3. Create a fine-grained GitHub token restricted to that private repository
   with **Contents: read** permission.
4. In the LatSOFAudio fork, open Settings → Secrets and variables → Actions.
   Add repository secret `SOF_FIRMWARE_REPO_TOKEN` with that token.
5. Add repository variable `SOF_FIRMWARE_REPO` with `OWNER/PRIVATE-FIRMWARE-REPO`.
6. Optionally add `SOF_FIRMWARE_REF` (default `main`) and
   `SOF_FIRMWARE_PATH` (default `sof-cml.ri`).

The workflow checks out the private firmware repository only in the runner,
stages the file for the build, and uploads only the resulting kext and build
log. The firmware repository is not copied into the public source fork.

## Artifact

After a successful Actions run, open the run under Actions and download the
`LatSOFAudio-ANV15-<commit>` artifact. The artifact contains
`LatSOFAudio.kext` and the build log. The workflow does not modify EFI,
`config.plist`, or install the kext on any machine.

## Build scope

The workflow targets `macos-15-intel` because the kext is compiled for
`x86_64`. It performs compilation, bundle validation, and artifact upload;
it does not claim that the driver works on hardware until tested on the
ANV15 machine.
