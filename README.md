<div align="center">
    <img height="200px" src="https://upload.wikimedia.org/wikipedia/commons/8/85/Kharkiv_Polytechnic_Institute.jpg?20150321192409"/>
</div>

# LaTeX Report Template for Students of KhPI

[![en](https://img.shields.io/badge/lang-en-red.svg)](README.md)
[![ua](https://img.shields.io/badge/lang-ua-yellow.svg)](README.ua.md)

Create academic reports using a shared LaTeX template, personal profiles, and report-specific content.

## Requirements

Both modes require [`just`](https://just.systems/) **1.55 or newer**, Bash, and GNU coreutils (`realpath -m`, `mkdir`, `cp`).

- **Docker (recommended):** Docker with Docker Compose.
- **Local:** XeLaTeX, the packages used in `src/base/preambule.tex`, and **Times New Roman**. The template needs a Unicode-capable engine, not pdfLaTeX.

## Commands

Run from this directory or any directory inside it:

```bash
just                              # Docker build using configured defaults
just build templates/lab           # Select a report
just build templates/lab default   # Select a report and profile
just rebuild                      # Rebuild the Docker image and report
just build-local                  # Use the local LaTeX installation
just new my_report                 # Create a clean report under REPORTS_DIR
just --list                       # Show commands
```

`rebuild` and `build-local` accept the same optional report/profile arguments as `build`. From elsewhere, use `just --justfile /path/to/LaTeX-reports/justfile`.

By default, the sample PDF is written to `output/templates/lab.pdf`; intermediate files remain in `build/`. Directories are created automatically. Failed compilation returns an error and does not replace the final PDF. Each command runs the compiler once; rerun if LaTeX requests another pass for references or contents.

### Creating a report

`just new <name>` copies the clean `src/reports/templates/default/` starter into `<REPORTS_DIR>/<name>/`. It creates `main.tex`, editable `settings.tex` with the report name as its default title, and `assets/`. The starter has Ukrainian goal, task, execution, and conclusion sections, with no example results, images, or code dependencies.

Generation does not require Docker or LaTeX and does not change the configured default report. Build it with `just build <name>`. Existing destinations, including files and symlinks, are never overwritten. Nested names and spaces are supported; absolute names, `.`/`..` components, TeX path delimiters (`%`, `{`, `}`, `\`), and newlines are rejected. Symlink traversal outside `REPORTS_DIR` is also rejected.

The original `templates/lab` demonstration remains available separately.

## Configuration

The bundled sample needs no configuration file. To customize defaults:

```bash
cp .reports.example .reports
```

`.reports` is a **dotenv file**, not a shell script or Make include:

```dotenv
REPORT=templates/lab
PROFILE=default

# Optional external content and final PDFs:
# REPORTS_DIR="./my reports"
# PROFILES_DIR=./profiles
# CODE_DIR=./code
# OUTPUT_DIR=./pdfs
```

The first existing file is loaded:

1. `LaTeX-reports/.reports`
2. `.reports` in its immediate parent directory
3. Neither exists: use internal defaults

Files are not merged. More distant ancestors and legacy `.env` files are not loaded. Recipe arguments override `REPORT` and `PROFILE`; existing environment variables override `.reports`.

Relative configured paths are based on the selected `.reports` file's directory, regardless of invocation directory. Without a config file, relative environment paths are based on this repository. Unset path defaults always refer to this repository, even with a parent config file. Quote dotenv values containing spaces.

### Public variables

| Variable | Purpose | Default |
| --- | --- | --- |
| `REPORT` | Directory under `REPORTS_DIR`; also the PDF name, including subdirectories | `templates/lab` |
| `PROFILE` | Directory under `PROFILES_DIR` | `default` |
| `REPORTS_DIR` | Reports root; each report has `main.tex`, optionally `settings.tex` and `assets/` | `<repository>/src/reports` |
| `PROFILES_DIR` | Profiles root; each profile has `profile.tex` | `<repository>/src/profiles` |
| `CODE_DIR` | Source-code listings root, available as `\codeDirectory` | `<repository>/src/code` |
| `OUTPUT_DIR` | Finished PDFs: `<OUTPUT_DIR>/<REPORT>.pdf` | `<repository>/output` |

`REPORT` and `PROFILE` must be relative directory names without `.` or `..` components. Nested names and spaces are supported. Avoid TeX-special characters such as `%`, `{`, `}`, and backslashes in paths and names.

### Advanced overrides

Normally these do not need to appear in `.reports`:

| Variable | Purpose | Default |
| --- | --- | --- |
| `BUILD_DIR` | Intermediate files; mounted at `/build` in Docker | `<repository>/build` |
| `LATEX_ENGINE` | Compiler executable name or path in the selected build environment | `xelatex` |
| `LATEX_FLAGS` | Whitespace-separated arguments; no shell evaluation or embedded shell quoting | `-interaction=nonstopmode -halt-on-error` |
| `DOCKER_DEFAULT_PLATFORM` | Docker platform; ignored locally | `linux/amd64` |

Template location and entry point (`src/main.tex`) are internal, not configuration options. `TEMPLATE_DIR` is passed internally to Compose. Report/profile selection and settings generation stay on the host; Compose receives the required computed paths and compiler settings.

Do not run builds concurrently: they share `src/settings.tex` and, by default, `build/`.

### Personal details

Edit `src/profiles/default/profile.tex`, or add a profile under your `PROFILES_DIR`. It contains student name/group, variant, teacher, subject, department, and title settings. Preserve existing command spellings, including `\tacherPosition` and `\tacherFullName`.

Report-specific settings go in `<REPORTS_DIR>/<REPORT>/settings.tex`; the default profile loads this file if present. Content goes in the same directory's `main.tex`. Use `\assetsDirectory` for images and `\codeDirectory` for listings.

`src/settings.tex` is generated; do not edit it manually. Local builds generate host paths; Docker uses `/reports`, `/profiles`, and `/code`. In external profiles, change `\newcommand{\reportBaseDirectory}{...}` and `\newcommand{\codeDirectory}{...}` to `\providecommand` so generated paths take precedence.

## Migrating from Make

Replace `make` with `just`, `make rebuild` with `just rebuild`, and `make build_locale` with `just build-local`. The old `build` target only compiled; `just build` also copies the final PDF.

Use `.reports.example` instead of `.env.template` and manually translate your own `.env` to `.reports`. Remove Make operators such as `?=`; use `KEY=value`. Existing `.env` files are left untouched and are not loaded.

| Old variable | Replacement |
| --- | --- |
| `REPORT`, `PROFILE` | Unchanged |
| `REPORTS_FOLDER`, `PROFILES_FOLDER`, `CODE_FOLDER` | `REPORTS_DIR`, `PROFILES_DIR`, `CODE_DIR` |
| `BUILD_FOLDER` | `BUILD_DIR` (optional) |
| `BUILDS_FOLDER` | `OUTPUT_DIR` |
| `LATEX_PROGRAM`, `LATEX_ARGS` | `LATEX_ENGINE`, `LATEX_FLAGS` (optional) |
| `SRC_FOLDER`, `MAIN_FILE` | Removed; template paths are internal |
| `ENV_FILE` | Removed; local-then-parent `.reports` lookup |

## Command checks

Isolated tests require Python 3 and `just`; fake compilers avoid requiring Docker or LaTeX:

```bash
python3 -m unittest discover -s tests -v
just --fmt --check
```
