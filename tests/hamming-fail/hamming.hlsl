#define STRAND_MAX 16

int Distance(uint left[STRAND_MAX], uint leftLength,
             uint right[STRAND_MAX], uint rightLength)
{
    // deliberately wrong: the mismatched-length guard is missing

    int differences = 0;
    for (uint i = 0; i < leftLength; ++i)
    {
        if (left[i] != right[i])
        {
            differences++;
        }
    }

    return differences;
}
