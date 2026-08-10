#include "testing.hlsl"
#include "hsv-to-rgb.hlsl"

#define CASE_COUNT 11

// Floating point results are compared with a tolerance; see docs/TESTS.md.
#define TOLERANCE 1e-4

// Hue is given in turns: 0 is red, 1/3 green, 2/3 blue.
static const float3 kHsv[11] = {
    float3(0.3, 0.0, 0.5), float3(0.6, 1.0, 0.0), float3(0.0, 1.0, 1.0),
    float3(0.3333333333333333, 1.0, 1.0), float3(0.6666666666666666, 1.0, 1.0),
    float3(0.16666666666666666, 1.0, 1.0), float3(0.5, 1.0, 1.0), float3(0.8333333333333334,
    1.0, 1.0), float3(0.0, 0.5, 1.0), float3(0.3333333333333333, 1.0, 0.5), float3(0.08,
    1.0, 1.0)
};

static const float3 kExpected[11] = {
    float3(0.5, 0.5, 0.5), float3(0.0, 0.0, 0.0), float3(1.0, 0.0, 0.0), float3(0.0, 1.0,
    0.0), float3(0.0, 0.0, 1.0), float3(1.0, 1.0, 0.0), float3(0.0, 1.0, 1.0), float3(1.0,
    0.0, 1.0), float3(1.0, 0.5, 0.5), float3(0.0, 0.5, 0.0), float3(1.0, 0.48, 0.0)
};

TEST_MAIN(caseIndex, CASE_COUNT)
{
    AssertFloat3(caseIndex, HsvToRgb(kHsv[caseIndex]), kExpected[caseIndex], TOLERANCE);
}
