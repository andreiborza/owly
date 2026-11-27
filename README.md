<p align="center">
  <img src="icon/AppIcon.png" width="128" alt="Owly app icon: a lilac owl on a branch at night">
</p>

<h1 align="center">Owly</h1>

<p align="center">A macOS menu bar app that keeps your system awake.</p>

## What it does

- Click the owl in the menu bar to turn Owly on or off. When Owly is on, your system does not sleep.
- You can lock the screen or close the lid, and your tasks continue to run. The screen saver and the automatic lock work as usual.
- Owly can turn on at the start of your working hours and off at the end. Set the hours in Settings.
- When you quit Owly, your system can sleep again.

## Sudoers rule

Owly uses `pmset disablesleep`, which needs root rights. The first time that you turn Owly on, macOS asks for your administrator password, and Owly installs the file `/etc/sudoers.d/nosleep` with this rule:

```
<your user> ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 0, /usr/bin/pmset disablesleep 1
```

> [!WARNING]
> The rule applies to your user account, not only to Owly. After the installation, each program that runs as your user can turn system sleep off or on without a password. The rule permits no other commands.

The rule stays when you quit or delete Owly. To remove it, click **Remove** in Settings > About, or run this command:

```sh
sudo rm /etc/sudoers.d/nosleep
```

Owly installs the rule again the next time that you turn it on.

## Install

1. Download `Owly.dmg` from the [latest release](https://github.com/andreiborza/owly/releases/latest) and open it.
2. Drag `Owly` to the Applications folder, then open it from there.
3. macOS blocks the first start, because Owly is not notarized by Apple. Open System Settings > Privacy & Security and click "Open Anyway".

The release is for Macs with Apple silicon and macOS 13 or later.

## Build

You need macOS 13 or later and the Swift toolchain (Xcode or the Command Line Tools).

```sh
make
open Owly.app
```

The last step of `build.sh` uploads debug symbols to Sentry. It fails if you do not have access to the Sentry project, but `Owly.app` is complete before that step.

## Privacy

Owly sends crash reports and performance data to Sentry.

## Credits

Owl image by [lluccia](https://openclipart.org/detail/270662/owl), Openclipart, CC0 1.0.
