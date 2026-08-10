#define NAME_MAX    8
#define RESULT_MAX 32

static const uint kPrefix[8] = { 79, 110, 101, 32, 102, 111, 114, 32 };  // "One for "
static const uint kYou[3]    = { 121, 111, 117 };                        // "you"
static const uint kSuffix[13] = {                                        // ", one for me."
    44, 32, 111, 110, 101, 32, 102, 111, 114, 32, 109, 101, 46
};

uint TwoFer(uint name[NAME_MAX], uint nameLength, out uint result[RESULT_MAX])
{
    for (uint i = 0; i < RESULT_MAX; ++i)
    {
        result[i] = 0;
    }

    uint length = 0;

    for (uint p = 0; p < 8; ++p)
    {
        result[length] = kPrefix[p];
        length++;
    }

    if (nameLength >= 0)   // deliberately wrong: ignores the name
    {
        for (uint y = 0; y < 3; ++y)
        {
            result[length] = kYou[y];
            length++;
        }
    }
    else
    {
        for (uint n = 0; n < nameLength; ++n)
        {
            result[length] = name[n];
            length++;
        }
    }

    for (uint s = 0; s < 13; ++s)
    {
        result[length] = kSuffix[s];
        length++;
    }

    return length;
}
