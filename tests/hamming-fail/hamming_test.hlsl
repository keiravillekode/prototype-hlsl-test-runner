#include "testing.hlsl"
#include "hamming.hlsl"

#define CASE_COUNT 9

static const uint kLeft[9][16] = {
    {
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        65, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        71, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        71, 71, 65, 67, 84, 71, 65, 65, 65, 84, 67, 84, 71, 0, 0, 0
    },
    {
        71, 71, 65, 67, 71, 71, 65, 84, 84, 67, 84, 71, 0, 0, 0, 0
    },
    {
        65, 65, 84, 71, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        65, 84, 65, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        71, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    }
};

static const uint kLeftLength[9] = {
    0, 1, 1, 13, 12, 4, 3, 0, 1
};

static const uint kRight[9][16] = {
    {
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        65, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        84, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        71, 71, 65, 67, 84, 71, 65, 65, 65, 84, 67, 84, 71, 0, 0, 0
    },
    {
        65, 71, 71, 65, 67, 71, 71, 65, 84, 84, 67, 84, 0, 0, 0, 0
    },
    {
        65, 65, 65, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        65, 71, 84, 71, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        71, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    },
    {
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    }
};

static const uint kRightLength[9] = {
    0, 1, 1, 13, 12, 3, 4, 1, 0
};

// -1 stands for the specification's error cases, which all describe
// strands that cannot be compared.
static const int kExpected[9] = {
    0, 0, 1, 0, 9, -1, -1, -1, -1
};

TEST_MAIN(caseIndex, CASE_COUNT)
{
    int actual = Distance(kLeft[caseIndex],  kLeftLength[caseIndex],
                          kRight[caseIndex], kRightLength[caseIndex]);

    AssertInt(caseIndex, actual, kExpected[caseIndex]);
}
