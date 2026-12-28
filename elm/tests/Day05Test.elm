module Day05Test exposing (suite)

import Check
import Day05
import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part, Solver)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


one : List Part
one =
    [ Day05.partOne ]


two : List Part
two =
    [ Day05.partTwo ]


both : List Part
both =
    one ++ two


{-| The sum of these values, which are all that the buttons can show in this part.
-}
reaches : List Part -> String -> List Int -> Expectation
reaches parts buttons values =
    Check.answer parts buttons (String.fromInt (List.sum values))


suite : (String -> String) -> Test
suite example =
    describe "Day 5"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer one (example "05.txt") "4268"
            , test "part two" <|
                \_ -> Check.answer two (example "05.txt") "35332647"
            ]
        , describe "one kind of button at a time"
            [ test "append, three times" <|
                \_ -> reaches one "[3]" [ 0, 3, 33, 333 ]
            , test "append, up to four digits" <|
                \_ -> reaches two "[3]" [ 0, 3, 33, 333, 3333 ]
            , test "append 0 to 0" <|
                \_ -> reaches both "[0]" [ 0 ]
            , test "multiply 0" <|
                \_ -> reaches both "[*11]" [ 0 ]
            , test "multiply" <|
                \_ -> reaches one "[123] [*11]" [ 0, 123, 123123, 1353, 123123123, 1354353, 1353123, 14883 ]
            , test "divide, rounding down" <|
                \_ -> reaches both "[0->118] [/7]" [ 0, 118, 16, 2 ]
            , test "octal" <|
                \_ -> reaches one "[0->123] [oct]" [ 0, 123, 173, 255 ]
            , test "backspace" <|
                \_ -> reaches both "[0->26] [bksp]" [ 0, 26, 2 ]
            , test "backspace on 0" <|
                \_ -> reaches both "[bksp]" [ 0 ]
            ]
        , describe "replacing"
            [ test "the first 0" <|
                \_ -> reaches both "[0->8]" [ 0, 8 ]
            , test "every match" <|
                \_ -> reaches both "[0->1221] [2->3]" [ 0, 1221, 1331 ]
            , test "from left to right without overlaps" <|
                \_ -> reaches both "[0->111] [11->2]" [ 0, 111, 21 ]
            , test "not again in what was inserted" <|
                \_ -> reaches both "[0->1] [1->11]" [ 0, 1, 11, 1111 ]
            , test "leading zeros of the result vanish" <|
                \_ -> reaches both "[0->215] [21->0]" [ 0, 215, 5 ]
            , test "nothing but zeros is 0" <|
                \_ -> reaches one "[7] [7->00]" [ 0, 7, 77, 777 ]
            ]
        , describe "leading zeros of an operand"
            [ test "count when appended, except to 0" <|
                \_ -> reaches two "[05]" [ 0, 5, 505 ]
            , test "count when searched for" <|
                \_ -> reaches two "[0->505] [05->1]" [ 0, 505, 51 ]
            , test "count when inserted" <|
                \_ -> reaches both "[0->12] [2->05]" [ 0, 12, 105, 1125 ]
            , test "do not count in a factor or divisor" <|
                \_ -> reaches one "[0->9] [*02] [/002]" [ 0, 9, 18, 4, 36, 8, 2 ]
            ]
        , describe "the display limit"
            [ test "a press beyond four digits does nothing" <|
                \_ -> reaches two "[0->4192] [*2]" [ 0, 4192, 8384 ]
            , test "9999 fits, 10000 does not" <|
                \_ -> reaches two "[9999] [10000]" [ 0, 9999 ]
            , test "part one has none" <|
                \_ ->
                    reaches one
                        "[9999] [*2]"
                        [ 0, 9999, 99999999, 19998, 999999999999, 199999998, 199989999, 39996 ]
            , test "part one reaches small values through large ones" <|
                \_ ->
                    reaches one
                        "[60000] [/30000]"
                        [ 0, 60000, 6000060000, 2, 600006000060000, 200002, 260000 ]
            ]
        , describe "format"
            [ test "no buttons" <|
                \_ -> Check.answer both "" "0"
            , test "only blanks" <|
                \_ -> Check.answer both " \n\t\n" "0"
            , test "lines, tabs and \\r\\n" <|
                \_ -> Check.answer both "\n[0->26]\t \u{000D}\n\n[bksp]\u{000D}\n" "28"
            , describe "malformed buttons" (List.map isMalformed malformedButtons)
            , test "a malformed button wins over a number out of range" <|
                \_ -> Check.error both "[9007199254740991] [x]" Malformed
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "the largest operand" <|
                \_ -> Check.answer both "[*9007199254740991] [/9007199254740991]" "0"
            , test "it does nothing in part two" <|
                \_ -> Check.answer two "[9007199254740991] [7] [*9007199254740991] [7->9007199254740991]" "8638"
            , test "a large value" <|
                \_ -> Check.answer one "[0->8999999999999999]" "8999999999999999"
            , test "a quotient beyond 32 bits" <|
                \_ -> reaches one "[0->1234567891234567] [/2]" [ 0, 1234567891234567, 617283945617283, 308641972808641 ]
            , test "backspace beyond 32 bits" <|
                \_ -> reaches one "[0->1234567891234567] [bksp]" [ 0, 1234567891234567, 123456789123456, 12345678912345 ]
            , test "octal beyond 32 bits" <|
                \_ -> reaches one "[0->8589934591] [oct]" [ 0, 8589934591, 77777777777, 1103372532161 ]
            , test "appending beyond it" <|
                \_ -> Check.error one "[1000000]" Unsupported
            , test "multiplying beyond it" <|
                \_ -> Check.error one "[3] [*3002399751580331]" Unsupported
            , test "replacing beyond it" <|
                \_ -> Check.error one "[0->11] [1->123456789]" Unsupported
            , test "octal beyond it" <|
                \_ -> Check.error one "[0->8999999999999999] [oct]" Unsupported
            , test "a sum beyond it" <|
                \_ -> Check.error one "[0->8999999999999999] [/2]" Unsupported
            ]
        , describe "the limit on presses"
            [ test "part one, just enough" <|
                \_ -> Check.answer [ limited (Day05.solveOneWithin 3) ] "[1]" "123"
            , test "part one, one too few" <|
                \_ -> Check.error [ limited (Day05.solveOneWithin 2) ] "[1]" Unsupported
            , test "part two, just enough" <|
                \_ -> Check.answer [ limited (Day05.solveTwoWithin 5) ] "[1]" "1234"
            , test "part two, one too few" <|
                \_ -> Check.error [ limited (Day05.solveTwoWithin 4) ] "[1]" Unsupported
            , test "part one with 200 buttons" <|
                \_ -> Check.error one (row (List.range 100 299)) Unsupported
            , test "part two with 510 buttons that reach every value" <|
                \_ -> Check.error two (row (List.range 0 509)) Unsupported
            ]
        , describe "random buttons"
            [ test "part one" <|
                \_ -> Check.random 400 fewButtons Day05.partOne
            , test "part two" <|
                \_ -> Check.random 150 fewButtons Day05.partTwo
            ]
        ]


limited : Solver -> Part
limited solver =
    { example = "05.txt", naive = Nothing, reference = solver, best = Nothing }


{-| Buttons that append these numbers.
-}
row : List Int -> String
row numbers =
    String.join " " (List.map (\number -> "[" ++ String.fromInt number ++ "]") numbers)


malformedButtons : List String
malformedButtons =
    [ "x", "[]", "[x]", "[OCT]", "oct", "[oct", "oct]", "[1][2]", "[1 ]", "[+1]", "[-1]", "[1.5]", "[*]", "[*+2]", "[*-2]" ]
        ++ [ "[**2]", "[/]", "[/0]", "[/00]", "[/-2]", "[->]", "[1->]", "[->1]", "[1->-2]", "[-1->2]", "[1->2->3]", "[1-2]" ]
        ++ List.map (String.replace "N" "9007199254740992") [ "[N]", "[*N]", "[/N]", "[N->1]", "[1->N]" ]


{-| The button is malformed among valid ones.
-}
isMalformed : String -> Test
isMalformed button =
    test button <|
        \_ -> Check.error both ("[3] " ++ button ++ " [bksp]") Malformed


{-| Up to five buttons whose operands have few different digits, so that replacements often match. Some are malformed.
-}
fewButtons : Generator String
fewButtons =
    let
        operand =
            Random.uniform "0" [ "1", "2", "3", "7", "01", "00", "10", "11", "12", "21", "101", "9999", "123456789" ]

        button =
            Random.uniform (Random.constant "oct")
                [ Random.constant "bksp"
                , operand
                , Random.map (\factor -> "*" ++ factor) operand
                , Random.map (\divisor -> "/" ++ divisor) operand
                , Random.map2 (\old new -> old ++ "->" ++ new) operand operand
                , Random.map2 (\old new -> old ++ "->" ++ new) operand operand
                ]
                |> Random.andThen identity
                |> Random.map (\label -> "[" ++ label ++ "]")
    in
    Random.int 0 5
        |> Random.andThen (\length -> Random.list length button)
        |> Random.map (String.join " ")
