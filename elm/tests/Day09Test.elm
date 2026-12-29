module Day09Test exposing (suite)

import Check
import Day09
import Day09.Best as Best
import Dict exposing (Dict)
import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Set exposing (Set)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day09.partOne, partTwo ]


{-| The naive version refuses larger boards.
-}
partTwo : Part
partTwo =
    Check.naiveMayRefuse Day09.partTwo


{-| Both searches with their own limit of steps. One step leaves no room for a guess.
-}
within : Int -> Part
within steps =
    { partTwo
        | naive = Nothing
        , reference = Day09.solveTwoWithin steps
        , best = Just (Best.solveTwoWithin steps)
    }


{-| Only the naive part one, with its own limit of looks.
-}
sweepsWithin : Int -> Part
sweepsWithin looks =
    Check.only (Day09.naiveOneWithin looks)


suite : (String -> String) -> Test
suite example =
    describe "Day 9"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day09.partOne ] (example "09.txt") "290521"
            , test "part one, a finished board" <|
                \_ -> Check.answer [ Day09.partOne ] (example "09-2.txt") "50104"
            , test "part one, the larger board" <|
                \_ -> Check.answer [ Day09.partOne ] (example "09-3.txt") "1853455"
            , test "part two" <|
                \_ -> Check.answer [ Day09.partTwo ] (example "09.txt") "662985"
            , test "part two, a finished board" <|
                \_ -> Check.answer [ Day09.partTwo ] (example "09-2.txt") "50104"
            , test "part two, the larger board" <|
                \_ -> Check.answer [ partTwo ] (example "09-3.txt") "2663193"
            ]
        , describe "empty boards"
            [ test "2 x 2 has one circuit, and it follows from the corners" <|
                \_ -> Check.answer both (empty 2 2) "20060"
            , test "4 x 4: only the corners follow" <|
                \_ -> Check.answer [ Day09.partOne ] (empty 4 4) "60108"
            , test "4 x 4 has several circuits" <|
                \_ -> Check.error [ Day09.partTwo ] (empty 4 4) NoAnswer
            , test "3 x 3 has none, as five traces are of one colour and four of the other" <|
                \_ -> Check.error [ Day09.partTwo ] (empty 3 3) NoAnswer
            , test "9 x 9 has none for the same reason, which saves the search" <|
                \_ -> Check.error [ partTwo ] (empty 9 9) NoAnswer
            , test "100 x 100 takes thousands of guesses in a row" <|
                \_ -> Check.error [ partTwo ] (empty 100 100) NoAnswer
            ]
        , describe "searches without an end are refused"
            [ test "two rooms far apart that pass the colour check only together" <|
                \_ -> Check.error [ within 5000 ] (rooms 7 10000) Unsupported
            , test "the real limit" <|
                \_ -> Check.error [ partTwo ] (rooms 7 2) Unsupported
            , test "the examples need no guess" <|
                \_ -> Check.answer [ within 1 ] (example "09-3.txt") "2663193"
            , test "an empty 4 x 4 board needs one" <|
                \_ -> Check.error [ within 1 ] (empty 4 4) Unsupported
            , test "sweeps that follow a chain of deductions trace by trace" <|
                \_ -> Check.error [ sweepsWithin 10000 ] (zip 200) Unsupported
            , test "the same chain with enough sweeps" <|
                \_ -> Check.answer [ Day09.partOne ] (zip 200) "162285094"
            ]
        , describe "circuits that are not one"
            [ test "two finished ones: part one adds both up" <|
                \_ -> Check.answer [ Day09.partOne ] "F7#F7\nLJ#LJ" "148120"
            , test "two finished ones: no answer in part two" <|
                \_ -> Check.error [ Day09.partTwo ] "F7#F7\nLJ#LJ" NoAnswer
            , test "two that follow" <|
                \_ -> Check.error [ Day09.partTwo ] (rooms 2 1) NoAnswer
            ]
        , describe "contradictions"
            [ test "a trace that leaves the board" <|
                \_ -> Check.error both "-.\n.." NoAnswer
            , test "a trace into an obstruction" <|
                \_ -> Check.error both "F-#\n|..\nL-J" NoAnswer
            , test "known neighbours that do not fit" <|
                \_ -> Check.error both "FF\nLJ" NoAnswer
            , test "a trace with one neighbour" <|
                \_ -> Check.error both "...\n..#" NoAnswer
            , test "a trace without neighbours" <|
                \_ -> Check.error both "." NoAnswer
            , test "three neighbours that lead into one trace" <|
                \_ -> Check.error both "F..\n...\n|.|\n...\n..." NoAnswer
            , test "a contradiction that shows only after some steps" <|
                \_ -> Check.error both "....\n.##.\n..#.\n...." NoAnswer
            ]
        , describe "boards without traces"
            [ test "part one" <|
                \_ -> Check.answer [ Day09.partOne ] "##\n##" "0"
            , test "part two" <|
                \_ -> Check.error [ Day09.partTwo ] "##\n##" NoAnswer
            , test "empty input, part one" <|
                \_ -> Check.answer [ Day09.partOne ] "" "0"
            , test "empty input, part two" <|
                \_ -> Check.error [ Day09.partTwo ] "" NoAnswer
            , test "only empty lines" <|
                \_ -> Check.answer [ Day09.partOne ] "\n\u{000D}\n\n" "0"
            ]
        , describe "format"
            [ test "\\r\\n and empty lines around the board" <|
                \_ -> Check.answer both "\n\u{000D}\nF7\u{000D}\nLJ\u{000D}\n\n" "20060"
            , test "rows of different lengths" <|
                \_ -> Check.error both "F7\nLJ#" Malformed
            , test "an empty line inside the board" <|
                \_ -> Check.error both "F7\n\nLJ" Malformed
            , test "an unknown tile" <|
                \_ -> Check.error both "F7\nLx" Malformed
            , test "a small letter" <|
                \_ -> Check.error both "f7\nLJ" Malformed
            , test "a space around a row" <|
                \_ -> Check.error both "F7 \nLJ " Malformed
            , test "an unknown tile wins over a contradiction" <|
                \_ -> Check.error both "--\nLx" Malformed
            , test "an unknown tile wins over a board too large for the naive version" <|
                \_ -> Check.error [ Day09.partTwo ] (empty 9 9 ++ "\n........x") Malformed
            ]
        , describe "random boards"
            [ test "damaged circuits, part two" <|
                \_ -> Check.random 150 (Random.map .board (damagedCircuit 6)) Day09.partTwo
            , test "damaged circuits, small and large, against their own print time" <|
                \_ -> againstOwnTime 400
            , test "any tiles, part one" <|
                \_ -> Check.random 1500 anyTiles Day09.partOne
            , test "any tiles, part two" <|
                \_ -> Check.random 1500 anyTiles Day09.partTwo
            ]
        ]


empty : Int -> Int -> String
empty height width =
    String.join "\n" (List.repeat height (String.repeat width "."))


{-| Two empty square rooms with a wall between them.
-}
rooms : Int -> Int -> String
rooms size wall =
    let
        row =
            String.repeat size "." ++ String.repeat wall "#" ++ String.repeat size "."
    in
    String.join "\n" (List.repeat size row)


{-| A board whose first row follows from its right end, trace by trace.
-}
zip : Int -> String
zip width =
    String.join "\n"
        [ String.repeat width "."
        , ".." ++ String.repeat (width // 2 - 1) "|."
        , String.repeat width "."
        , String.repeat width "."
        ]


anyTiles : Generator String
anyTiles =
    let
        tile =
            Random.weighted ( 60, "." ) (List.map (Tuple.pair 5) [ "#", "|", "-", "F", "7", "L", "J" ])

        rows ( height, width ) =
            Random.list height (Random.map String.concat (Random.list width tile))
    in
    Random.pair (Random.int 1 4) (Random.int 1 5)
        |> Random.andThen rows
        |> Random.map (String.join "\n")



-- BOARDS FROM A KNOWN CIRCUIT: the outline of a random tree of blocks of 2 x 2 traces passes through every trace once.


type alias Damaged =
    { board : String, printTime : Int }


{-| Every answer to part two is the print time of the circuit that the board was made from, and an error can only mean
that there is another one. Some of the circuits must take a guess to find.
-}
againstOwnTime : Int -> Expectation
againstOwnTime count =
    let
        ( boards, _ ) =
            Random.step (Random.list count (Random.andThen damagedCircuit (Random.int 1 40))) (Random.initialSeed 9)

        outcomes =
            List.concatMap
                (\{ board, printTime } ->
                    List.map (\( _, solver ) -> ( solver board, Ok (String.fromInt printTime) )) (Puzzle.versions partTwo)
                )
                boards

        right =
            List.length (List.filter (\( outcome, wanted ) -> outcome == wanted) outcomes)

        guessed =
            List.length
                (List.filter
                    (\{ board, printTime } ->
                        (partTwo.reference board == Ok (String.fromInt printTime))
                            && ((within 1).reference board == Err Unsupported)
                    )
                    boards
                )

        ambiguous =
            List.length (List.filter (\( outcome, _ ) -> outcome == Err NoAnswer) outcomes)
    in
    if right + ambiguous == List.length outcomes && right > count && ambiguous > count // 10 && guessed > 0 then
        Expect.pass

    else
        Expect.fail
            (String.fromInt right ++ " right, " ++ String.fromInt guessed ++ " boards with a guess and " ++ String.fromInt ambiguous ++ " without an answer of " ++ String.fromInt (List.length outcomes))


damagedCircuit : Int -> Generator Damaged
damagedCircuit blockCount =
    let
        size =
            2 * side blockCount

        percent =
            Random.int 1 100
    in
    Random.map3 damage (tree blockCount) (Random.int 0 100) (Random.list size (Random.list size percent))


{-| Hides the traces whose number is not above `share`.
-}
damage : Links -> Int -> List (List Int) -> Damaged
damage links share numbers =
    let
        tile row column number =
            case trace links row column of
                Just ( char, baseTime ) ->
                    ( if number <= share then
                        "."

                      else
                        char
                    , baseTime * (1 + row + 1000 * column)
                    )

                Nothing ->
                    ( "#", 0 )

        rows =
            List.indexedMap (\row -> List.indexedMap (tile row)) numbers
    in
    { board = String.join "\n" (List.map (List.map Tuple.first >> String.concat) rows)
    , printTime = List.sum (List.map Tuple.second (List.concat rows))
    }


type alias Block =
    ( Int, Int )


{-| The blocks of a tree, each with the blocks it is linked to.
-}
type alias Links =
    Dict Block (Set Block)


{-| The tree grows inside a square of this many blocks.
-}
side : Int -> Int
side blockCount =
    ceiling (sqrt (toFloat blockCount)) + 1


tree : Int -> Generator Links
tree blockCount =
    grow (side blockCount) (blockCount - 1) (Dict.singleton ( 0, 0 ) Set.empty)


grow : Int -> Int -> Links -> Generator Links
grow size more links =
    let
        inside ( row, column ) =
            row >= 0 && column >= 0 && row < size && column < size

        newLinks =
            Dict.keys links
                |> List.concatMap (\block -> List.map (Tuple.pair block) (around block))
                |> List.filter (\( _, new ) -> inside new && not (Dict.member new links))

        add ( block, new ) =
            Dict.insert new (Set.singleton block) (Dict.update block (Maybe.map (Set.insert new)) links)
    in
    case newLinks of
        first :: others ->
            if more == 0 then
                Random.constant links

            else
                Random.uniform first others |> Random.andThen (add >> grow size (more - 1))

        [] ->
            Random.constant links


{-| Above, below, to the left, to the right.
-}
around : ( Int, Int ) -> List ( Int, Int )
around ( row, column ) =
    [ ( row - 1, column ), ( row + 1, column ), ( row, column - 1 ), ( row, column + 1 ) ]


{-| The tile of the circuit and its base time. Traces of linked blocks connect across the border; the two traces of a
block along that border do not connect to each other.
-}
trace : Links -> Int -> Int -> Maybe ( String, Int )
trace links row column =
    let
        block =
            ( row // 2, column // 2 )

        linked other =
            Set.member other (Maybe.withDefault Set.empty (Dict.get block links))

        outside at =
            2 * modBy 2 at - 1

        vertical =
            linked ( row // 2 + outside row, column // 2 )

        horizontal =
            linked ( row // 2, column // 2 + outside column )

        isTop =
            modBy 2 row == 0

        isLeft =
            modBy 2 column == 0

        -- To the other row of the block unless the block beside is linked, out of the block if the one there is.
        goesUp =
            if isTop then
                vertical

            else
                not horizontal

        goesDown =
            if isTop then
                not horizontal

            else
                vertical

        goesLeft =
            if isLeft then
                horizontal

            else
                not vertical
    in
    if not (Dict.member block links) then
        Nothing

    else if goesUp && goesDown then
        Just ( "|", 2 )

    else if goesUp then
        Just
            (if goesLeft then
                ( "J", 13 )

             else
                ( "L", 11 )
            )

    else if goesDown then
        Just
            (if goesLeft then
                ( "7", 7 )

             else
                ( "F", 5 )
            )

    else
        Just ( "-", 3 )
