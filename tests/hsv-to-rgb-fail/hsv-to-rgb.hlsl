float3 HsvToRgb(float3 hsv)
{
    float hue = hsv.x;
    float saturation = hsv.y;
    float value = hsv.z;

    // Each channel peaks at a different point around the hue wheel. Measuring
    // the distance from each peak, wrapped into a single turn, gives a triangle
    // wave per channel; clamping it produces the familiar plateaus and ramps.
    float3 offsets = float3(0.0, 1.0 / 3.0, 2.0 / 3.0);  // deliberately wrong: green and blue swapped
    float3 distances = abs(frac(hue + offsets) * 6.0 - 3.0);
    float3 ramps = saturate(distances - 1.0);

    // Saturation blends from white towards the fully saturated hue; value then
    // scales the whole thing.
    return value * lerp(1.0, ramps, saturation);
}
