module Day12 exposing (afterExpansions, afterExpansionsWithin, parse, partOne)

{-| Day 12: Unfathomable Workshop. The fewest steps across a map made of rooms within rooms, far too large to draw.
-}

import Checked
import Day12.Best as Best
import Dict exposing (Dict)
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Set exposing (Set)
import Text


partOne : Part
partOne =
    afterExpansions 8


{-| The puzzle with another number of expansions, for the tests: the naive version can only draw the first few maps.
-}
afterExpansions : Int -> Part
afterExpansions =
    afterExpansionsWithin maxCells


{-| The same with another limit for the reference and the best version.
-}
afterExpansionsWithin : Int -> Int -> Part
afterExpansionsWithin limit expansions =
    { example = "12.txt"
    , naive = Just (naive expansions)
    , reference = solve limit expansions
    , best = Just (solveBest limit expansions)
    }


{-| The largest map that the naive version draws, in cells. It bounds the walk to about a second and the memory to some
100 MB.
-}
maxDrawnCells : Int
maxDrawnCells =
    200000


{-| The most cells to measure: those of one diagram of every room, once per level. An unfavourable schematic takes some
25 µs for each, so the limit bounds the time to about 5 s. The memory is far from its limit, as only one room is searched
at a time.
-}
maxCells : Int
maxCells =
    200000



-- NAIVE: draws the map, then walks from the whole left column at once, one step at a time.


naive : Int -> Solver
naive expansions text =
    parse text
        |> Result.andThen (drawWorkshop expansions)
        |> Result.andThen walkAcross
        |> Puzzle.int


{-| The empty cells of the map, and its side. The power is rounded where it is large, which does not matter here.
-}
drawWorkshop : Int -> Schematic -> Result Error ( Int, Set Point )
drawWorkshop expansions { side, rooms } =
    let
        mapSide =
            side ^ (expansions + 2)

        expand room =
            Maybe.withDefault [] (Maybe.map .recursive (Dict.get room rooms))

        deploy room =
            Maybe.withDefault [] (Maybe.map .mundane (Dict.get room rooms))
    in
    if mapSide * mapSide > maxDrawnCells then
        Err Unsupported

    else
        List.foldl (\_ -> replaceEach expand) (expand 'T') (List.range 1 expansions)
            |> replaceEach deploy
            |> cells
            |> List.filter (\( _, cell ) -> cell == '.')
            |> List.map Tuple.first
            |> Set.fromList
            |> Tuple.pair mapSide
            |> Ok


replaceEach : (Char -> Diagram) -> Diagram -> Diagram
replaceEach diagramOf =
    List.concatMap (List.map diagramOf >> sideBySide)


sideBySide : List Diagram -> Diagram
sideBySide diagrams =
    case List.reverse diagrams of
        [] ->
            []

        last :: others ->
            List.foldl (List.map2 (++)) last others


walkAcross : ( Int, Set Point ) -> Result Error Int
walkAcross ( side, empty ) =
    let
        ( start, others ) =
            Set.partition (\( _, column ) -> column == 0) empty
    in
    walk (side - 1) 0 start others


walk : Int -> Int -> Set Point -> Set Point -> Result Error Int
walk lastColumn steps queue unvisited =
    if Set.isEmpty queue then
        Err NoAnswer

    else if List.any (\( _, column ) -> column == lastColumn) (Set.toList queue) then
        Ok steps

    else
        let
            next =
                Set.toList queue
                    |> List.concatMap (\cell -> List.map (\direction -> neighbour direction cell) directions)
                    |> List.filter (\cell -> Set.member cell unvisited)
        in
        walk lastColumn (steps + 1) (Set.fromList next) (List.foldl Set.remove unvisited next)



-- REFERENCE: a cell is a block of level 0, and a diagram filled with blocks of one level is a block of the next. Seen
-- from outside, a block is only the steps between the doors in the middle of its sides.


{-| For each door of a block, named by the direction it faces, the other doors in reach and the steps to them.
-}
type alias Block =
    Dict Direction (List ( Direction, Int ))


{-| A door of one of the blocks that make up a larger one: where that block is, and which way the door faces.
-}
type alias Door =
    ( Point, Direction )


solve : Int -> Int -> Solver
solve limit expansions text =
    parse text
        |> Result.andThen (refuseBeyond limit expansions)
        |> Result.andThen (measureWorkshop expansions)
        |> Puzzle.int


{-| The best version falls back on the reference for a schematic that it is not made for.
-}
solveBest : Int -> Int -> Solver
solveBest limit expansions text =
    let
        measureFast schematic =
            case Best.fewestSteps expansions schematic of
                Just steps ->
                    toAnswer steps

                Nothing ->
                    measureWorkshop expansions schematic
    in
    parse text
        |> Result.andThen (refuseBeyond limit expansions)
        |> Result.andThen measureFast
        |> Puzzle.int


refuseBeyond : Int -> Int -> Schematic -> Result Error Schematic
refuseBeyond limit expansions schematic =
    if Dict.size schematic.rooms * schematic.side * schematic.side * (expansions + 2) > limit then
        Err Unsupported

    else
        Ok schematic


measureWorkshop : Int -> Schematic -> Result Error Int
measureWorkshop expansions schematic =
    blocks schematic (expansions + 2) (Set.singleton 'T')
        |> Result.andThen (Dict.get 'T' >> Maybe.andThen (stepsBetween west east) >> toAnswer)


toAnswer : Maybe Int -> Result Error Int
toAnswer way =
    case way of
        Just steps ->
            if steps == tooFar then
                Err Unsupported

            else
                Ok steps

        Nothing ->
            Err NoAnswer


stepsBetween : Direction -> Direction -> Block -> Maybe Int
stepsBetween from to block =
    Dict.get from block
        |> Maybe.withDefault []
        |> List.filter (\( door, _ ) -> door == to)
        |> List.head
        |> Maybe.map Tuple.second


{-| The blocks of a level by name, only those that are asked for. It calls itself once per level.
-}
blocks : Schematic -> Int -> Set Char -> Result Error (Dict Char Block)
blocks schematic level names =
    if level == 0 then
        Ok (Dict.fromList [ ( '#', Dict.empty ), ( '.', emptyCell ) ])

    else
        let
            diagramOf =
                if level == 1 then
                    .mundane

                else
                    .recursive

            diagrams =
                Dict.filter (\name _ -> Set.member name names) schematic.rooms
                    |> Dict.map (\_ room -> diagramOf room)

            namesInside =
                Set.fromList (List.concat (List.concat (Dict.values diagrams)))
        in
        blocks schematic (level - 1) namesInside
            |> Result.andThen
                (\inside ->
                    Dict.toList diagrams
                        |> Results.traverse
                            (\( name, diagram ) ->
                                measure schematic.side (fill inside diagram) |> Result.map (Tuple.pair name)
                            )
                )
            |> Result.map Dict.fromList


{-| All four doors of an empty cell are the cell itself.
-}
emptyCell : Block
emptyCell =
    Dict.fromList (List.map (\from -> ( from, List.map (\to -> ( to, 0 )) directions )) directions)


fill : Dict Char Block -> Diagram -> Dict Point Block
fill inside diagram =
    cells diagram
        |> List.filterMap (\( point, name ) -> Dict.get name inside |> Maybe.map (Tuple.pair point))
        |> Dict.fromList


{-| The steps between the middle doors of a block made of the given ones. They describe it only if no other opening on
its border leads to one more opening, as a path could then use that one too.
-}
measure : Int -> Dict Point Block -> Result Error Block
measure side inside =
    let
        last =
            side - 1

        middle =
            side // 2

        openings =
            List.range 0 last
                |> List.concatMap
                    (\i -> [ ( ( 0, i ), north ), ( ( i, 0 ), west ), ( ( i, last ), east ), ( ( last, i ), south ) ])
                |> Set.fromList

        middleOpening ( down, right ) =
            ( ( middle + down * middle, middle + right * middle ), ( down, right ) )

        sideOpenings =
            Set.diff openings (Set.fromList (List.map middleOpening directions))

        leadsToAnother opening =
            Dict.keys (stepsFrom opening inside)
                |> List.any (\door -> door /= opening && Set.member door openings)

        waysFrom ( from, others ) =
            let
                steps =
                    stepsFrom (middleOpening from) inside
            in
            List.filterMap (\to -> Dict.get (middleOpening to) steps |> Maybe.map (Way from to)) others
    in
    if List.any leadsToAnother (Set.toList sideOpenings) then
        Err Unsupported

    else
        -- The way back is as long, so each pair of doors is measured once.
        [ ( north, [ west, east, south ] ), ( west, [ east, south ] ), ( east, [ south ] ) ]
            |> List.concatMap waysFrom
            |> List.foldl addWay Dict.empty
            |> Ok


type alias Way =
    { from : Direction, to : Direction, steps : Int }


addWay : Way -> Block -> Block
addWay { from, to, steps } block =
    let
        add door other =
            Dict.update door (\ways -> Just (( other, steps ) :: Maybe.withDefault [] ways))
    in
    block |> add from to |> add to from


{-| Dijkstra's algorithm: the fewest steps from a door to every door in reach.
-}
stepsFrom : Door -> Dict Point Block -> Dict Door Int
stepsFrom start inside =
    search inside (insert ( start, 0 ) Empty) Dict.empty


search : Dict Point Block -> Heap -> Dict Door Int -> Dict Door Int
search inside queue reached =
    case queue of
        Empty ->
            reached

        Node _ ( door, steps ) left right ->
            if Dict.member door reached then
                search inside (merge left right) reached

            else
                let
                    enqueue ( next, more ) =
                        insert ( next, addSteps steps more )
                in
                search inside
                    (List.foldl enqueue (merge left right) (doorsNextTo door inside))
                    (Dict.insert door steps reached)


{-| The door that faces this one, a step away in the next block, and the doors in reach inside the same block.
-}
doorsNextTo : Door -> Dict Point Block -> List ( Door, Int )
doorsNextTo ( point, direction ) inside =
    let
        sameBlock =
            Dict.get point inside
                |> Maybe.andThen (Dict.get direction)
                |> Maybe.withDefault []
                |> List.map (\( other, steps ) -> ( ( point, other ), steps ))

        nextPoint =
            neighbour direction point
    in
    if Dict.member nextPoint inside then
        ( ( nextPoint, opposite direction ), 1 ) :: sameBlock

    else
        sameBlock


{-| Beyond the exact range the steps stay at `tooFar`, as a detour may get there although the answer does not.
-}
addSteps : Int -> Int -> Int
addSteps steps more =
    Result.withDefault tooFar (Checked.add steps more)


tooFar : Int
tooFar =
    Checked.limit + 1



-- PRIORITY QUEUE, which elm/core does not have: a leftist heap. The path to the right is the shortest way out of every
-- node, so `merge` goes only O(log n) deep.


{-| The length of the path to the right, the nearest door with its steps, and the rest.
-}
type Heap
    = Empty
    | Node Int ( Door, Int ) Heap Heap


insert : ( Door, Int ) -> Heap -> Heap
insert item =
    merge (Node 1 item Empty Empty)


merge : Heap -> Heap -> Heap
merge one two =
    case ( one, two ) of
        ( Empty, _ ) ->
            two

        ( _, Empty ) ->
            one

        ( Node _ first left right, Node _ second otherLeft otherRight ) ->
            if Tuple.second first <= Tuple.second second then
                node first left (merge right two)

            else
                node second otherLeft (merge one otherRight)


node : ( Door, Int ) -> Heap -> Heap -> Heap
node item one two =
    if depth one >= depth two then
        Node (depth two + 1) item one two

    else
        Node (depth one + 1) item two one


depth : Heap -> Int
depth heap =
    case heap of
        Empty ->
            0

        Node length _ _ _ ->
            length



-- MAPS


{-| Row and column.
-}
type alias Point =
    ( Int, Int )


{-| Rows down and columns to the right.
-}
type alias Direction =
    ( Int, Int )


directions : List Direction
directions =
    [ north, west, east, south ]


north : Direction
north =
    ( -1, 0 )


west : Direction
west =
    ( 0, -1 )


east : Direction
east =
    ( 0, 1 )


south : Direction
south =
    ( 1, 0 )


opposite : Direction -> Direction
opposite ( down, right ) =
    ( -down, -right )


neighbour : Direction -> Point -> Point
neighbour ( down, right ) ( row, column ) =
    ( row + down, column + right )


cells : Diagram -> List ( Point, Char )
cells diagram =
    List.concat (List.indexedMap (\row -> List.indexedMap (\column cell -> ( ( row, column ), cell ))) diagram)



-- PARSER


{-| Every diagram is a square with this odd side, and every name on a recursive one is a room, as is `T`.
-}
type alias Schematic =
    { side : Int, rooms : Dict Char Room }


type alias Room =
    { recursive : Diagram, mundane : Diagram }


{-| Rows of room names, or of walls `#` and empty space `.`.
-}
type alias Diagram =
    List (List Char)


parse : String -> Result Error Schematic
parse text =
    Results.foldl addLine [] (Text.linesOfWords text)
        |> Result.andThen toSchematic


{-| A room as it is read: its name and the rows of both diagrams, the last one first.
-}
type alias Rows =
    ( Char, List (List Char) )


addLine : List String -> List Rows -> Result Error (List Rows)
addLine line rooms =
    case ( line, rooms ) of
        ( [ "Room", title ], _ ) ->
            case String.toList title of
                [ '"', name, '"', ':' ] ->
                    Ok (( name, [] ) :: rooms)

                _ ->
                    Err Malformed

        ( [ row ], ( name, rows ) :: others ) ->
            Ok (( name, String.toList row :: rows ) :: others)

        _ ->
            Err Malformed


toSchematic : List Rows -> Result Error Schematic
toSchematic list =
    case list of
        [] ->
            Err NoAnswer

        ( _, firstRows ) :: _ ->
            let
                side =
                    List.length firstRows // 2

                toRoom ( name, rows ) =
                    ( name
                    , { recursive = List.reverse (List.drop side rows), mundane = List.reverse (List.take side rows) }
                    )

                rooms =
                    Dict.fromList (List.map toRoom list)

                isSquare diagram =
                    List.length diagram == side && List.all (\row -> List.length row == side) diagram

                isValid { recursive, mundane } =
                    isSquare recursive
                        && isSquare mundane
                        && List.all (List.all (\name -> Dict.member name rooms)) recursive
                        && List.all (List.all (\cell -> cell == '#' || cell == '.')) mundane
            in
            if
                (modBy 2 side == 1)
                    && (Dict.size rooms == List.length list)
                    && Dict.member 'T' rooms
                    && List.all isValid (Dict.values rooms)
            then
                Ok { side = side, rooms = rooms }

            else
                Err Malformed
