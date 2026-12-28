module Day08Test exposing (suite)

import Check
import Day08
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day08.partOne, Day08.partTwo ]


{-| For passwords too far or too long for the naive versions.
-}
farOne : List Part
farOne =
    [ Check.naiveMayRefuse Day08.partOne ]


farTwo : List Part
farTwo =
    [ Check.naiveMayRefuse Day08.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 8"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day08.partOne ] (example "08.txt") "dceacbed"
            , test "part two" <|
                \_ -> Check.answer [ Day08.partTwo ] (example "08.txt") "edebcaac"
            , test "the string after eleven steps" <|
                \_ ->
                    Check.answer [ Day08.partOne ]
                        (input "abcde" 1 71)
                        "abcdeacbedccaedebcaecdebcaaccdebcdeaccdebbedeaccdeacbedeaccdceacbedeacc"
            ]
        , describe "every letter of the beginning, against the built string"
            [ test "a seed of two letters" <|
                \_ -> Check.agree [ Day08.partOne ] (input "ab" 1 5000)
            , test "of three" <|
                \_ -> Check.agree [ Day08.partOne ] (input "abc" 1 5000)
            , test "of seven, in both cases" <|
                \_ -> Check.agree [ Day08.partOne ] (input "aBcXyZq" 1 5000)
            ]
        , describe "far passwords across the border of two steps"
            [ test "after step 1 000 000" <|
                \_ -> Check.answer farOne (input "abcde" 500000500002 8) "cdecedeb"
            , test "after step 14 142 135" <|
                \_ -> Check.answer farOne (input "abcde" 99999998250182 8) "debccaac"
            , test "after step 2^27 - 1, the last one that ends within the exact range" <|
                \_ -> Check.answer farOne (input "abcde" 9007199187632130 8) "cdebedea"
            ]
        , describe "a seed of one letter grows to two"
            [ test "both letters" <|
                \_ -> Check.answer [ Day08.partOne ] (input "a" 1 2) "aa"
            , test "a third one" <|
                \_ -> Check.error [ Day08.partOne ] (input "a" 2 2) NoAnswer
            , test "part two" <|
                \_ -> Check.error [ Day08.partTwo ] (input "a" 1 1) NoAnswer
            , test "the limits come first" <|
                \_ -> Check.error both (input "a" 1 1048577) Unsupported
            ]
        , describe "an empty password"
            [ test "at the start" <|
                \_ -> Check.answer both (input "abc" 1 0) ""
            , test "at the end of the exact range" <|
                \_ -> Check.answer both (input "abc" 9007199254740991 0) ""
            , test "with a seed of one letter" <|
                \_ -> Check.answer both (input "a" 60 0) ""
            ]
        , describe "format"
            [ test "any order of lines, blank lines, tabs and \\r\\n" <|
                \_ ->
                    Check.answer [ Day08.partOne ]
                        "\u{000D}\nPassword length:\t2\u{000D}\n\nSeed:  abcde \u{000D}\nPassword start: +5\n"
                        "ea"
            , test "nothing" <|
                \_ -> Check.error both "" Malformed
            , test "no seed" <|
                \_ -> Check.error both "Password start: 1\nPassword length: 1" Malformed
            , test "an empty seed" <|
                \_ -> Check.error both "Seed:\nPassword start: 1\nPassword length: 1" Malformed
            , test "no start" <|
                \_ -> Check.error both "Seed: abc\nPassword length: 1" Malformed
            , test "no length" <|
                \_ -> Check.error both "Seed: abc\nPassword start: 1" Malformed
            , test "a repeated line" <|
                \_ -> Check.error both (input "abc" 1 1 ++ "\nSeed: abc") Malformed
            , test "an unknown line" <|
                \_ -> Check.error both (input "abc" 1 1 ++ "\nPassword end: 1") Malformed
            , test "a digit in the seed" <|
                \_ -> Check.error both (input "ab1" 1 1) Malformed
            , test "an underscore in the seed" <|
                \_ -> Check.error both (input "ab_" 1 1) Malformed
            , test "a letter with an accent in the seed" <|
                \_ -> Check.error both (input "abé" 1 1) Malformed
            , test "two words as the seed" <|
                \_ -> Check.error both (input "ab c" 1 1) Malformed
            , test "a start of 0" <|
                \_ -> Check.error both (input "abc" 0 1) Malformed
            , test "a start of 0 of an empty password" <|
                \_ -> Check.error both (input "abc" 0 0) Malformed
            , test "a negative length" <|
                \_ -> Check.error both (input "abc" 1 -1) Malformed
            , test "a start that is not a number" <|
                \_ -> Check.error both "Seed: abc\nPassword start: x\nPassword length: 1" Malformed
            , test "a start beyond 2^53 - 1" <|
                \_ -> Check.error both "Seed: abc\nPassword start: 9007199254740992\nPassword length: 0" Malformed
            ]
        , describe "limits"
            [ test "the longest password, all of it in the seed" <|
                \_ ->
                    let
                        seed =
                            String.repeat 131072 "abcdefgh"
                    in
                    Check.answer [ Day08.partOne ] (input seed 1 1048576) seed
            , test "one letter more" <|
                \_ -> Check.error both (input "abcde" 1 1048577) Unsupported
            , test "up to the last exact position, part one" <|
                \_ -> Check.answer farOne (input "aBcXyZq" 9007199254740984 8) "ZqcXyBca"
            , test "one letter more, part one" <|
                \_ -> Check.error [ Day08.partOne ] (input "aBcXyZq" 9007199254740984 9) Unsupported
            , test "up to the last exact position, part two" <|
                \_ -> Check.answer farTwo (input "aBcXyZq" 8907199254740984 8) "ZqcXyBca"
            , test "one letter more, part two" <|
                \_ -> Check.error [ Day08.partTwo ] (input "aBcXyZq" 8907199254740984 9) Unsupported
            , test "the start of part two beyond it" <|
                \_ -> Check.error [ Day08.partTwo ] (input "aBcXyZq" 8907199254740992 1) Unsupported
            ]
        , describe "random passwords"
            [ test "part one" <|
                \_ -> Check.random 500 (randomInput 3000 40) Day08.partOne
            , test "part two" <|
                \_ -> Check.random 20 (randomInput 1000000000000 2) Day08.partTwo
            ]
        ]


input : String -> Int -> Int -> String
input seed start length =
    String.join "\n"
        [ "Seed: " ++ seed
        , "Password start: " ++ String.fromInt start
        , "Password length: " ++ String.fromInt length
        ]


{-| Seeds of one to six letters. Those of one letter have no answer, unless the password is empty or at the very start.
-}
randomInput : Int -> Int -> Generator String
randomInput maxStart maxLength =
    Random.map3 input
        (Random.int 1 6
            |> Random.andThen (\length -> Random.list length (Random.int 97 122))
            |> Random.map (List.map Char.fromCode >> String.fromList)
        )
        (Random.int 1 maxStart)
        (Random.int 0 maxLength)
