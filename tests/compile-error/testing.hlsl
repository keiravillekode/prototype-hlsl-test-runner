// testing.hlsl — the HLSL track's assertion harness.
//
// Every exercise's test shader includes this file. It gives you assertion
// helpers that record results into a buffer the test runner reads back.
//
// You do not need to edit this file, but reading it is worthwhile: it is
// ordinary HLSL, and it shows how a GPU reports structured results to the CPU.
//
// THREADING MODEL
// ---------------
// One thread handles exactly one test case. `TEST_MAIN` dispatches enough
// threads to cover every case and passes you the case index. Because no two
// threads ever touch the same result slot, none of the helpers below need
// atomics or barriers.
//
// RESULT LAYOUT
// -------------
// Results live in a flat `RWStructuredBuffer<uint>`, not a struct. HLSL struct
// packing rules and the host's C++ struct layout are two different things, and
// keeping them in sync is a recurring source of silent corruption. A flat array
// of 32-bit words has exactly one interpretation on both sides, so we use that
// and store floats via `asuint`.
//
// Each case occupies TEST_STRIDE words:
//
//   [ 0]      status    0 = not run, 1 = pass, 2 = fail
//   [ 1]      kind      TEST_KIND_*
//   [ 2]      count     components used (numeric), or characters (text)
//   [ 3]      tolerance float bit pattern, for TEST_KIND_FLOAT only
//   [ 4.. 7]  actual    up to 4 components, bit patterns
//   [ 8..11]  expected  up to 4 components, bit patterns
//   [12..75]  actual text,   one character per word
//   [76..139] expected text, one character per word

#ifndef EXERCISM_TESTING_HLSL
#define EXERCISM_TESTING_HLSL

#define TEST_TEXT_MAX 64
#define TEST_STRIDE   140

#define TEST_STATUS_NOT_RUN 0u
#define TEST_STATUS_PASS    1u
#define TEST_STATUS_FAIL    2u

#define TEST_KIND_BOOL  0u
#define TEST_KIND_UINT  1u
#define TEST_KIND_INT   2u
#define TEST_KIND_FLOAT 3u
#define TEST_KIND_TEXT  4u

RWStructuredBuffer<uint> gResults : register(u0);

// ---------------------------------------------------------------------------
// Internal plumbing
// ---------------------------------------------------------------------------

uint _TestBase(uint caseIndex) { return caseIndex * TEST_STRIDE; }

void _TestWriteHeader(uint caseIndex, uint kind, uint count, bool ok)
{
    uint b = _TestBase(caseIndex);
    gResults[b + 0] = ok ? TEST_STATUS_PASS : TEST_STATUS_FAIL;
    gResults[b + 1] = kind;
    gResults[b + 2] = count;
    gResults[b + 3] = 0u;
}

void _TestWriteValues(uint caseIndex, uint4 actual, uint4 expected)
{
    uint b = _TestBase(caseIndex);
    gResults[b + 4] = actual.x;
    gResults[b + 5] = actual.y;
    gResults[b + 6] = actual.z;
    gResults[b + 7] = actual.w;
    gResults[b + 8] = expected.x;
    gResults[b + 9] = expected.y;
    gResults[b + 10] = expected.z;
    gResults[b + 11] = expected.w;
}

// ---------------------------------------------------------------------------
// Scalar and vector assertions
// ---------------------------------------------------------------------------

void AssertBool(uint caseIndex, bool actual, bool expected)
{
    _TestWriteHeader(caseIndex, TEST_KIND_BOOL, 1u, actual == expected);
    _TestWriteValues(caseIndex, uint4(actual ? 1u : 0u, 0, 0, 0),
                                uint4(expected ? 1u : 0u, 0, 0, 0));
}

void AssertUint(uint caseIndex, uint actual, uint expected)
{
    _TestWriteHeader(caseIndex, TEST_KIND_UINT, 1u, actual == expected);
    _TestWriteValues(caseIndex, uint4(actual, 0, 0, 0), uint4(expected, 0, 0, 0));
}

void AssertInt(uint caseIndex, int actual, int expected)
{
    _TestWriteHeader(caseIndex, TEST_KIND_INT, 1u, actual == expected);
    _TestWriteValues(caseIndex, uint4(asuint(actual), 0, 0, 0),
                                uint4(asuint(expected), 0, 0, 0));
}

// Floating point is always compared with a tolerance. Students run these tests
// on their own GPU while CI runs them on a CPU software rasterizer, and the two
// are not required to agree bit for bit.
void AssertFloat(uint caseIndex, float actual, float expected, float tolerance)
{
    bool ok = abs(actual - expected) <= tolerance;
    _TestWriteHeader(caseIndex, TEST_KIND_FLOAT, 1u, ok);
    gResults[_TestBase(caseIndex) + 3] = asuint(tolerance);
    _TestWriteValues(caseIndex, uint4(asuint(actual), 0, 0, 0),
                                uint4(asuint(expected), 0, 0, 0));
}

void AssertFloat2(uint caseIndex, float2 actual, float2 expected, float tolerance)
{
    bool ok = all(abs(actual - expected) <= tolerance);
    _TestWriteHeader(caseIndex, TEST_KIND_FLOAT, 2u, ok);
    gResults[_TestBase(caseIndex) + 3] = asuint(tolerance);
    _TestWriteValues(caseIndex, uint4(asuint(actual), 0, 0),
                                uint4(asuint(expected), 0, 0));
}

void AssertFloat3(uint caseIndex, float3 actual, float3 expected, float tolerance)
{
    bool ok = all(abs(actual - expected) <= tolerance);
    _TestWriteHeader(caseIndex, TEST_KIND_FLOAT, 3u, ok);
    gResults[_TestBase(caseIndex) + 3] = asuint(tolerance);
    _TestWriteValues(caseIndex, uint4(asuint(actual), 0),
                                uint4(asuint(expected), 0));
}

void AssertFloat4(uint caseIndex, float4 actual, float4 expected, float tolerance)
{
    bool ok = all(abs(actual - expected) <= tolerance);
    _TestWriteHeader(caseIndex, TEST_KIND_FLOAT, 4u, ok);
    gResults[_TestBase(caseIndex) + 3] = asuint(tolerance);
    _TestWriteValues(caseIndex, asuint(actual), asuint(expected));
}

// ---------------------------------------------------------------------------
// Text assertions
//
// HLSL has no string type. Text is a run of character codes, and exercises that
// deal in text take and return buffers of them. Build up the two sides with
// TextActual/TextExpected, then call AssertText to compare and record.
//
//   TextClear(i);
//   for (uint c = 0; c < n; ++c) TextActual(i, c, result[c]);
//   for (uint c = 0; c < m; ++c) TextExpected(i, c, wanted[c]);
//   AssertText(i, n, m);
// ---------------------------------------------------------------------------

void TextClear(uint caseIndex)
{
    uint b = _TestBase(caseIndex);
    for (uint c = 0; c < TEST_TEXT_MAX; ++c)
    {
        gResults[b + 12 + c] = 0u;
        gResults[b + 12 + TEST_TEXT_MAX + c] = 0u;
    }
}

void TextActual(uint caseIndex, uint charIndex, uint character)
{
    if (charIndex < TEST_TEXT_MAX)
        gResults[_TestBase(caseIndex) + 12 + charIndex] = character;
}

void TextExpected(uint caseIndex, uint charIndex, uint character)
{
    if (charIndex < TEST_TEXT_MAX)
        gResults[_TestBase(caseIndex) + 12 + TEST_TEXT_MAX + charIndex] = character;
}

void AssertText(uint caseIndex, uint actualLength, uint expectedLength)
{
    uint b = _TestBase(caseIndex);
    bool ok = actualLength == expectedLength;
    for (uint c = 0; c < TEST_TEXT_MAX; ++c)
    {
        if (c >= actualLength) break;
        if (gResults[b + 12 + c] != gResults[b + 12 + TEST_TEXT_MAX + c]) ok = false;
    }
    _TestWriteHeader(caseIndex, TEST_KIND_TEXT, actualLength, ok);
    _TestWriteValues(caseIndex, uint4(actualLength, 0, 0, 0),
                                uint4(expectedLength, 0, 0, 0));
}

// ---------------------------------------------------------------------------
// Entry point
//
// Exercises write:
//
//   TEST_MAIN(caseIndex, CASE_COUNT)
//   {
//       ... assertions on caseIndex ...
//   }
//
// which expands to a compute entry point that runs one thread per case and
// retires the threads that have no case to handle.
// ---------------------------------------------------------------------------

#define TEST_MAIN(caseIndexName, caseCount)          \
    void _RunCase(uint caseIndexName);               \
    [numthreads(64, 1, 1)]                           \
    void main(uint3 _tid : SV_DispatchThreadID)      \
    {                                                \
        if (_tid.x >= (uint)(caseCount)) return;     \
        _RunCase(_tid.x);                            \
    }                                                \
    void _RunCase(uint caseIndexName)

#endif // EXERCISM_TESTING_HLSL
