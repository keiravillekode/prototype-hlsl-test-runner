#!/usr/bin/env bash

# Synopsis:
# Benchmark the test runner Docker image.
# Each run will clean the test directory being used to prevent previous runs from affecting the results.

# Environment:
# SKIP_DOCKER_BUILD: if set, skip building the Docker image

# Output:
# Outputs performance metrics.

# Example:
# ./bin/benchmark-in-docker.sh

set -euo pipefail

die() { echo "$*" >&2; exit 1; }

required_tool() {
    command -v "${1}" >/dev/null 2>&1 ||
        die "${1} is required but not installed. Please install it and make sure it's in your PATH."
}

required_tool docker
required_tool hyperfine

if [[ -z "${SKIP_DOCKER_BUILD:-}" ]]; then
    docker build --rm -t exercism/hlsl-test-runner .
else
    echo "Skipping docker build because SKIP_DOCKER_BUILD is set."
fi

# Fixture directories are not named for their exercise -- see bin/run-tests.sh
# -- so each command is spelled out rather than driven by a parameter list.
commands=()
for test_dir in tests/*/; do
    test_dir="${test_dir%/}"
    for shader in "${test_dir}"/*_test.hlsl; do
        [[ -f "${shader}" ]] || continue
        shader="${shader##*/}"
        commands+=("SKIP_DOCKER_BUILD=true bin/run-in-docker.sh ${shader%_test.hlsl} ${test_dir} ${test_dir}")
        break
    done
done

(( ${#commands[@]} )) || die "no benchmarkable fixtures under tests/"

# `git clean -xdfq tests` would be the obvious cleanup, but it also deletes
# fixtures that have not been committed yet. Only the generated file needs to go.
hyperfine --prepare 'rm -f tests/*/results.json' "${commands[@]}"
