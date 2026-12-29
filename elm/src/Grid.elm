module Grid exposing
    ( Direction(..)
    , Grid
    , Position
    , at
    , cells
    , directions
    , find
    , fromRows
    , isRectangle
    , neighbour
    , neighbours
    , opposite
    )

{-| Two-dimensional maps: positions, directions, and the text of a map.
-}

import Array exposing (Array)



-- POSITIONS


{-| Row and column, from 0.
-}
type alias Position =
    ( Int, Int )


type Direction
    = Up
    | Down
    | Left
    | Right


directions : List Direction
directions =
    [ Up, Down, Left, Right ]


opposite : Direction -> Direction
opposite direction =
    case direction of
        Up ->
            Down

        Down ->
            Up

        Left ->
            Right

        Right ->
            Left


neighbour : Direction -> Position -> Position
neighbour direction ( row, column ) =
    case direction of
        Up ->
            ( row - 1, column )

        Down ->
            ( row + 1, column )

        Left ->
            ( row, column - 1 )

        Right ->
            ( row, column + 1 )


neighbours : Position -> List Position
neighbours position =
    List.map (\direction -> neighbour direction position) directions


{-| Every element of the rows with its position, row by row.
-}
cells : List (List a) -> List ( Position, a )
cells rows =
    List.concat (List.indexedMap (\row -> List.indexedMap (\column cell -> ( ( row, column ), cell ))) rows)



-- MAPS OF TEXT


{-| The rows of a map, which may differ in length. They must be ASCII, so that a column is an index into the text.
-}
type alias Grid =
    Array String


fromRows : List String -> Grid
fromRows =
    Array.fromList


{-| Whether all the rows have the same length.
-}
isRectangle : List String -> Bool
isRectangle rows =
    case rows of
        [] ->
            True

        first :: others ->
            List.all (\row -> String.length row == String.length first) others


{-| The tile at a position, or an empty string outside the map. A string and not a `Maybe Char`, which costs more to
make and to compare.
-}
at : Position -> Grid -> String
at ( row, column ) grid =
    if column < 0 then
        -- `String.slice` would count from the end of the row.
        ""

    else
        case Array.get row grid of
            Just tiles ->
                String.slice column (column + 1) tiles

            Nothing ->
                ""


{-| All the positions of a tile, row by row.
-}
find : String -> Grid -> List Position
find tile grid =
    Array.toIndexedList grid
        |> List.concatMap (\( row, tiles ) -> List.map (Tuple.pair row) (String.indexes tile tiles))
