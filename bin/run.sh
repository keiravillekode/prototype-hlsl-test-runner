#!/usr/bin/env bash

# Synopsis:
# Run the test runner on a solution.
#
# Compiles the student's solution together with the exercise's test shader,
# executes it as a Vulkan compute shader, and writes results.json.

# Arguments:
# $1: exercise slug
# $2: path to solution folder
# $3: path to output directory

# Output:
# Writes the test results to a results.json file in the passed-in output directory.
# The test results are formatted according to the specifications at https://github.com/exercism/docs/blob/main/building/tooling/test-runners/interface.md

# Example:
# ./bin/run.sh two-fer path/to/solution/folder/ path/to/output/directory/

# Failures are results to report, not runner failures, so this script handles
# them itself and always exits 0. Only an unhandled bug should leave non-zero.
set -uo pipefail

# gawk renders text assertions with %c, which only produces valid UTF-8 for
# code points above 127 in a UTF-8 locale. jq rejects invalid UTF-8, so an
# unset locale would turn a student's accented character into a runner error.
export LC_ALL="${LC_ALL:-C.UTF-8}"

if [[ -z "${1:-}" || -z "${2:-}" || -z "${3:-}" ]]; then
    echo "usage: ./bin/run.sh exercise-slug path/to/solution/folder/ path/to/output/directory/"
    exit 1
fi

slug="$1"
solution_dir=$(realpath "${2%/}")
output_dir=$(realpath "${3%/}")
results_file="${output_dir}/results.json"

# Overridable so the same script works in the container, in CI, and on a
# contributor's machine after bin/fetch-dxc.sh.
bin_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
dxc="${DXC:-dxc}"
hlsl_runner="${HLSL_RUNNER:-hlsl-runner}"
testing_include="${TESTING_INCLUDE:-${bin_dir}/../include}"
report_awk="${REPORT_AWK:-${bin_dir}/report.awk}"

mkdir -p "${output_dir}"

# The solution directory is read-only and dxc needs a writable directory to
# compile in, so everything is copied to /tmp first.
work_dir=$(mktemp -d)
trap 'rm -rf "${work_dir}"' EXIT

# Emits an Exercism `error` result: no test ran, so the student gets one
# message rather than a list. The interface caps this at 65535 characters.
write_error() {
    jq -n --arg message "${1:0:60000}" '{version: 3, status: "error", message: $message}' \
        > "${results_file}"
    chmod 644 "${results_file}"
    exit 0
}

test_shader="${solution_dir}/${slug}_test.hlsl"
tests_toml="${solution_dir}/.meta/tests.toml"

[[ -f "${test_shader}" ]] || write_error "Test shader not found: ${slug}_test.hlsl"
[[ -f "${tests_toml}" ]] || write_error "Test manifest not found: .meta/tests.toml"

cp -r "${solution_dir}/." "${work_dir}/"

# The exercise ships its own copy of testing.hlsl as an editor file, so the
# student can read and edit it. Overwriting it with the runner's copy means a
# modified harness cannot change the verdict.
cp "${testing_include}/testing.hlsl" "${work_dir}/testing.hlsl"

case_count=$(grep -c '^[[:space:]]*\[\[case\]\][[:space:]]*$' "${tests_toml}")
if (( case_count == 0 )); then
    write_error "Test manifest .meta/tests.toml lists no test cases."
fi

# --- Compile ---------------------------------------------------------------
# Shader Model 6.0 is the baseline: it is what DXC targets natively and what
# maps cleanly onto SPIR-V.
compile_log="${work_dir}/dxc.log"
if ! "${dxc}" -T cs_6_0 -E main -spirv -fspv-target-env=vulkan1.1 \
        -I "${work_dir}" \
        -Fo "${work_dir}/test.spv" "${work_dir}/${slug}_test.hlsl" \
        > "${compile_log}" 2>&1; then
    # Rewrite the sandbox path so students see a path they recognise.
    message=$(sed -e "s|${work_dir}/|<solution-dir>/|g" \
                  -e "s|${solution_dir}/|<solution-dir>/|g" "${compile_log}")
    write_error "Your shader did not compile.

${message}"
fi

# --- Execute ---------------------------------------------------------------
raw_json="${work_dir}/raw.json"
run_log="${work_dir}/run.log"
if ! "${hlsl_runner}" "${work_dir}/test.spv" "${case_count}" \
        > "${raw_json}" 2> "${run_log}"; then
    write_error "The shader compiled but could not be executed.

$(< "${run_log}")"
fi

# --- Report ----------------------------------------------------------------
# jq flattens the raw words into a header line plus one line per case, gawk
# turns those into one tab-separated record per case, and jq assembles the
# document. Splitting it this way keeps all JSON escaping inside jq.
#
# The redirections belong to the group rather than to the final jq: a bare
# `2> file` after a pipeline captures only the last stage's diagnostics, which
# would silently discard everything gawk has to say about a bad manifest.
report_log="${work_dir}/report.log"
if ! { jq -r '"\(.stride) \(.textMax)", (.cases[] | map(tostring) | join(" "))' "${raw_json}" \
        | gawk -f "${report_awk}" "${tests_toml}" - \
        | jq -n -R '
            [
                inputs
                | split("\t")
                | {name: (.[2] | fromjson)}
                    + (if .[3] == "" then {} else {test_code: (.[3] | fromjson)} end)
                    + {status: .[0]}
                    + (if .[1] == "" then {} else {task_id: (.[1] | tonumber)} end)
                    + (if .[4] == "" then {} else {message: .[4]} end)
            ]
            | {
                version: 3,
                status: (if all(.[]; .status == "pass") then "pass" else "fail" end),
                tests: .
              }
          '; } > "${work_dir}/results.json" 2> "${report_log}"; then
    message=$(sed -e "s|${work_dir}/|<solution-dir>/|g" \
                  -e "s|${solution_dir}/|<solution-dir>/|g" "${report_log}")
    write_error "The test runner failed to format results.

${message}"
fi

mv "${work_dir}/results.json" "${results_file}"

# mktemp gives its directory mode 700, and mv carries those permissions across.
# The tooling that reads results.json back does not necessarily run as the same
# user the container did, so make it readable regardless.
chmod 644 "${results_file}"
exit 0
