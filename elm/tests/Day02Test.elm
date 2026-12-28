module Day02Test exposing (suite)

import Check
import Day02
import Expect
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day02.partOne, Day02.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 2"
        [ describe "examples of part one"
            [ test "the file" <|
                \_ -> Check.answer [ Day02.partOne ] (example "02.txt") "16"
            , test "every colour once" <|
                \_ -> Check.answer [ Day02.partOne ] "roygbv" "11"
            , test "every colour once, backwards" <|
                \_ -> Check.answer [ Day02.partOne ] "vbgyor" "30"
            , test "one colour only" <|
                \_ -> Check.answer [ Day02.partOne ] "vvvvvv" "35"
            ]
        , describe "examples of part two"
            [ test "the file" <|
                \_ -> Check.answer [ Day02.partTwo ] (example "02-2.txt") "32"
            , test "without orange and yellow" <|
                \_ -> Check.answer [ Day02.partTwo ] "vrvbvg" "33"
            , test "without blue" <|
                \_ -> Check.answer [ Day02.partTwo ] "groovyyoyo" "55"
            , test "every colour three times" <|
                \_ -> Check.answer [ Day02.partTwo ] "roygbvroygbvroygbv" "103"
            ]
        , describe "short programs"
            [ test "red is a whole lap away" <|
                \_ -> Check.answer both "r" "6"
            , test "orange is the next waypoint" <|
                \_ -> Check.answer both "o" "1"
            , test "violet is the last before red" <|
                \_ -> Check.answer both "v" "5"
            , test "only red" <|
                \_ -> Check.answer both "rrrr" "24"
            , test "none" <|
                \_ -> Check.answer both "" "0"
            , test "only blanks" <|
                \_ -> Check.answer both " \n\n" "0"
            ]
        , describe "format"
            [ test "blanks around and inside the program" <|
                \_ -> Check.answer both " \u{000C}r\tr b\u{000D}\nb yy\n" "32"
            , test "a letter that is no colour" <|
                \_ -> Check.error both "rox" Malformed
            , test "a capital letter" <|
                \_ -> Check.error both "roY" Malformed
            , test "a vertical tab" <|
                \_ -> Check.error both "r\u{000B}o" Malformed
            , test "a NUL" <|
                \_ -> Check.error both "r\u{0000}o" Malformed
            , test "a no-break space" <|
                \_ -> Check.error both "r\u{00A0}o" Malformed
            , test "a letter with an accent" <|
                \_ -> Check.error both "ŕo" Malformed
            ]
        , describe "long programs"
            [ test "the naive part two at its limit" <|
                \_ -> Check.answer [ naiveTwoUpToSix ] "ryb ryb\n" "32"
            , test "the naive part two beyond its limit" <|
                \_ -> Check.error [ naiveTwoUpToSix ] "ryb ryb r\n" Unsupported
            , test "a malformed program beyond the limit" <|
                \_ -> Check.error [ naiveTwoUpToSix ] "ryb ryb x\n" Malformed
            , test "part one with 120 000 instructions" <|
                \_ -> Check.answer [ Day02.partOne ] (String.repeat 20000 "vbgyor") "600000"
            , test "part two with 120 000 instructions" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day02.partTwo ] (String.repeat 20000 "vbgyor") "719995"
            ]
        , describe "the versions agree"
            [ test "on every program of up to five instructions" <|
                \_ -> Expect.all (List.map (\program _ -> Check.agree both program) (programsUpTo 5)) ()
            , test "on random programs, part one" <|
                \_ -> Check.random 500 fewColours Day02.partOne
            , test "on random programs, part two" <|
                \_ -> Check.random 500 fewColours Day02.partTwo
            ]
        ]


{-| The naive part two with a limit low enough to test, in the place of the reference.
-}
naiveTwoUpToSix : Part
naiveTwoUpToSix =
    { example = "", naive = Nothing, reference = Day02.naiveTwoWithin 6, best = Nothing }


programsUpTo : Int -> List String
programsUpTo length =
    if length == 0 then
        [ "" ]

    else
        let
            shorter =
                programsUpTo (length - 1)

            longest =
                List.filter (\program -> String.length program == length - 1) shorter
        in
        shorter ++ List.concatMap (\program -> List.map (\letter -> program ++ letter) colours) longest


colours : List String
colours =
    [ "r", "o", "y", "g", "b", "v" ]


{-| Programs of up to 40 instructions with one to four colours, so that every colour is often missing. Some have a letter
that is no colour.
-}
fewColours : Generator String
fewColours =
    let
        letter =
            Random.uniform "x" (colours ++ colours)

        programOf length first others =
            Random.list length (Random.uniform first others)
    in
    Random.int 0 3
        |> Random.andThen (\others -> Random.map3 programOf (Random.int 0 40) letter (Random.list others letter))
        |> Random.andThen identity
        |> Random.map String.concat
