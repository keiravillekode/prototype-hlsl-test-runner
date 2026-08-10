#include "testing.hlsl"
#include "leap.hlsl"

#define CASE_COUNT 9

static const uint kYear[9] = {
    2015, 1970, 1996, 1960, 2100, 1900, 2000, 2400, 1800
};

static const bool kExpected[9] = {
    false, false, true, true, false, false, true, true, false
};

TEST_MAIN(caseIndex, CASE_COUNT)
{
    // Deliberately leaves case 3 with no recorded result.
    if (caseIndex == 3) return;

    AssertBool(caseIndex, IsLeapYear(kYear[caseIndex]), kExpected[caseIndex]);
}
