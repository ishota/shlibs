# shlibs

A collection of reusable **POSIX-compliant shell script libraries** (`sh`) with a minimal and extensible structure.  
Includes a `bin/` directory for executable scripts and a `lib/` directory for modular functions.

## Features

- **POSIX `sh` compatible** — works in `bash`, `zsh`, `dash`, `ksh`, and more.
- **Modular structure** — load only the functions you need via `lib_use`.
- **Core utilities** — strict mode, logging, error handling, dependency checks.
- **`init.sh` helper** — easily add/remove `bin/` to/from your `PATH` (temporary or persistent).

## Quick Start

### 1. Clone this repository
```sh
git clone https://github.com/<your-username>/shlibs.git
cd shlibs
```

### 2. Add bin/ to your PATH
For the current shell session only
```sh
. ./init.sh
```

Persistently (adds a managed block to your shell profile)
```sh
. ./init.sh persist
```

Remove persistent entry
```sh
. ./init.sh remove
```

Check status
```sh
. /init.sh status
```
> **Tip:** Run with a leading `.` (dot) to apply changes to the **current shell** immediately.  
> Example: `. ./init.sh persist`

## License
MIT License - Feel free to use, modify, and distribute.

## Author
Shota Ishikawa
