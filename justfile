set minimum-version := "1.55.0"
set positional-arguments
# Restrict lookup to this checkout and its immediate parent; never load .env.
set dotenv-command := "if [ -f .reports ]; then cat .reports; elif [ -f ../.reports ]; then cat ../.reports; fi"

report := env("REPORT", "templates/lab")
profile := env("PROFILE", "default")

# Build the configured report with Docker.
default: (build report profile)

# Build a report with Docker, optionally choosing its report and profile.
build report=report profile=profile: (_build "docker" report profile)

# Rebuild the Docker image and compile a report.
rebuild report=report profile=profile: (_build "rebuild" report profile)

# Compile a report using the locally installed LaTeX engine.
build-local report=report profile=profile: (_build "local" report profile)

# Create a clean report under REPORTS_DIR without overwriting existing content.
new name:
    #!/usr/bin/env bash
    set -euo pipefail
    name=$1
    project_dir=$PWD
    config_dir=$project_dir
    if [[ ! -f .reports && -f ../.reports ]]; then
        config_dir=$(cd .. && pwd -P)
    fi
    case "$name" in
        ""|/*|.|..|../*|*/../*|*/..|./*|*/./*|*/.)
            echo "Report name must be relative without . or .. components." >&2
            exit 1
            ;;
        *'%'*|*'{'*|*'}'*|*\\*|*$'\n'*|*$'\r'*)
            echo "Report name must not contain TeX path delimiters or newlines." >&2
            exit 1
            ;;
    esac
    reports_dir=${REPORTS_DIR:-$project_dir/src/reports}
    [[ "$reports_dir" = /* ]] || reports_dir="$config_dir/$reports_dir"
    reports_dir=$(realpath -m -- "$reports_dir")
    if [[ -e "$reports_dir/$name" || -L "$reports_dir/$name" ]]; then
        echo "Report destination already exists: $reports_dir/$name" >&2
        exit 1
    fi
    destination=$(realpath -m -- "$reports_dir/$name")
    case "$destination" in
        "$reports_dir"/*) ;;
        *)
            echo "Report destination must stay inside REPORTS_DIR." >&2
            exit 1
            ;;
    esac
    mkdir -p -- "$(dirname "$destination")"
    # mkdir is intentionally non-recursive here: an existing destination must fail.
    mkdir -- "$destination"
    cp -R -- "$project_dir/src/reports/templates/default/." "$destination/"
    settings=$(< "$destination/settings.tex")
    printf '%s\n' "${settings//REPORT_NAME/"$name"}" > "$destination/settings.tex"
    printf 'Created report: %s\n' "$destination"

[private]
_build mode report profile:
    #!/usr/bin/env bash
    set -euo pipefail
    mode=$1
    report=$2
    profile=$3
    project_dir=$PWD
    config_dir=$project_dir
    if [[ ! -f .reports && -f ../.reports ]]; then
        config_dir=$(cd .. && pwd -P)
    fi

    resolve() {
        local path=$1
        [[ "$path" = /* ]] || path="$config_dir/$path"
        realpath -m -- "$path"
    }

    for selection in "$report" "$profile"; do
        case "$selection" in
            ""|/*|.|..|../*|*/../*|*/..|./*|*/./*|*/.)
                echo "Report and profile must be relative directory names without . or .. components." >&2
                exit 1
                ;;
        esac
    done

    REPORTS_DIR=$(resolve "${REPORTS_DIR:-$project_dir/src/reports}")
    PROFILES_DIR=$(resolve "${PROFILES_DIR:-$project_dir/src/profiles}")
    CODE_DIR=$(resolve "${CODE_DIR:-$project_dir/src/code}")
    BUILD_DIR=$(resolve "${BUILD_DIR:-$project_dir/build}")
    OUTPUT_DIR=$(resolve "${OUTPUT_DIR:-$project_dir/output}")
    LATEX_ENGINE=${LATEX_ENGINE:-xelatex}
    LATEX_FLAGS=${LATEX_FLAGS--interaction=nonstopmode -halt-on-error}
    if [[ "$mode" = local && "$LATEX_ENGINE" = */* ]]; then
        LATEX_ENGINE=$(resolve "$LATEX_ENGINE")
    fi

    for input in "$REPORTS_DIR/$report/main.tex" "$PROFILES_DIR/$profile/profile.tex"; do
        if [[ ! -f "$input" ]]; then
            echo "Required input not found: $input" >&2
            exit 1
        fi
    done
    if [[ ! -d "$CODE_DIR" ]]; then
        echo "Code directory not found: $CODE_DIR" >&2
        exit 1
    fi
    mkdir -p -- "$BUILD_DIR" "$(dirname "$OUTPUT_DIR/$report.pdf")"

    if [[ "$mode" = local ]]; then
        reports_path=$REPORTS_DIR
        profiles_path=$PROFILES_DIR
        code_path=$CODE_DIR
    else
        reports_path=/reports
        profiles_path=/profiles
        code_path=/code
    fi
    {
        printf '\\newcommand{\\reportBaseDirectory}{\\detokenize{%s}}\n' "$reports_path"
        printf '\\newcommand{\\codeDirectory}{\\detokenize{%s}}\n' "$code_path"
        printf '\\newcommand{\\reportDirectory}{\\reportBaseDirectory/\\detokenize{%s}}\n' "$report"
        printf '\\input{\\detokenize{%s/%s/profile.tex}}\n' "$profiles_path" "$profile"
    } > "$project_dir/src/settings.tex"

    if [[ "$mode" = local ]]; then
        read -r -a flags <<< "$LATEX_FLAGS"
        cd "$project_dir/src"
        "$LATEX_ENGINE" "${flags[@]}" "-output-directory=$BUILD_DIR" main.tex
    else
        export TEMPLATE_DIR="$project_dir/src"
        export REPORTS_DIR PROFILES_DIR CODE_DIR BUILD_DIR LATEX_ENGINE LATEX_FLAGS
        export DOCKER_DEFAULT_PLATFORM="${DOCKER_DEFAULT_PLATFORM:-linux/amd64}"
        compose=(docker compose --env-file /dev/null -f "$project_dir/containers/docker-compose.yml")
        if [[ "$mode" = rebuild ]]; then
            "${compose[@]}" run --build --rm texlive
        else
            "${compose[@]}" run --rm texlive
        fi
    fi

    cp -- "$BUILD_DIR/main.pdf" "$OUTPUT_DIR/$report.pdf"
    printf 'PDF: %s\n' "$OUTPUT_DIR/$report.pdf"
