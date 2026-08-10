// A concept exercise's solution: one function per task in the instructions.

uint ExpectedMinutesInOven()
{
    return 40;
}

uint RemainingMinutesInOven(uint actualMinutes)
{
    return ExpectedMinutesInOven() - actualMinutes;
}

uint PreparationTime(uint layers)
{
    // deliberately wrong: a layer takes two minutes, not three
    return layers * 3;
}
