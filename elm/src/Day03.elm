module Day03 exposing (Rotation(..), partOne, partTwo, solveWithin)

{-| Day 3: Foggy Forest. The number of squares on a map with a tree at each of their four corners.
-}

import Array
import Grid exposing (Grid, Position)
import List.Extra
import Puzzle exposing (Error(..), Part, Solver)
import Result.Extra
import Set exposing (Set)
import Text


partOne : Part
partOne =
    { example = "03.txt", naive = Just (naive Upright), reference = solveWithin maxPairs Upright, best = Nothing }


partTwo : Part
partTwo =
    { example = "03.txt", naive = Just (naive Any), reference = solveWithin maxPairs Any, best = Nothing }


{-| Which squares count: only those parallel to the map, or those at any rotation.
-}
type Rotation
    = Upright
    | Any


{-| The most pairs of trees the reference may have to try, which bounds its time to about ten seconds. It keeps
nothing per pair, so the memory depends on the map alone.
-}
maxPairs : Int
maxPairs =
    200000000


{-| The most trees for the naive version, which tries every two of them. That takes about a second.
-}
maxTrees : Int
maxTrees =
    3000



-- NAIVE: takes every tree with every other one as opposite corners, and looks up the two corners between them.


naive : Rotation -> Solver
naive rotation text =
    parse text
        |> Result.map (\{ cells } -> Set.fromList (Grid.find "#" cells))
        |> Result.Extra.filter Unsupported (\trees -> Set.size trees <= maxTrees)
        |> Result.map (\trees -> countDiagonals rotation trees // 2)
        |> Puzzle.int


{-| Every square has two diagonals. Each is found from its upper end only, or from the left one if it is level.
-}
countDiagonals : Rotation -> Set Position -> Int
countDiagonals rotation trees =
    let
        countFrom tree =
            List.Extra.count (\other -> tree < other && isDiagonal rotation trees tree other) all

        all =
            Set.toList trees
    in
    List.sum (List.map countFrom all)


{-| From the centre, half a diagonal leads to its ends, and the same turned by 90° to the other two corners. These
are cells only if the steps down and right have an even sum.
-}
isDiagonal : Rotation -> Set Position -> Position -> Position -> Bool
isDiagonal rotation trees ( row, column ) ( otherRow, otherColumn ) =
    let
        ( down, right ) =
            ( otherRow - row, otherColumn - column )

        ( cornerRow, cornerColumn ) =
            ( row + (down + right) // 2, column + (right - down) // 2 )
    in
    (rotation == Any || abs down == abs right)
        && (modBy 2 (down + right) == 0)
        && Set.member ( cornerRow, cornerColumn ) trees
        && Set.member ( row + otherRow - cornerRow, column + otherColumn - cornerColumn ) trees



-- REFERENCE: pairs the trees at both ends of one side and looks up the other two corners.
--
-- Walking round a square, each side is the previous one turned by 90°, so exactly one of the four goes right and not
-- up. Each square is counted from that side only.


solveWithin : Int -> Rotation -> Solver
solveWithin limit rotation text =
    let
        count forest =
            Ok (rowPairs rotation forest)
                |> Result.Extra.filter Unsupported (\pairs -> List.sum (List.map mostTreePairs pairs) <= limit)
                |> Result.map (List.map (countSquares forest.cells) >> List.sum)
    in
    parse text
        |> Result.andThen count
        |> Puzzle.int


{-| The rows of both ends of a side. The square of a side that goes `down` and `right` reaches `right` rows below its
lower end and `down` columns to the left of its upper one. It has to stay on the map.
-}
type alias RowPair =
    { upper : Row, lower : Row, down : Int, maxRight : Int }


rowPairs : Rotation -> Forest -> List RowPair
rowPairs rotation forest =
    let
        maxDown =
            case rotation of
                Upright ->
                    0

                Any ->
                    forest.width - 1

        pair upper lower =
            { upper = upper
            , lower = lower
            , down = lower.row - upper.row
            , maxRight = forest.height - 1 - lower.row
            }

        pairsOfFirst rows =
            case rows of
                upper :: _ ->
                    List.map (pair upper) (List.take (maxDown + 1) rows)

                [] ->
                    []
    in
    List.concatMap pairsOfFirst (List.Extra.tails forest.rows)


{-| The pairs of trees that `countSquares` tries, at most.
-}
mostTreePairs : RowPair -> Int
mostTreePairs { upper, lower, maxRight } =
    upper.trees * min lower.trees maxRight


countSquares : Grid -> RowPair -> Int
countSquares cells { upper, lower, down, maxRight } =
    let
        -- The lower columns lose their start on the way, as nothing left of one upper tree is right of the next.
        addSquares column ( count, lowerColumns ) =
            let
                further =
                    List.Extra.dropWhile (\end -> end <= column) lowerColumns
            in
            ( withSides column further count, further )

        withSides column ends count =
            case ends of
                [] ->
                    count

                end :: rest ->
                    let
                        right =
                            end - column
                    in
                    if right > maxRight then
                        count

                    else if
                        isTree cells (upper.row + right) (column - down)
                            && isTree cells (lower.row + right) (end - down)
                    then
                        withSides column rest (count + 1)

                    else
                        withSides column rest count
    in
    List.Extra.dropWhile (\column -> column < down) upper.columns
        |> List.foldl addSquares ( 0, lower.columns )
        |> Tuple.first


{-| Not with `Grid.at`: a tuple for each of the many lookups makes a full map take a third longer.
-}
isTree : Grid -> Int -> Int -> Bool
isTree cells row column =
    case Array.get row cells of
        Just line ->
            String.slice column (column + 1) line == "#"

        Nothing ->
            False



-- THE MAP


type alias Forest =
    { height : Int, width : Int, cells : Grid, rows : List Row }


{-| The columns of the trees in a row, in ascending order, and their number.
-}
type alias Row =
    { row : Int, columns : List Int, trees : Int }


parse : String -> Result Error Forest
parse text =
    let
        lines =
            Text.words text

        isMap =
            Grid.isRectangle lines && List.all (String.all (\cell -> cell == '#' || cell == '.')) lines
    in
    case ( lines, isMap ) of
        ( [], _ ) ->
            Err NoAnswer

        ( first :: _, True ) ->
            Ok
                { height = List.length lines
                , width = String.length first
                , cells = Grid.fromRows lines
                , rows = List.indexedMap readRow lines
                }

        _ ->
            Err Malformed


readRow : Int -> String -> Row
readRow row line =
    let
        columns =
            String.indexes "#" line
    in
    { row = row, columns = columns, trees = List.length columns }
