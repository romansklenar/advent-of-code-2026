module Fraction exposing (Fraction, addProduct, fromInt, isUnit, isZero, negativeReciprocal, toInt)

{-| Exact fractions, whose arithmetic fails with `Unsupported` where a result is out of range.
-}

import Checked
import Puzzle exposing (Error)
import Result.Extra


{-| Top and bottom in lowest terms, the bottom positive, so equal fractions have equal parts.
-}
type Fraction
    = Fraction Int Int


fromInt : Int -> Fraction
fromInt whole =
    Fraction whole 1


toInt : Fraction -> Maybe Int
toInt (Fraction top bottom) =
    if bottom == 1 then
        Just top

    else
        Nothing


isZero : Fraction -> Bool
isZero (Fraction top _) =
    top == 0


{-| Whether it is 1 or -1.
-}
isUnit : Fraction -> Bool
isUnit (Fraction top bottom) =
    abs top == 1 && bottom == 1


{-| `addProduct a b sum` is `sum + a * b`.
-}
addProduct : Fraction -> Fraction -> Fraction -> Result Error Fraction
addProduct a b sum =
    Result.andThen (add sum) (multiply a b)


{-| Divides by the common divisors first, so only a result that is itself out of range is refused.
-}
multiply : Fraction -> Fraction -> Result Error Fraction
multiply (Fraction topA bottomA) (Fraction topB bottomB) =
    let
        divisorA =
            commonDivisor topA bottomB

        divisorB =
            commonDivisor topB bottomA
    in
    Result.map2 Fraction
        (Checked.mul (Checked.floorDiv topA divisorA) (Checked.floorDiv topB divisorB))
        (Checked.mul (Checked.floorDiv bottomA divisorB) (Checked.floorDiv bottomB divisorA))


add : Fraction -> Fraction -> Result Error Fraction
add (Fraction topA bottomA) (Fraction topB bottomB) =
    let
        shared =
            commonDivisor bottomA bottomB

        scaleA =
            Checked.floorDiv bottomB shared

        scaleB =
            Checked.floorDiv bottomA shared

        reduce top =
            -- Only a divisor of `shared` can be left in both the new top and the common bottom.
            let
                divisor =
                    commonDivisor top shared
            in
            Checked.mul (Checked.floorDiv bottomA divisor) scaleA
                |> Result.map (Fraction (Checked.floorDiv top divisor))
    in
    Result.map2 Checked.add (Checked.mul topA scaleA) (Checked.mul topB scaleB)
        |> Result.Extra.join
        |> Result.andThen reduce


{-| -1 / fraction, for a fraction other than zero.
-}
negativeReciprocal : Fraction -> Fraction
negativeReciprocal (Fraction top bottom) =
    if top < 0 then
        Fraction bottom -top

    else
        Fraction -bottom top


{-| The greatest common divisor of any number and a positive one; it is positive.
-}
commonDivisor : Int -> Int -> Int
commonDivisor number positive =
    case modBy positive number of
        0 ->
            positive

        rest ->
            commonDivisor positive rest
