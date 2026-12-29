module Day03Test exposing (suite)

import Check
import Day03 exposing (Rotation(..))
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day03.partOne, Day03.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 3"
        [ describe "example"
            [ test "part one" <|
                \_ -> Check.answer [ Day03.partOne ] (example "03.txt") "5"
            , test "part two" <|
                \_ -> Check.answer [ Day03.partTwo ] (example "03.txt") "6"
            ]
        , describe "a tilted square that touches every edge of the map"
            [ test "leaning right, part one" <|
                \_ -> Check.answer [ Day03.partOne ] (map leaningRight) "0"
            , test "leaning right, part two" <|
                \_ -> Check.answer [ Day03.partTwo ] (map leaningRight) "1"
            , test "leaning left, part one" <|
                \_ -> Check.answer [ Day03.partOne ] (map (List.map String.reverse leaningRight)) "0"
            , test "leaning left, part two" <|
                \_ -> Check.answer [ Day03.partTwo ] (map (List.map String.reverse leaningRight)) "1"
            , test "without the upper edge" <|
                \_ -> Check.answer both (map (List.drop 1 leaningRight)) "0"
            , test "without the lower edge" <|
                \_ -> Check.answer both (map (List.take 3 leaningRight)) "0"
            , test "without the left edge" <|
                \_ -> Check.answer both (map (List.map (String.dropLeft 1) leaningRight)) "0"
            , test "without the right edge" <|
                \_ -> Check.answer both (map (List.map (String.dropRight 1) leaningRight)) "0"
            ]
        , describe "no square"
            [ test "a rectangle" <|
                \_ -> Check.answer both (map [ "#..#", "#..#" ]) "0"
            , test "a parallelogram" <|
                \_ -> Check.answer both (map [ ".##", "##." ]) "0"
            , test "a rhombus" <|
                \_ -> Check.answer both (map [ "..#..", "#...#", "..#.." ]) "0"
            , test "three corners" <|
                \_ -> Check.answer both (map [ "#.#", "...", "#.." ]) "0"
            , test "one tree" <|
                \_ -> Check.answer both "#" "0"
            , test "no trees" <|
                \_ -> Check.answer both (map [ "...", "..." ]) "0"
            ]
        , describe "maps full of trees" <|
            List.map fullMap [ ( 1, 9 ), ( 9, 1 ), ( 2, 2 ), ( 7, 7 ), ( 4, 11 ), ( 11, 4 ) ]
        , describe "format"
            [ test "blank lines and \\r\\n" <|
                \_ -> Check.answer both "\n##\u{000D}\n\u{000D}\n##\u{000D}\n\n" "1"
            , test "no line break at the end" <|
                \_ -> Check.answer both "##\n##" "1"
            , test "empty input" <|
                \_ -> Check.error both "" NoAnswer
            , test "only blank lines" <|
                \_ -> Check.error both "\n\u{000D}\n\n" NoAnswer
            , test "a short row" <|
                \_ -> Check.error both (map [ "##", "##", "#" ]) Malformed
            , test "a long row" <|
                \_ -> Check.error both (map [ "##", "###", "##" ]) Malformed
            , test "an unknown character" <|
                \_ -> Check.error both (map [ "##", "#x" ]) Malformed
            , test "spaces around the rows" <|
                \_ -> Check.answer both " ##\n##\t \n" "1"
            , test "a no-break space" <|
                \_ -> Check.error both "##\u{00A0}\n##\u{00A0}" Malformed
            ]
        , describe "the limit"
            [ test "just enough" <|
                \_ -> Check.answer [ within 2 ] (map [ "##", "##" ]) "1"
            , test "counts no more pairs than the lower row has trees" <|
                \_ -> Check.answer [ within 1 ] (map [ "#", ".", "." ]) "0"
            , test "one pair too many" <|
                \_ -> Check.error [ within 1 ] (map [ "##", "##" ]) Unsupported
            , test "a large map full of trees" <|
                \_ -> Check.error [ Day03.partTwo ] (map (full 250 250)) Unsupported
            ]
        , describe "random maps"
            [ test "part one" <|
                \_ -> Check.random 500 smallMap Day03.partOne
            , test "part two" <|
                \_ -> Check.random 500 smallMap Day03.partTwo
            ]
        ]


{-| Its sides go one step along one axis and two along the other.
-}
leaningRight : List String
leaningRight =
    [ ".#.."
    , "...#"
    , "#..."
    , "..#."
    ]


{-| The reference alone, with its limit lowered.
-}
within : Int -> Part
within limit =
    Check.only (Day03.solveWithin limit Upright)


{-| A square at any rotation fits exactly into an upright one. One with sides of `size` steps contains `size` such
squares, itself included, as the corner on its upper side can be in `size` places.
-}
fullMap : ( Int, Int ) -> Test
fullMap ( height, width ) =
    let
        upright size =
            (height - size) * (width - size)

        sizes =
            List.range 1 (min height width - 1)
    in
    describe (String.fromInt height ++ " × " ++ String.fromInt width)
        [ test "part one" <|
            \_ ->
                Check.answer [ Day03.partOne ]
                    (map (full height width))
                    (String.fromInt (List.sum (List.map upright sizes)))
        , test "part two" <|
            \_ ->
                Check.answer [ Day03.partTwo ]
                    (map (full height width))
                    (String.fromInt (List.sum (List.map (\size -> size * upright size) sizes)))
        ]


full : Int -> Int -> List String
full height width =
    List.repeat height (String.repeat width "#")


{-| Up to nine rows and columns, sparse to dense. A map without rows has no answer.
-}
smallMap : Generator String
smallMap =
    Random.map3 (\height width density -> ( height, width, density )) (Random.int 0 9) (Random.int 1 9) (Random.int 1 9)
        |> Random.andThen
            (\( height, width, density ) ->
                Random.list height (Random.map String.concat (Random.list width (cell density)))
            )
        |> Random.map map


{-| A tree in `density` of ten cells.
-}
cell : Int -> Generator String
cell density =
    Random.int 1 10
        |> Random.map
            (\number ->
                if number <= density then
                    "#"

                else
                    "."
            )


map : List String -> String
map rows =
    String.join "\n" rows
