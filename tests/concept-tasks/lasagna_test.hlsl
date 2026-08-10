#include "testing.hlsl"
#include "lasagna.hlsl"

#define CASE_COUNT 4

static const uint kInput[4] = { 0, 30, 40, 3 };
static const uint kExpected[4] = { 40, 10, 0, 6 };

TEST_MAIN(caseIndex, CASE_COUNT)
{
    uint actual;

    if (caseIndex == 0)
        actual = ExpectedMinutesInOven();
    else if (caseIndex == 3)
        actual = PreparationTime(kInput[caseIndex]);
    else
        actual = RemainingMinutesInOven(kInput[caseIndex]);

    AssertUint(caseIndex, actual, kExpected[caseIndex]);
}
