module Day09.Best exposing (solveOne, solveTwoWithin)

{-| Day 9, best version: the algorithm of the reference on a flat `Array` framed by obstructions, with the sides of a
trace as bits of one number. `Array` is a tree too, but a shallow one, and finds a position without comparing tuples.
-}

import Array exposing (Array)
import Bitwise
import Checked
import Puzzle exposing (Error(..), Solver)
import Results
import Text


solveOne : Solver
solveOne text =
    parse text
        |> Result.andThen
            (\sketch ->
                draw False sketch
                    |> Result.andThen deduce
                    |> Result.andThen (printTime sketch.traces)
            )
        |> Puzzle.int


{-| The search takes the same steps as that of the reference.
-}
solveTwoWithin : Int -> Solver
solveTwoWithin steps text =
    parse text
        |> Result.andThen
            (\sketch ->
                if List.isEmpty sketch.traces || not (sameColours sketch) then
                    Err NoAnswer

                else
                    draw True sketch
                        |> Result.andThen deduce
                        |> Result.andThen (searchFrom steps sketch.traces)
                        |> Result.andThen (printTime sketch.traces)
            )
        |> Puzzle.int


sameColours : Sketch -> Bool
sameColours { stride, traces } =
    List.foldl (\( at, _ ) balance -> balance + 1 - 2 * modBy 2 (at // stride + modBy stride at)) 0 traces == 0



-- BOARD


{-| `sides` has for each trace its joined sides in the lowest four bits and its open ones in the next four; 0 stands for
an obstruction. `farEnds` and `missing` count only with `oneCircuit`.
-}
type alias Board =
    { stride : Int
    , sides : Array Int
    , toCheck : List Int
    , oneCircuit : Bool
    , missing : Int
    , farEnds : Array Int
    , unfinished : List Int
    }


up : Int
up =
    1


down : Int
down =
    2


left : Int
left =
    4


right : Int
right =
    8


opposite : Int -> Int
opposite side =
    if side == up then
        down

    else if side == down then
        up

    else if side == left then
        right

    else
        left


neighbour : Int -> Int -> Int -> Int
neighbour stride side at =
    if side == up then
        at - stride

    else if side == down then
        at + stride

    else if side == left then
        at - 1

    else
        at + 1


has : Int -> Int -> Bool
has side mask =
    Bitwise.and side mask /= 0


joinedOf : Int -> Int
joinedOf sides =
    Bitwise.and 15 sides


openOf : Int -> Int
openOf sides =
    Bitwise.shiftRightBy 4 sides


count : Int -> Int
count mask =
    Bitwise.and 1 mask
        + Bitwise.and 1 (Bitwise.shiftRightBy 1 mask)
        + Bitwise.and 1 (Bitwise.shiftRightBy 2 mask)
        + Bitwise.shiftRightBy 3 mask


sidesAt : Int -> Board -> Int
sidesAt at board =
    Maybe.withDefault 0 (Array.get at board.sides)


{-| Calls the function for every side in the mask, unless one fails.
-}
forEach : (Int -> Board -> Result Error Board) -> Int -> Board -> Result Error Board
forEach action mask board =
    forEachFrom up action mask board


forEachFrom : Int -> (Int -> Board -> Result Error Board) -> Int -> Board -> Result Error Board
forEachFrom side action mask board =
    if side > mask then
        Ok board

    else if has side mask then
        case action side board of
            Ok next ->
                forEachFrom (2 * side) action mask next

            Err error ->
                Err error

    else
        forEachFrom (2 * side) action mask board


draw : Bool -> Sketch -> Result Error Board
draw oneCircuit { stride, tiles, traces } =
    let
        openTo at side =
            if Maybe.withDefault obstruction (Array.get (neighbour stride side at) tiles) == obstruction then
                0

            else
                16 * side

        openSides at tile =
            if tile == obstruction then
                0

            else
                openTo at up + openTo at down + openTo at left + openTo at right

        drawTile ( at, tile ) board =
            if tile == damaged then
                Ok board

            else
                case forEach (join at) tile board of
                    Ok next ->
                        forEach (cut at) (15 - tile) next

                    Err error ->
                        Err error
    in
    Results.foldl drawTile
        { stride = stride
        , sides = Array.indexedMap openSides tiles
        , toCheck = List.map Tuple.first traces
        , oneCircuit = oneCircuit
        , missing = List.length traces
        , farEnds =
            if oneCircuit then
                Array.initialize (Array.length tiles) identity

            else
                Array.empty
        , unfinished = []
        }
        traces


deduce : Board -> Result Error Board
deduce board =
    case board.toCheck of
        [] ->
            Ok board

        at :: rest ->
            case check at (withSides board.sides rest board) of
                Ok next ->
                    deduce next

                Err error ->
                    Err error


check : Int -> Board -> Result Error Board
check at board =
    let
        sides =
            sidesAt at board

        joined =
            count (joinedOf sides)

        open =
            openOf sides

        possible =
            joined + count open
    in
    if joined > 2 || possible < 2 then
        Err NoAnswer

    else if open == 0 then
        Ok board

    else if joined == 2 then
        forEach (cut at) open board

    else if possible == 2 then
        forEach (join at) open board

    else
        Ok board


cut : Int -> Int -> Board -> Result Error Board
cut at side board =
    let
        sides =
            sidesAt at board
    in
    if has side (openOf sides) then
        Ok (change at side sides (-16 * side) (-16 * opposite side) board)

    else if has side sides then
        Err NoAnswer

    else
        Ok board


join : Int -> Int -> Board -> Result Error Board
join at side board =
    let
        sides =
            sidesAt at board
    in
    if has side (openOf sides) then
        let
            next =
                change at side sides (-15 * side) (-15 * opposite side) board
        in
        if board.oneCircuit then
            connectPaths at (neighbour board.stride side at) next

        else
            Ok next

    else if has side sides then
        Ok board

    else
        Err NoAnswer


{-| Adds to the bits of both traces the side lies between: -16 closes an open side, -15 also joins it.
-}
change : Int -> Int -> Int -> Int -> Int -> Board -> Board
change at side sides here there board =
    let
        other =
            neighbour board.stride side at
    in
    withSides
        (board.sides
            |> Array.set at (sides + here)
            |> Array.set other (sidesAt other board + there)
        )
        (at :: other :: board.toCheck)
        board


{-| Like `{ board | sides = …, toCheck = … }`, which copies a record field by field through a slow generic loop.
-}
withSides : Array Int -> List Int -> Board -> Board
withSides sides toCheck { stride, oneCircuit, missing, farEnds, unfinished } =
    { stride = stride
    , sides = sides
    , toCheck = toCheck
    , oneCircuit = oneCircuit
    , missing = missing
    , farEnds = farEnds
    , unfinished = unfinished
    }


connectPaths : Int -> Int -> Board -> Result Error Board
connectPaths one other board =
    let
        first =
            farEnd one board

        last =
            farEnd other board

        next =
            { stride = board.stride
            , sides = board.sides
            , toCheck = board.toCheck
            , oneCircuit = board.oneCircuit
            , missing = board.missing - 1
            , farEnds = Array.set first last (Array.set last first board.farEnds)
            , unfinished = board.unfinished
            }
    in
    if next.missing == 1 then
        Ok next

    else
        forEach
            (\side now ->
                if neighbour now.stride side first == last then
                    cut first side now

                else
                    Ok now
            )
            (openOf (sidesAt first next))
            next


farEnd : Int -> Board -> Int
farEnd at board =
    Maybe.withDefault at (Array.get at board.farEnds)


searchFrom : Int -> List ( Int, Int ) -> Board -> Result Error Board
searchFrom steps traces board =
    let
        unfinished =
            List.map Tuple.first traces
                |> List.filter (\at -> openOf (sidesAt at board) /= 0)
    in
    search steps Nothing [ { board | unfinished = unfinished } ]


search : Int -> Maybe Board -> List Board -> Result Error Board
search steps found queue =
    case queue of
        [] ->
            Result.fromMaybe NoAnswer found

        board :: others ->
            if steps == 0 then
                Err Unsupported

            else
                case ( board.toCheck, board.unfinished ) of
                    ( at :: rest, _ ) ->
                        case check at (withSides board.sides rest board) of
                            Ok next ->
                                search (steps - 1) found (next :: others)

                            Err _ ->
                                search (steps - 1) found others

                    ( [], at :: rest ) ->
                        let
                            open =
                                openOf (sidesAt at board)
                        in
                        if open == 0 then
                            search (steps - 1) found ({ board | unfinished = rest } :: others)

                        else
                            search (steps - 1) found (guesses at (lowest open) board ++ others)

                    ( [], [] ) ->
                        case found of
                            Nothing ->
                                search (steps - 1) (Just board) others

                            Just _ ->
                                Err NoAnswer


guesses : Int -> Int -> Board -> List Board
guesses at side board =
    List.filterMap Result.toMaybe [ join at side board, cut at side board ]


lowest : Int -> Int
lowest mask =
    Bitwise.and mask -mask


printTime : List ( Int, Int ) -> Board -> Result Error Int
printTime traces board =
    Results.foldl
        (\( at, _ ) total ->
            let
                row =
                    at // board.stride - 1

                column =
                    modBy board.stride at
            in
            Checked.add total (baseTime (joinedOf (sidesAt at board)) * (1 + row + 1000 * column))
        )
        0
        traces


baseTime : Int -> Int
baseTime joined =
    case joined of
        3 ->
            2

        12 ->
            3

        10 ->
            5

        6 ->
            7

        9 ->
            11

        5 ->
            13

        _ ->
            0



-- PARSER


{-| A tile is the mask of its joined sides, or one of the two below. An obstruction ends each row, and a row of them lies
above and below the board, so every trace has four neighbours. Rows are `stride` apart.
-}
type alias Sketch =
    { stride : Int, tiles : Array Int, traces : List ( Int, Int ) }


damaged : Int
damaged =
    0


obstruction : Int
obstruction =
    -1


parse : String -> Result Error Sketch
parse text =
    let
        rows =
            Text.lines text
                |> List.map dropCarriageReturn
                |> dropEmpty
                |> List.reverse
                |> dropEmpty
                |> List.reverse

        width =
            Maybe.withDefault 0 (Maybe.map String.length (List.head rows))

        frame =
            String.repeat (width + 1) "#"
    in
    if List.all (\row -> String.length row == width) rows then
        String.toList (frame ++ String.join "#" rows ++ "#" ++ frame)
            |> Results.traverse parseTile
            |> Result.map
                (\tiles ->
                    { stride = width + 1
                    , tiles = Array.fromList tiles
                    , traces = List.filter (\( _, tile ) -> tile /= obstruction) (List.indexedMap Tuple.pair tiles)
                    }
                )

    else
        Err Malformed


dropCarriageReturn : String -> String
dropCarriageReturn line =
    if String.endsWith "\u{000D}" line then
        String.dropRight 1 line

    else
        line


dropEmpty : List String -> List String
dropEmpty rows =
    case rows of
        "" :: rest ->
            dropEmpty rest

        _ ->
            rows


parseTile : Char -> Result Error Int
parseTile char =
    case char of
        '#' ->
            Ok obstruction

        '.' ->
            Ok damaged

        '|' ->
            Ok (up + down)

        '-' ->
            Ok (left + right)

        'F' ->
            Ok (down + right)

        '7' ->
            Ok (down + left)

        'L' ->
            Ok (up + right)

        'J' ->
            Ok (up + left)

        _ ->
            Err Malformed
