module Day12Test exposing (suite)

import Check
import Day12
import Day12.Best as Best
import Expect
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


suite : (String -> String) -> Test
suite example =
    describe "Day 12"
        [ describe "example"
            [ test "as drawn in the puzzle, without expansions" <|
                \_ -> Check.answer [ Day12.afterExpansions 0 ] (example "12.txt") "40"
            , test "one expansion" <|
                \_ -> Check.agree [ Day12.afterExpansions 1 ] (example "12.txt")
            , test "eight expansions" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day12.partOne ] (example "12.txt") "19472200"
            , test "the best version does not fall back on the reference" <|
                \_ ->
                    if Result.map (Best.fewestSteps 8) (Day12.parse (example "12.txt")) == Ok (Just (Just 19472200)) then
                        Expect.pass

                    else
                        Expect.fail "it does, or its answer is wrong"
            ]
        , describe "small workshops"
            [ test "a single empty cell" <|
                \_ -> Check.answer [ Day12.partOne ] (schematic [ ( 'T', [ "T" ], [ "." ] ) ]) "0"
            , test "a single wall" <|
                \_ -> Check.error [ Day12.partOne ] (schematic [ ( 'T', [ "T" ], [ "#" ] ) ]) NoAnswer
            , test "a straight way" <|
                \_ -> Check.answer [ Day12.afterExpansions 2 ] corridor "80"
            , test "a way that ends inside" <|
                \_ -> Check.error [ Day12.afterExpansions 1 ] (schematic [ corridorOf "TXT", wall 3 ]) NoAnswer
            , test "a room with the name of an empty cell" <|
                \_ -> Check.answer [ Day12.afterExpansions 0 ] dotRoom "8"
            , test "a loop, longer above" <|
                \_ -> Check.answer [ Day12.afterExpansions 0 ] (loop "XPLPX" "XPPPX") "34"
            , test "a loop, longer below" <|
                \_ -> Check.answer [ Day12.afterExpansions 0 ] (loop "XPPPX" "XPLPX") "34"
            ]

        -- The naive version walks through any opening, so it cannot be compared where the others refuse.
        , describe "openings off the middle"
            [ test "two that are connected" <|
                \_ -> Check.error [ Check.withoutNaive (Day12.afterExpansions 1) ] (schematic [ ( 'T', [ "TTT", "TTT", "TTT" ], [ "...", "...", "..." ] ) ]) Unsupported
            , test "one that leads to a middle door" <|
                \_ -> Check.error [ Check.withoutNaive (Day12.afterExpansions 1) ] (schematic [ ( 'T', [ "XXX", "TTT", "XXX" ], [ "###", "...", "#.." ] ), wall 3 ]) Unsupported
            , test "connected only on the level above" <|
                \_ -> Check.error [ Check.withoutNaive (Day12.afterExpansions 1) ] (schematic [ ( 'T', [ "XXX", "TTT", "TXX" ], [ "#.#", "...", "#.#" ] ), wall 3 ]) Unsupported
            , test "dead ends, in a room and on the level above" <|
                \_ -> Check.answer [ Day12.afterExpansions 1 ] deadEnds "124"
            , test "in a room that is not used" <|
                \_ -> Check.answer [ Day12.afterExpansions 1 ] (corridor ++ schematic [ ( 'U', [ "UUU", "UUU", "UUU" ], [ "...", "...", "..." ] ) ]) "26"
            ]
        , describe "format"
            [ test "blank lines, spaces, tabs and \\r\\n" <|
                \_ -> Check.answer [ Day12.afterExpansions 0 ] "\n Room \t\"T\":\u{000D}\nXXX\n\nTTT \n\tXXX\n###\n...\n###\u{000D}\nRoom \"X\":\nXXX\nXXX\nXXX\n###\n###\n###" "8"
            , test "nothing" <|
                \_ -> Check.error [ Day12.partOne ] "" NoAnswer
            , test "only blanks" <|
                \_ -> Check.error [ Day12.partOne ] " \n\n" NoAnswer
            , malformed "no room T" (schematic [ ( 'U', [ "U" ], [ "." ] ) ])
            , malformed "a name without a room" (schematic [ ( 'T', [ "U" ], [ "." ] ) ])
            , malformed "a name without a room, in a room that is not used" (corridor ++ schematic [ ( 'U', [ "UUU", "UVU", "UUU" ], [ "###", "###", "###" ] ) ])
            , malformed "a room twice" (schematic [ ( 'T', [ "T" ], [ "." ] ), ( 'T', [ "T" ], [ "." ] ) ])
            , malformed "another character for a wall" (schematic [ ( 'T', [ "T" ], [ "x" ] ) ])
            , malformed "an even side" (schematic [ ( 'T', [ "TT", "TT" ], [ "..", ".." ] ) ])
            , malformed "a short row" (schematic [ ( 'T', [ "TTT", "TT", "TTT" ], [ "###", "...", "###" ] ) ])
            , malformed "a missing row" (schematic [ ( 'T', [ "TTT", "TTT", "TTT" ], [ "###", "..." ] ) ])
            , malformed "rooms of different sides" (corridor ++ schematic [ ( 'U', [ "U" ], [ "." ] ) ])
            , malformed "no diagrams" "Room \"T\":\n"
            , malformed "a blank inside a row" "Room \"T\":\nT T T\nTTT\nTTT\n###\n...\n###\n"
            , malformed "text before the first room" ("T\n" ++ corridor)
            , malformed "a name of two characters" "Room \"TT\":\nT\n.\n"
            , malformed "a name without quotes" "Room T:\nT\n.\n"
            , malformed "a title without a colon" "Room \"T\"\nT\n.\n"
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "a straight way within it" <|
                \_ -> Check.answer [ Check.naiveMayRefuse (Day12.afterExpansions 31) ] corridor "5559060566555522"
            , test "a straight way beyond it" <|
                \_ -> Check.error [ Day12.afterExpansions 32 ] corridor Unsupported
            , test "only a dead end beyond it" <|
                \_ -> Check.answer [ Check.naiveMayRefuse (Day12.afterExpansions 13) ] longDeadEnd "4177248169415650"
            ]
        , describe "the limit on cells"
            [ test "just within it" <|
                \_ -> Check.answer [ Day12.afterExpansionsWithin (2 * 9 * 3) 1 ] corridor "26"
            , test "one beyond it" <|
                \_ -> Check.error [ Check.withoutNaive (Day12.afterExpansionsWithin (2 * 9 * 3 - 1) 1) ] corridor Unsupported
            , test "the real limit" <|
                \_ -> Check.error [ Day12.partOne ] (schematic [ ( 'T', List.repeat 101 (String.repeat 101 "X"), List.repeat 101 (String.repeat 101 "#") ), wall 101 ]) Unsupported
            ]
        , describe "random schematics"
            [ test "side 3, two expansions" <|
                \_ -> Check.random 60 (schematics 3 { inside = 100, sides = 100 }) (Day12.afterExpansions 2)
            , test "side 5 with loops" <|
                \_ -> Check.random 200 (schematics 5 { inside = 50, sides = 100 }) (Day12.afterExpansions 0)
            , test "side 5 with loops, one expansion" <|
                \_ -> Check.random 20 (schematics 5 { inside = 50, sides = 100 }) (Day12.afterExpansions 1)
            , test "side 5 with loops, eight expansions" <|
                \_ -> Check.random 50 (schematics 5 { inside = 50, sides = 100 }) (Check.naiveMayRefuse Day12.partOne)
            , test "side 5 with few loops" <|
                \_ -> Check.random 200 (schematics 5 { inside = 98, sides = 100 }) (Day12.afterExpansions 0)
            , test "side 5 with few loops, eight expansions" <|
                \_ -> Check.random 50 (schematics 5 { inside = 98, sides = 100 }) (Check.naiveMayRefuse Day12.partOne)
            , test "openings anywhere, side 3" <|
                \_ -> Check.random 200 (schematics 3 { inside = 100, sides = 97 }) (referenceMayRefuse (Day12.afterExpansions 1))
            , test "openings anywhere, side 5" <|
                \_ -> Check.random 200 (schematics 5 { inside = 60, sides = 98 }) (referenceMayRefuse (Day12.afterExpansions 0))
            ]
        ]


malformed : String -> String -> Test
malformed name input =
    test name (\_ -> Check.error [ Day12.partOne ] input Malformed)



-- PARTS


{-| Compares with the naive version only where the reference does not refuse the schematic.
-}
referenceMayRefuse : Part -> Part
referenceMayRefuse part =
    let
        unlessRefused naive input =
            if part.reference input == Err Unsupported then
                Err Unsupported

            else
                naive input
    in
    { part | naive = Maybe.map unlessRefused part.naive }



-- SCHEMATICS


type alias Room =
    ( Char, List String, List String )


schematic : List Room -> String
schematic rooms =
    let
        write ( name, recursive, mundane ) =
            [ [ "Room \"" ++ String.fromChar name ++ "\":", "" ], recursive, [ "" ], mundane, [ "", "", "" ] ]
                |> List.concat
                |> String.join "\n"
    in
    String.concat (List.map write rooms)


{-| A room of walls, called X.
-}
wall : Int -> Room
wall side =
    ( 'X', List.repeat side (String.repeat side "X"), List.repeat side (String.repeat side "#") )


corridorOf : String -> Room
corridorOf row =
    ( 'T', [ "XXX", row, "XXX" ], [ "###", "...", "###" ] )


corridor : String
corridor =
    schematic [ corridorOf "TTT", wall 3 ]


{-| Its room `.` connects the same doors as an empty cell, but the diagrams around the two differ.
-}
dotRoom : String
dotRoom =
    schematic
        [ ( 'T', [ "XXX", "...", "XXX" ], [ "###", "###", "###" ] )
        , ( '.', [ "XXX", "...", "XXX" ], [ "#.#", "...", "#.#" ] )
        , wall 3
        ]


{-| The opening in the top row leads nowhere, and neither does the room T on the left side above the middle.
-}
deadEnds : String
deadEnds =
    schematic
        [ ( 'T', [ "XXXXX", "TXXXX", "TTTTT", "XXXXX", "XXXXX" ], [ "#.###", "#####", ".....", "#####", "#####" ] )
        , wall 5
        ]


{-| Two ways around the middle, through these rows above and below it. Room P is crossed over 5
cells, straight or around a corner, room L over 7.
-}
loop : String -> String -> String
loop above below =
    schematic
        [ ( 'T', [ "XXXXX", above, "PPXPP", below, "XXXXX" ], [ "#####", "#####", ".....", "#####", "#####" ] )
        , ( 'P', [ "XXPXX", "XXPXX", "PPPPP", "XXPXX", "XXPXX" ], [ "##.##", "##.##", ".....", "##.##", "##.##" ] )
        , ( 'L', [ "XXXXX", "XPPPX", "PPXPP", "XXXXX", "XXXXX" ], [ "#####", "#...#", "..#..", "#####", "#####" ] )
        , wall 5
        ]


{-| A straight way of 11 rooms with a dead end of 20 more that starts near its end.
-}
longDeadEnd : String
longDeadEnd =
    let
        cross full =
            List.repeat 5 (centred full) ++ [ String.repeat 11 full.open ] ++ List.repeat 5 (centred full)

        centred { open, closed } =
            String.repeat 5 closed ++ open ++ String.repeat 5 closed

        winding =
            [ "XXXXXXXXXXX", "XPPPPPPPPPX", "XPXXXXXXXXX", "XPPPPPPPPPX", "XXXXXXXXXPX", "PPPPPPPPPPP" ]

        mundane =
            cross { open = ".", closed = "#" }
    in
    schematic
        [ ( 'T', winding ++ List.repeat 5 "XXXXXXXXXXX", mundane )
        , ( 'P', cross { open = "P", closed = "X" }, mundane )
        , wall 11
        ]


{-| Four random rooms and a room of walls. The middle row and column are nearly always open, or no way would be left after
a few expansions. The numbers are the percentage of walls elsewhere: inside a diagram, and on its sides, where the puzzle
has nothing but walls. The more walls inside, the fewer loops.
-}
schematics : Int -> { inside : Float, sides : Float } -> Generator String
schematics side walls =
    let
        middle =
            side // 2

        isOnSide i =
            i == 0 || i == side - 1

        wallsAt row column =
            if row == middle || column == middle then
                3

            else if isOnSide row || isOnSide column then
                walls.sides

            else
                walls.inside

        diagram closed open =
            grid side
                (\row column ->
                    List.map (Tuple.pair (share row column open)) open
                        |> Random.weighted ( wallsAt row column, closed )
                )

        share row column open =
            (100 - wallsAt row column) / toFloat (List.length open)

        room name =
            Random.map2 (\recursive mundane -> ( name, recursive, mundane ))
                (diagram 'X' [ 'T', 'a', 'b', 'c' ])
                (diagram '#' [ '.' ])
    in
    sequence (List.map room [ 'T', 'a', 'b', 'c' ])
        |> Random.map (\rooms -> schematic (wall side :: rooms))


grid : Int -> (Int -> Int -> Generator Char) -> Generator (List String)
grid side cell =
    let
        indices =
            List.range 0 (side - 1)
    in
    List.map (\row -> sequence (List.map (cell row) indices) |> Random.map String.fromList) indices
        |> sequence


sequence : List (Generator a) -> Generator (List a)
sequence =
    List.foldr (Random.map2 (::)) (Random.constant [])
