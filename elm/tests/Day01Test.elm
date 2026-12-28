module Day01Test exposing (suite)

import Check
import Day01
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day01.partOne, Day01.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 1"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day01.partOne ] (example "01.txt") "186276"
            , test "part two" <|
                \_ -> Check.answer [ Day01.partTwo ] (example "01.txt") "193050"
            ]
        , describe "equally common IDs: the smaller one ranks first"
            [ test "all four" <|
                \_ -> Check.answer both "7 5 3 2" "30"
            , test "for the third place in part one" <|
                \_ -> Check.answer [ Day01.partOne ] "11 7 5 5 5 3 3" "105"
            , test "for the third place in part two" <|
                \_ -> Check.answer [ Day01.partTwo ] "11 11 11 7 7 7 5 5 3" "105"
            , test "negative IDs" <|
                \_ -> Check.answer both "1 -2 -3 -5" "-30"
            ]
        , describe "fewer than three distinct IDs"
            [ test "two" <|
                \_ -> Check.error both "1 2 2 1" NoAnswer
            , test "one, written in several ways" <|
                \_ -> Check.error both "7 +7 07" NoAnswer
            , test "zero, with and without a sign" <|
                \_ -> Check.error both "0 -0 +0 1" NoAnswer
            , test "none" <|
                \_ -> Check.error both "" NoAnswer
            , test "only blanks" <|
                \_ -> Check.error both " \n\n" NoAnswer
            ]
        , describe "format"
            [ test "blank lines, spaces, tabs and \\r\\n" <|
                \_ -> Check.answer both "\n2\u{000D}\n\n 3\t5 \u{000D}\n" "30"
            , test "a word" <|
                \_ -> Check.error both "1 2 3 x" Malformed
            , test "a fraction" <|
                \_ -> Check.error both "1 2 3.0" Malformed
            , test "a no-break space does not separate" <|
                \_ -> Check.error both "1 2 3\u{00A0}4" Malformed
            , test "a word wins over too few IDs" <|
                \_ -> Check.error both "1 x" Malformed
            , test "a word wins over a product out of range" <|
                \_ -> Check.error both "1 2 9007199254740991 x" Malformed
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "the largest product" <|
                \_ -> Check.answer both "-1 1 9007199254740991" "-9007199254740991"
            , test "a product beyond it" <|
                \_ -> Check.error both "1 2 9007199254740991" Unsupported
            , test "a zero ranked before the large IDs" <|
                \_ -> Check.answer both "0 9007199254740990 9007199254740991" "0"
            , test "a zero ranked after the large IDs" <|
                \_ -> Check.error both "-9007199254740991 -9007199254740990 0" Unsupported
            , test "an ID beyond it" <|
                \_ -> Check.error both "0 1 9007199254740992" Malformed
            ]
        , describe "random lists"
            [ test "part one" <|
                \_ -> Check.random 1000 fewIds Day01.partOne
            , test "part two" <|
                \_ -> Check.random 1000 fewIds Day01.partTwo
            ]
        ]


{-| Lists of up to 20 IDs out of nine, so that ties are common and some lists have fewer than three distinct IDs.
-}
fewIds : Generator String
fewIds =
    Random.int 0 20
        |> Random.andThen (\length -> Random.list length (Random.int -4 4))
        |> Random.map (List.map String.fromInt >> String.join "\n")
