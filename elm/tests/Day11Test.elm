module Day11Test exposing (suite)

import Check
import Day11
import Expect
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day11.partOne, Day11.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 11"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day11.partOne ] (example "11.txt") "3545"
            , test "part two" <|
                \_ -> Check.answer [ Day11.partTwo ] (example "11.txt") "40"
            ]
        , describe "an empty program changes nothing"
            [ test "part one" <|
                \_ -> Check.answer [ Day11.partOne ] "" "2026"
            , test "part two" <|
                \_ -> Check.answer [ Day11.partTwo ] " \n\n" "1"
            ]
        , describe "part one: conditions are strict"
            [ test "less, at the bound" <|
                \_ -> Check.answer [ Day11.partOne ] "acc = acc + 1 if acc < 2026" "2026"
            , test "less, below the bound" <|
                \_ -> Check.answer [ Day11.partOne ] "acc = acc + 1 if acc < 2027" "2027"
            , test "greater, at the bound" <|
                \_ -> Check.answer [ Day11.partOne ] "acc = 5 - acc if acc > 2026" "2026"
            , test "greater, above the bound" <|
                \_ -> Check.answer [ Day11.partOne ] "acc = 5 - acc if acc > 2025" "-2021"
            ]
        , describe "part two: locations of a single instruction"
            [ test "an addition has one" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + -5000" "1"
            , test "a subtraction has one" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = 1 - acc" "1"
            , test "none: 2026 is moved away and nothing arrives" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + 1 if acc > 2025" "0"
            , test "none: less" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + -1 if acc < 2027" "0"
            , test "two: 2026 stays and 2025 arrives" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + 1 if acc < 2026" "2"
            , test "two: 2026 stays and 2027 arrives" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + -1 if acc > 2026" "2"
            , test "two: 2026 stays and -2026 arrives" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = 0 - acc if acc < 0" "2"
            ]
        , describe "part two: folds, each of which doubles the locations"
            [ test "10" <|
                \_ -> Check.answer [ Day11.partTwo ] (folds 10) "1024"
            , test "51, too many ranges for the naive version" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day11.partTwo ] (folds 51) "2251799813685248"
            , test "the naive version stops at its limit" <|
                \_ -> Check.error [ naiveWithin 100 ] (folds 10) Unsupported
            ]
        , describe "format"
            [ test "blank lines, spaces, tabs, \\r\\n and signs" <|
                \_ ->
                    Check.answer [ Day11.partOne ]
                        "\n  acc  =\tacc + +4 if acc > -1\u{000D}\n\n acc = -0 - acc \u{000D}\n"
                        "-2030"
            , malformed "another register" "acc = b + 1"
            , malformed "another operator" "acc = acc * 2"
            , malformed "acc - X" "acc = acc - 5"
            , malformed "X + acc" "acc = 5 + acc"
            , malformed "no number" "acc = acc +"
            , malformed "a fraction" "acc = acc + 1.5"
            , malformed "no spaces" "acc = acc +5"
            , malformed "a condition of equality" "acc = acc + 1 if acc = 5"
            , malformed "a condition without a bound" "acc = acc + 1 if acc <"
            , malformed "a condition on another register" "acc = acc + 1 if b < 5"
            , malformed "a word too many" "acc = acc + 1 if acc < 5 6"
            , malformed "two instructions on a line" "acc = acc + 1 acc = acc + 1"
            , malformed "upper case" "ACC = acc + 1"
            , malformed "a no-break space" "acc = acc +\u{00A0}1"
            , malformed "a constant beyond the range" "acc = acc + 9007199254740992"
            , malformed "a bound beyond the range" "acc = acc + 1 if acc < -9007199254740992"
            , malformed "also after a value out of range" "acc = acc + 9007199254740991\nx"
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "part one reaches the largest value" <|
                \_ -> Check.answer [ Day11.partOne ] "acc = acc + 9007199254738965" "9007199254740991"
            , test "part one goes one beyond it" <|
                \_ -> Check.error [ Day11.partOne ] "acc = acc + 9007199254738966" Unsupported
            , test "part one goes beyond it and would come back" <|
                \_ -> Check.error [ Day11.partOne ] "acc = acc + 9007199254738966\nacc = acc + -9" Unsupported
            , test "part one goes beyond the smallest value" <|
                \_ -> Check.error [ Day11.partOne ] "acc = -9007199254740991 - acc" Unsupported
            , test "part two, the most locations within reach" <|
                \_ -> Check.answer [ Day11.partTwo ] "acc = acc + 4503599627368469" "1"
            , test "part two, a constant one larger" <|
                \_ -> Check.error [ Day11.partTwo ] "acc = acc + 4503599627368470" Unsupported
            , test "part two, a minuend one larger, below 0" <|
                \_ -> Check.error [ Day11.partTwo ] "acc = -4503599627368470 - acc" Unsupported
            , test "part two, one larger in two instructions" <|
                \_ -> Check.error [ Day11.partTwo ] "acc = acc + -4503599627368469\nacc = 1 - acc" Unsupported
            , test "part two, a sum beyond it on the way to an answer that fits: only the reference refuses" <|
                \_ -> Check.error [ withoutNaive Day11.partTwo ] sumOutOfRange Unsupported
            , test "part two, the naive version's answer to that" <|
                \_ -> Check.answer [ naiveWithin 1000 ] sumOutOfRange "4503599627370498"
            , test "bounds at both ends that every value meets" <|
                \_ ->
                    Check.answer both
                        "acc = acc + 0 if acc < 9007199254740991\nacc = 2027 - acc if acc > -9007199254740991"
                        "1"
            , test "bounds at both ends that no value meets, part one" <|
                \_ -> Check.answer [ Day11.partOne ] neverRuns "2026"
            , test "bounds at both ends that no value meets, part two" <|
                \_ -> Check.answer [ Day11.partTwo ] neverRuns "1"
            ]
        , describe "random programs"
            [ test "part two against part one from every location near the item or its mirror image" <|
                \_ -> countsMatchPartOne
            , test "part two, constants up to sums beyond the range" <|
                \_ -> Check.random 1000 wideProgram Day11.partTwo
            ]
        ]


malformed : String -> String -> Test
malformed name input =
    test name <|
        \_ -> Check.error both input Malformed


naiveWithin : Int -> Part
naiveWithin maxRanges =
    { example = "", naive = Nothing, reference = Day11.naiveTwoWithin maxRanges, best = Nothing }


withoutNaive : Part -> Part
withoutNaive part =
    { part | naive = Nothing }


neverRuns : String
neverRuns =
    "acc = acc + 1 if acc > 9007199254740991\nacc = 1 - acc if acc < -9007199254740991"


{-| So many locations lead to the values around the item that adding up a few changes leaves the exact range.
-}
sumOutOfRange : String
sumOutOfRange =
    folds 51 ++ "\nacc = 4051 - acc if acc < 2026\nacc = acc + -1 if acc > 2026"


{-| Folds a range of values in half `count` times, so that 2^count locations lead to the item.
-}
folds : Int -> String
folds count =
    List.range 1 count
        |> List.map (\n -> "acc = -1 - acc if acc < 0\nacc = acc + -" ++ String.fromInt (2 ^ (count - n)))
        |> (\lines -> String.join "\n" (lines ++ [ "acc = acc + 2026" ]))



-- RANDOM PROGRAMS


{-| Only these locations can lead to the item in a `nearProgram`, whose constants add up to 100 at most.
-}
nearLocations : List Int
nearLocations =
    List.range -2126 -1926 ++ List.range 1926 2126


{-| Runs part one from another location by an instruction in front that moves the item there.
-}
locationsByRunning : String -> Int
locationsByRunning program =
    let
        leadsToItem location =
            Day11.partOne.reference ("acc = acc + " ++ String.fromInt (location - 2026) ++ "\n" ++ program) == Ok "2026"
    in
    List.length (List.filter leadsToItem nearLocations)


countsMatchPartOne : Expect.Expectation
countsMatchPartOne =
    let
        ( programs, _ ) =
            Random.step (Random.list 150 nearProgram) (Random.initialSeed 2026)

        checks =
            List.map
                (\program _ -> Check.answer [ Day11.partTwo ] program (String.fromInt (locationsByRunning program)))
                programs
    in
    Expect.all checks ()


nearProgram : Generator String
nearProgram =
    programOf 5 (Random.int -20 20) (Random.map2 (*) (Random.uniform 1 [ -1 ]) (Random.int 2000 2050))


{-| The constants of a program have the same order of magnitude, from thousands to beyond the range.
-}
wideProgram : Generator String
wideProgram =
    Random.int 10 52
        |> Random.andThen
            (\exponent ->
                let
                    constant =
                        Random.map (\share -> round (share * toFloat (2 ^ exponent))) (Random.float -1 1)
                in
                programOf 12 constant constant
            )


programOf : Int -> Generator Int -> Generator Int -> Generator String
programOf maxLines constant bound =
    let
        operation =
            Random.map2 (\toText number -> toText (String.fromInt number))
                (Random.uniform (\x -> "acc = acc + " ++ x) [ \x -> "acc = " ++ x ++ " - acc" ])
                constant

        condition =
            Random.map2 (\toText number -> toText (String.fromInt number))
                (Random.uniform (\y -> " if acc < " ++ y) [ \y -> " if acc > " ++ y, \_ -> "" ])
                bound
    in
    Random.int 0 maxLines
        |> Random.andThen (\count -> Random.list count (Random.map2 (++) operation condition))
        |> Random.map (String.join "\n")
