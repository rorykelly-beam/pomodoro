# Pomodoro

A simple, configurable Pomodoro timer desktop app written in Ruby. The window uses [LibUI](https://github.com/kojix2/LibUI), which draws native controls and comes with its own prebuilt library, so you don't need Tk or any other system packages.

## Requirements

- Ruby 3.0 or newer
- Bundler

## Install and run

```bash
bundle install
bundle exec bin/pomodoro
```

### Install as a Mac app

```bash
bundle exec rake install
```

This builds `Pomodoro.app` with a timer icon and copies it to `~/Applications`. You can then open it like any other app from Launchpad, from Spotlight (⌘Space, then type "Pomodoro") or from Finder. Drag it to the Dock to keep it there. It appears in the Dock and menu bar as **Pomodoro** with its own icon.

To build the bundle without installing it, run `bundle exec rake app`. This writes it to `build/Pomodoro.app`.

The app runs this project folder with the Ruby you built it with. If you move the folder or switch Ruby versions, run `rake install` again. If the app doesn't open, check `~/Library/Logs/Pomodoro.log`.

## Settings

| Setting | Meaning |
|---|---|
| Work time (min) | Length of each focus session |
| Short break (min) | Length of each short break |
| Long break (min) | Length of each long break |
| Short breaks before long break | How many short breaks happen in each cycle before the long break (0 or more) |
| Number of long breaks | How many cycles to run; the session ends after the last long break |

With 3 short breaks and 2 long breaks, the session runs:

```
Work → Short → Work → Short → Work → Short → Work → LONG
Work → Short → Work → Short → Work → Short → Work → LONG → done
```

Click **Apply** to use new settings. This resets the session and saves the settings to `~/.pomodoro_settings.json`.

## Controls

- **Start / Pause / Resume** starts or pauses the timer
- **Skip** moves on to the next phase
- **Reset** starts the session again from the beginning

When a phase ends, the app shows a system notification and plays a sound. It uses `osascript` on macOS and `notify-send` on Linux. The remaining time also appears in the window title.

## Project layout

```
bin/pomodoro                     # launcher
assets/pomodoro.icns, .png       # app icon
lib/pomodoro/settings.rb         # settings, validation, JSON persistence
lib/pomodoro/schedule.rb         # builds the work/break sequence
lib/pomodoro/timer.rb            # countdown logic, which knows nothing about the UI
lib/pomodoro/notifier.rb         # desktop notifications
lib/pomodoro/mac_integration.rb  # sets the macOS menu bar name and Dock icon at runtime
lib/pomodoro/app_bundle.rb       # builds Pomodoro.app
lib/pomodoro/app.rb              # LibUI window
test/                            # Minitest suite
```

## Tests

```bash
bundle exec rake test
```
