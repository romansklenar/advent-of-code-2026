module Checked exposing (add, floorDiv, limit, mul, sub)

{-| Integer arithmetic that fails instead of rounding.

An `Int` is a JavaScript number, exact only up to 2^53 - 1. Beyond that `+`, `-` and `*` round silently, and `//`, `truncate`
and all of `Bitwise` keep only the lowest 32 bits. Use this module wherever values from the input could get that far.

-}

import Puzzle exposing (Error(..))


{-| The largest exact integer, 2^53 - 1.
-}
limit : Int
limit =
    9007199254740991


add : Int -> Int -> Result Error Int
add a b =
    inRange (a + b)


sub : Int -> Int -> Result Error Int
sub a b =
    inRange (a - b)


mul : Int -> Int -> Result Error Int
mul a b =
    inRange (a * b)


{-| The quotient rounded down, exact in the whole range, where `//` is wrong beyond 2^31. It goes with `modBy`, and like `//`
it gives 0 for a divisor of 0.
-}
floorDiv : Int -> Int -> Int
floorDiv a b =
    if b == 0 then
        0

    else
        floor (toFloat a / toFloat b)


{-| A result that had to be rounded is always beyond the limit, as 2^53 itself is exact.
-}
inRange : Int -> Result Error Int
inRange n =
    if abs n <= limit then
        Ok n

    else
        Err Unsupported
