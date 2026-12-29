module HarnessTest exposing (suite)

{-| The shared modules, and the traps of Elm's numbers and texts that they exist for.
-}

import Check
import Checked
import Dict
import Expect exposing (Expectation)
import Grid
import Heap exposing (Heap)
import Puzzle exposing (Error(..), Part)
import Random
import Result.Extra
import Search
import Test exposing (Test, describe, test)
import Test.Runner
import Text


suite : Test
suite =
    Test.concat [ elmItself, checked, text, results, grid, search, heap, check ]


elmItself : Test
elmItself =
    describe "what Elm does without the shared modules"
        [ test "integers beyond 2^53 round" <|
            \_ -> isTrue (Checked.limit + 2 == Checked.limit + 1)
        , test "// keeps 32 bits" <|
            \_ -> isTrue (10000000000 // 3 == -961633963)
        , test "truncate keeps 32 bits, floor and modBy do not" <|
            \_ -> isTrue (truncate 1.0e10 == 1410065408 && floor 1.0e10 == 10000000000 && modBy 7 10000000000 == 4)
        , test "String.toInt rounds" <|
            \_ -> isTrue (String.toInt "9007199254740993" == Just (Checked.limit + 1))
        , test "String.words knows U+00A0, String.lines a lone carriage return" <|
            \_ -> isTrue (String.words "a\u{00A0}b" == [ "a", "b" ] && String.lines "a\u{000D}b" == [ "a", "b" ])
        , test "a direct tail call is a loop" <|
            \_ -> isTrue (countDown 1000000 == 0)
        , test "List.map and List.foldr take a long list" <|
            \_ -> isTrue (List.foldr (+) 0 (List.map negate (List.repeat 1000000 1)) == -1000000)
        ]


countDown : Int -> Int
countDown n =
    if n == 0 then
        0

    else
        countDown (n - 1)


checked : Test
checked =
    describe "Checked"
        [ test "add" <|
            \_ ->
                isTrue
                    (Checked.add (Checked.limit - 1) 1
                        == Ok Checked.limit
                        && Checked.add Checked.limit 1
                        == Err Unsupported
                        && Checked.add Checked.limit 2
                        == Err Unsupported
                    )
        , test "sub" <|
            \_ ->
                isTrue
                    (Checked.sub (1 - Checked.limit) 1
                        == Ok -Checked.limit
                        && Checked.sub -Checked.limit 1
                        == Err Unsupported
                    )
        , test "mul" <|
            \_ ->
                isTrue
                    (Checked.mul 94906265 94906265
                        == Ok 9007199136250225
                        && Checked.mul 94906267 94906267
                        == Err Unsupported
                        && Checked.mul Checked.limit Checked.limit
                        == Err Unsupported
                    )
        , test "floorDiv rounds down and takes a divisor of 0" <|
            \_ ->
                isTrue
                    (List.map (\( a, b ) -> Checked.floorDiv a b) [ ( 7, 2 ), ( -7, 2 ), ( 7, -2 ), ( -7, -2 ), ( 7, 0 ) ]
                        == [ 3, -4, -4, 3, 0 ]
                    )
        , test "floorDiv is exact up to the limit" <|
            \_ ->
                let
                    pairs =
                        List.concatMap (\a -> List.map (Tuple.pair (Checked.limit - a)) (List.range 1 200)) (List.range 0 200)

                    wrong ( a, b ) =
                        Checked.floorDiv a b * b + modBy b a /= a
                in
                isTrue (List.isEmpty (List.filter wrong pairs))
        ]


text : Test
text =
    describe "Text"
        [ test "words" <|
            \_ ->
                isTrue
                    (Text.words "\u{000D}\n a\tb\u{0000}c  d\u{00A0}e\u{000D}\n"
                        == [ "a", "b", "c", "d\u{00A0}e" ]
                        && Text.words ""
                        == []
                        && Text.words " \n"
                        == []
                    )
        , test "every character up to the space is a blank, and no other" <|
            \_ ->
                let
                    blanks =
                        List.range 0 200
                            |> List.filter (\code -> Text.words ("a" ++ String.fromChar (Char.fromCode code) ++ "b") == [ "a", "b" ])
                in
                isTrue
                    (blanks
                        == List.range 0 32
                    )
        , test "lines" <|
            \_ ->
                isTrue
                    (Text.lines "a\u{000D}b\n\nc\n"
                        == [ "a\u{000D}b", "", "c" ]
                        && Text.lines "a\n\n"
                        == [ "a", "" ]
                        && Text.lines ""
                        == []
                    )
        , test "linesOfWords" <|
            \_ -> isTrue (Text.linesOfWords "a b\n \n\u{000D}\n c\u{000D}\n" == [ [ "a", "b" ], [ "c" ] ])
        , test "rowsOfMap" <|
            \_ -> isTrue (Text.rowsOfMap "\n\u{000D}\n# \u{000D}\n\n.\n\n" == [ "# ", "", "." ])
        , test "numbers" <|
            \_ ->
                isTrue
                    (Result.Extra.combineMap Text.toNumber [ "0", "+7", "-7", "007", "9007199254740991", "-9007199254740991" ]
                        == Ok [ 0, 7, -7, 7, Checked.limit, -Checked.limit ]
                    )
        , test "numbers just below the limit, where String.toInt rounds" <|
            \_ ->
                let
                    numbers =
                        List.map (\n -> Checked.limit - n) (List.range 0 2000)

                    texts =
                        List.map String.fromInt numbers
                in
                isTrue
                    (Result.Extra.combineMap Text.toNumber texts
                        == Ok numbers
                        && List.filterMap String.toInt texts
                        /= numbers
                    )
        , test "not a number" <|
            \_ ->
                [ "", "-", "+", "+-1", "1.5", "1e3", "1_0", "0x1", " 1", "٣", "9007199254740992", "9007199254740993" ]
                    |> List.filter (\word -> Text.toNumber word /= Err Malformed)
                    |> (\accepted -> isTrue (accepted == []))
        , test "a very long number" <|
            \_ -> isTrue (Text.toNumber (String.repeat 400 "9") == Err Malformed)
        ]


results : Test
results =
    describe "the loops of Result.Extra, which must not be recursive"
        [ test "the first error stops the loop" <|
            \_ -> isTrue (Result.Extra.combineMap failFrom3 [ 1, 3, 4 ] == Err 3)
        , test "a long list" <|
            \_ -> isTrue (Result.Extra.foldlWhileOk (\n sum -> Ok (n + sum)) 0 (List.repeat 1000000 1) == Ok 1000000)
        ]


failFrom3 : Int -> Result Int Int
failFrom3 n =
    if n < 3 then
        Ok n

    else
        Err n


grid : Test
grid =
    describe "Grid"
        [ test "the tile at a position, nothing outside" <|
            \_ ->
                isTrue
                    (List.map (\position -> Grid.at position (Grid.fromRows [ "ab", "c" ])) [ ( 0, 1 ), ( 1, 0 ), ( 1, 1 ), ( 2, 0 ), ( -1, 0 ), ( 0, -1 ), ( 0, -2 ) ]
                        == [ "b", "c", "", "", "", "", "" ]
                    )
        , test "find" <|
            \_ -> isTrue (Grid.find "a" (Grid.fromRows [ "aba", "", "ba" ]) == [ ( 0, 0 ), ( 0, 2 ), ( 2, 1 ) ])
        , test "cells" <|
            \_ -> isTrue (Grid.cells [ [ 1, 2 ], [], [ 3 ] ] == [ ( ( 0, 0 ), 1 ), ( ( 0, 1 ), 2 ), ( ( 2, 0 ), 3 ) ])
        , test "isRectangle" <|
            \_ -> isTrue (List.map Grid.isRectangle [ [], [ "ab", "cd" ], [ "ab", "c" ], [ "a", "bc" ] ] == [ True, True, False, False ])
        , test "the opposite direction leads back" <|
            \_ ->
                isTrue
                    (List.all (\way -> Grid.neighbour (Grid.opposite way) (Grid.neighbour way ( 5, 7 )) == ( 5, 7 )) Grid.directions
                        && List.sort (Grid.neighbours ( 5, 7 ))
                        == [ ( 4, 7 ), ( 5, 6 ), ( 5, 8 ), ( 6, 7 ) ]
                    )
        ]


search : Test
search =
    let
        -- Two ways round a ring of ten, and 20 that leads nowhere.
        next n =
            if n == 20 then
                []

            else
                [ modBy 10 (n + 1), modBy 10 (n - 1) ]
    in
    describe "Search"
        [ test "distances" <|
            \_ -> isTrue (Dict.toList (Search.distances next [ 0, 0 ]) == List.indexedMap Tuple.pair [ 0, 1, 2, 3, 4, 5, 4, 3, 2, 1 ])
        , test "from several starts" <|
            \_ -> isTrue (Search.fewestSteps next ((==) 5) [ 20, 0, 3 ] == Just 2)
        , test "a goal at the start, and none in reach" <|
            \_ -> isTrue (Search.fewestSteps next ((==) 0) [ 0 ] == Just 0 && Search.fewestSteps next ((==) 5) [ 20 ] == Nothing)
        , test "a way of 100 000 steps" <|
            \_ -> isTrue (Search.fewestSteps (\n -> [ min 100000 (n + 1) ]) ((==) 100000) [ 0 ] == Just 100000)
        ]


heap : Test
heap =
    let
        popsInOrder priorities =
            popAll (List.foldl (\priority -> Heap.insert priority -priority) Heap.empty priorities) []
                == List.map (\priority -> ( priority, -priority )) (List.sort priorities)
    in
    describe "Heap"
        [ test "random priorities, some of them equal" <|
            \_ ->
                Random.step (Random.list 200 (Random.list 30 (Random.int 0 40))) (Random.initialSeed 2026)
                    |> (\( lists, _ ) -> isTrue (List.all popsInOrder lists))
        , test "100 000 in either order" <|
            \_ -> isTrue (popsInOrder (List.range 1 100000) && popsInOrder (List.reverse (List.range 1 100000)))
        ]


popAll : Heap a -> List ( Int, a ) -> List ( Int, a )
popAll queue popped =
    case Heap.pop queue of
        Just ( priority, item, others ) ->
            popAll others (( priority, item ) :: popped)

        Nothing ->
            List.reverse popped


{-| The checks of the days' tests must themselves fail when they should.
-}
check : Test
check =
    describe "Check"
        [ test "a part whose versions agree" <|
            \_ -> passes [ Check.answer [ good ] "5" "5", Check.error [ good ] "x" Malformed, Check.agree [ good ] "5" ]
        , test "a wrong best version" <|
            \_ ->
                let
                    part =
                        { good | best = Just (\_ -> Ok "6") }
                in
                fails [ Check.answer [ part ] "5" "5", Check.agree [ part ] "5", Check.random 50 inputs part ]
        , test "a naive version that refuses" <|
            \_ -> fails [ Check.answer [ lazy ] "5" "5", Check.agree [ lazy ] "5", Check.random 50 inputs lazy ]
        , test "a naive version that may refuse" <|
            \_ -> passes [ Check.answer [ Check.naiveMayRefuse lazy ] "5" "5", Check.agree [ Check.naiveMayRefuse lazy ] "5" ]
        , test "a naive version that may refuse, but is wrong" <|
            \_ -> fails [ Check.agree [ Check.naiveMayRefuse { good | naive = Just (\_ -> Ok "6") } ] "5" ]
        , test "random inputs without an error or without an answer" <|
            \_ ->
                fails
                    [ Check.random 50 (Random.constant "5") good
                    , Check.random 50 (Random.constant "x") good
                    ]
        , test "random inputs with both" <|
            \_ -> passes [ Check.random 50 inputs good ]
        , test "nothing to check" <|
            \_ -> fails [ Check.agree [] "5" ]
        ]


good : Part
good =
    { example = "", naive = Just echo, reference = echo, best = Nothing }


lazy : Part
lazy =
    { good | naive = Just (\_ -> Err Unsupported) }


echo : String -> Result Error String
echo =
    Text.toNumber >> Puzzle.int


inputs : Random.Generator String
inputs =
    Random.uniform "5" [ "6", "x" ]


passes : List Expectation -> Expectation
passes expectations =
    isTrue (List.all (\one -> Test.Runner.getFailureReason one == Nothing) expectations)


fails : List Expectation -> Expectation
fails expectations =
    isTrue (List.all (\one -> Test.Runner.getFailureReason one /= Nothing) expectations)


isTrue : Bool -> Expectation
isTrue condition =
    if condition then
        Expect.pass

    else
        Expect.fail "not true"
