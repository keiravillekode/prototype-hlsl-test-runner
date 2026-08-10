#include "testing.hlsl"
#include "two-fer.hlsl"

#define CASE_COUNT 3

// An absent name is represented by a length of zero.
static const uint kName[3][8] = {
    {
        0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        65, 108, 105, 99, 101, 0, 0, 0
    },
    {
        66, 111, 98, 0, 0, 0, 0, 0
    }
};

static const uint kNameLength[3] = {
    0, 5, 3
};

static const uint kExpected[3][32] = {
    {
        79, 110, 101, 32, 102, 111, 114, 32, 121, 111, 117, 44, 32, 111, 110, 101, 32, 102,
        111, 114, 32, 109, 101, 46, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        79, 110, 101, 32, 102, 111, 114, 32, 65, 108, 105, 99, 101, 44, 32, 111, 110, 101,
        32, 102, 111, 114, 32, 109, 101, 46, 0, 0, 0, 0, 0, 0
    },
    {
        79, 110, 101, 32, 102, 111, 114, 32, 66, 111, 98, 44, 32, 111, 110, 101, 32, 102,
        111, 114, 32, 109, 101, 46, 0, 0, 0, 0, 0, 0, 0, 0
    }
};

static const uint kExpectedLength[3] = {
    24, 26, 24
};

TEST_MAIN(caseIndex, CASE_COUNT)
{
    uint result[RESULT_MAX];
    uint length = TwoFer(kName[caseIndex], kNameLength[caseIndex], result);

    TextClear(caseIndex);
    for (uint i = 0; i < length && i < RESULT_MAX; ++i)
        TextActual(caseIndex, i, result[i]);
    for (uint j = 0; j < kExpectedLength[caseIndex]; ++j)
        TextExpected(caseIndex, j, kExpected[caseIndex][j]);

    AssertText(caseIndex, length, kExpectedLength[caseIndex]);
}
