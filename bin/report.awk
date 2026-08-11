#!/usr/bin/gawk -f
#
# report.awk -- turn hlsl-runner's raw result words into one record per case.
#
#   gawk -f report.awk <tests.toml> -
#
# The first file is the exercise's .meta/tests.toml, which supplies each case's
# human-readable name, its test_code, and for concept exercises its task_id.
# Standard input is hlsl-runner's output flattened by jq: a header line
# "<stride> <textMax>" followed by one line per case holding that case's raw
# 32-bit words.
#
# One tab-separated record per case is written to standard output:
#
#   <status> TAB <task_id> TAB <name> TAB <test_code> TAB <message>
#
# task_id, test_code and message are empty when they do not apply. Nothing here
# emits JSON; run.sh pipes these records through jq, which owns all the
# escaping.
#
# name and test_code are passed through as the TOML source spelled them, quotes
# and all, because a single-line TOML basic string is also a JSON string
# literal: jq decodes them with fromjson, so escape handling has exactly one
# implementation rather than one here and one there. It also keeps the records
# splittable -- an escaped \t or \n cannot be mistaken for a field or record
# separator. TOML's multi-line ("""), literal ('), and multi-line literal
# forms share neither property and are rejected rather than mangled.
#
# The word layout is defined by include/testing.hlsl and must be read
# alongside it:
#
#   [ 0]      status    0 = not run, 1 = pass, 2 = fail
#   [ 1]      kind      TEST_KIND_*
#   [ 2]      count     components used (numeric), or characters (text)
#   [ 3]      tolerance float bit pattern, for TEST_KIND_FLOAT only
#   [ 4.. 7]  actual    up to 4 components, bit patterns
#   [ 8..11]  expected  up to 4 components, bit patterns
#   [12..]    actual text then expected text, textMax words each

# awk's exit jumps to the END rule rather than leaving immediately, so record
# that we are unwinding and let END re-raise the failure without second-guessing
# the counts below.
function fail(message) {
    printf "report.awk: %s\n", message > "/dev/stderr"
    failed = 1
    exit 1
}

# Return a single-line TOML basic string exactly as written, quotes included,
# ready for jq's fromjson. A literal tab is legal inside a TOML basic string but
# would split the record downstream, so it -- and only it, since TOML forbids
# every other bare control character here -- is rewritten to its escape.
function toml_string(line,   value, first, last, body) {
    value = substr(line, index(line, "=") + 1)
    sub(/^[[:space:]]+/, "", value)

    if (value ~ /^"""/ || value ~ /^'/) {
        fail("only single-line basic strings are supported, in " \
             FILENAME " line " FNR ": " value)
    }

    first = index(value, "\"")
    last = length(value)
    while (last > first && substr(value, last, 1) != "\"") {
        last--
    }
    if (first == 0 || last <= first) {
        fail("malformed string in " FILENAME " line " FNR)
    }

    body = substr(value, first, last - first + 1)
    gsub(/\t/, "\\t", body)
    return body
}

function toml_number(line,   value) {
    value = substr(line, index(line, "=") + 1)
    gsub(/[^0-9]/, "", value)
    return value
}

# Reinterpret a 32-bit word as a signed integer.
function as_int(word) {
    return word >= 2147483648 ? word - 4294967296 : word
}

# Reinterpret a 32-bit word as an IEEE 754 binary32 value and render it.
# %.6g matches what the reference Python reporter produced, so expected results
# recorded against either implementation agree.
function fmt_float(word,   sign, exponent, fraction, value) {
    sign = rshift(word, 31) ? -1 : 1
    exponent = and(rshift(word, 23), 255)
    fraction = and(word, 8388607)

    if (exponent == 255) {
        return fraction ? "nan" : (sign < 0 ? "-inf" : "inf")
    }
    if (exponent == 0) {
        value = fraction * 2 ^ -149
    } else {
        # (1 + fraction / 2^23) * 2^(exponent - 127), rearranged to keep the
        # arithmetic in integers for as long as possible.
        value = (8388608 + fraction) * 2 ^ (exponent - 150)
    }
    return sprintf("%.6g", sign * value)
}

# Render a run of character codes. Control characters, DEL, unpaired surrogates
# and anything outside Unicode are escaped: printing them raw would either
# corrupt the report or produce invalid UTF-8 that jq would reject downstream.
# Escaping the control range also keeps a tab or newline out of the record
# separators used below.
function decode_text(first, length_,   i, word, out) {
    out = ""
    for (i = 0; i < length_; i++) {
        word = $(first + i) + 0
        if (word < 32 || word == 127 || (word >= 55296 && word <= 57343) || word > 1114111) {
            out = out sprintf("\\x%02x", word)
        } else {
            out = out sprintf("%c", word)
        }
    }
    return out
}

# Fill in `actual` and `expected` for one case, returning any trailing note.
function describe(kind, count,   components, i) {
    if (kind == KIND_BOOL) {
        actual = $5 ? "true" : "false"
        expected = $9 ? "true" : "false"
        return ""
    }
    if (kind == KIND_UINT) {
        actual = $5 ""
        expected = $9 ""
        return ""
    }
    if (kind == KIND_INT) {
        actual = as_int($5) ""
        expected = as_int($9) ""
        return ""
    }
    if (kind == KIND_FLOAT) {
        components = count < 1 ? 1 : (count > 4 ? 4 : count)
        actual = expected = ""
        for (i = 0; i < components; i++) {
            actual = actual (i ? ", " : "") fmt_float($(5 + i))
            expected = expected (i ? ", " : "") fmt_float($(9 + i))
        }
        if (components > 1) {
            actual = "(" actual ")"
            expected = "(" expected ")"
        }
        return " (tolerance " fmt_float($4) ")"
    }
    if (kind == KIND_TEXT) {
        actual = "\"" decode_text(13, $5 > text_max ? text_max : $5) "\""
        expected = "\"" decode_text(13 + text_max, $9 > text_max ? text_max : $9) "\""
        return ""
    }

    actual = "<unknown kind " kind ">"
    expected = "<unknown>"
    return ""
}

BEGIN {
    STATUS_NOT_RUN = 0
    STATUS_PASS = 1

    KIND_BOOL = 0
    KIND_UINT = 1
    KIND_INT = 2
    KIND_FLOAT = 3
    KIND_TEXT = 4
}

# --- .meta/tests.toml ------------------------------------------------------
# A deliberately shallow parse: the file is generated, always a flat sequence
# of [[case]] tables, and only two of its keys mean anything here.

NR == FNR && /^[[:space:]]*\[\[case\]\][[:space:]]*$/ {
    named++
    task[named] = ""
    code[named] = ""
    next
}

NR == FNR && /^[[:space:]]*name[[:space:]]*=/ {
    if (named == 0) {
        fail("name outside a [[case]] table in " FILENAME " line " FNR)
    }
    name[named] = toml_string($0)
    next
}

NR == FNR && /^[[:space:]]*test_code[[:space:]]*=/ {
    if (named == 0) {
        fail("test_code outside a [[case]] table in " FILENAME " line " FNR)
    }
    code[named] = toml_string($0)
    next
}

NR == FNR && /^[[:space:]]*task_id[[:space:]]*=/ {
    if (named == 0) {
        fail("task_id outside a [[case]] table in " FILENAME " line " FNR)
    }
    task[named] = toml_number($0)
    next
}

NR == FNR {
    next
}

# --- hlsl-runner output ----------------------------------------------------

FNR == 1 {
    stride = $1
    text_max = $2
    next
}

{
    ran = FNR - 1
    if (ran > named) {
        fail("more cases were run than tests.toml names")
    }
    if (NF != stride) {
        fail("case " ran " has " NF " words, expected " stride)
    }

    if ($1 == STATUS_PASS) {
        printf "pass\t%s\t%s\t%s\t\n", task[ran], name[ran], code[ran]
        next
    }

    if ($1 == STATUS_NOT_RUN) {
        # The thread for this case never wrote a result. Almost always a shader
        # that returned early or trapped.
        printf "error\t%s\t%s\t%s\tThis test did not run. The shader may have exited early.\n",
            task[ran], name[ran], code[ran]
        next
    }

    note = describe($2, $3)
    printf "fail\t%s\t%s\t%s\tExpected %s but got %s%s\n",
        task[ran], name[ran], code[ran], expected, actual, note
}

END {
    if (failed) {
        exit 1
    }
    if (named == 0) {
        fail("no [[case]] entries found")
    }
    if (ran != named) {
        fail(named " cases are named but " ran + 0 " were run")
    }
}
