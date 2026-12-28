module Day09 exposing (naiveOneWithin, partOne, partTwo, solveTwoWithin)

{-| Day 9: Peaceful Parlor. The shapes of damaged traces on a board: those that follow from their neighbours, then those
that join all the traces into one circuit.
-}

import Checked
import Day09.Best as Best
import Dict exposing (Dict)
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Text


partOne : Part
partOne =
    { example = "09.txt", naive = Just (naiveOneWithin maxLooks), reference = solveOne, best = Just Best.solveOne }


partTwo : Part
partTwo =
    { example = "09.txt", naive = Just naiveTwo, reference = solveTwoWithin maxSteps, best = Just (Best.solveTwoWithin maxSteps) }


{-| The steps a search may take. Each looks at one trace of one board in O(log n) time and memory: together some seconds
at most, and well under the 2 GB of heap.
-}
maxSteps : Int
maxSteps =
    2 ^ 20


{-| How often the naive part one may look at a trace, some seconds. A board can need a sweep for every second column.
-}
maxLooks : Int
maxLooks =
    2000000


{-| The naive part two tries every way through the board: some 5 s for 34 traces, over 20 s for 36.
-}
maxTraces : Int
maxTraces =
    34



-- NAIVE, PART ONE: keeps every shape a trace may have, and crosses out those that fit no shape of a neighbour, in sweeps
-- over the whole board until nothing changes.


{-| The limit is a parameter for the tests.
-}
naiveOneWithin : Int -> Solver
naiveOneWithin looks text =
    parse text
        |> Result.map (Dict.map (\_ tile -> candidates tile))
        |> Result.andThen (sweep looks)
        |> Result.map (Dict.toList >> List.filterMap onlyCandidate)
        |> Result.andThen printTime
        |> Puzzle.int


candidates : Tile -> List Shape
candidates tile =
    case tile of
        Damaged ->
            shapes

        Trace shape ->
            [ shape ]


onlyCandidate : ( Position, List Shape ) -> Maybe ( Position, Shape )
onlyCandidate ( position, possible ) =
    case possible of
        [ shape ] ->
            Just ( position, shape )

        _ ->
            Nothing


sweep : Int -> Dict Position (List Shape) -> Result Error (Dict Position (List Shape))
sweep looks board =
    let
        ( changed, next ) =
            List.foldl crossOut ( False, board ) (Dict.keys board)
    in
    if looks < Dict.size board then
        Err Unsupported

    else if List.any List.isEmpty (Dict.values next) then
        Err NoAnswer

    else if changed then
        sweep (looks - Dict.size board) next

    else
        Ok next


crossOut : Position -> ( Bool, Dict Position (List Shape) ) -> ( Bool, Dict Position (List Shape) )
crossOut position ( changed, board ) =
    let
        possible at =
            Maybe.withDefault [] (Dict.get at board)

        fits shape direction =
            case Dict.get (neighbour direction position) board of
                Just others ->
                    List.any (\other -> connects (opposite direction) other == connects direction shape) others

                Nothing ->
                    not (connects direction shape)

        left =
            List.filter (\shape -> List.all (fits shape) directions) (possible position)
    in
    if List.length left < List.length (possible position) then
        ( True, Dict.insert position left board )

    else
        ( changed, board )



-- NAIVE, PART TWO: walks from the first trace in every possible way and keeps the walks that return to it after
-- visiting every trace.


naiveTwo : Solver
naiveTwo text =
    parse text
        |> Result.andThen
            (\sketch ->
                if Dict.size sketch > maxTraces then
                    Err Unsupported

                else
                    case circuits sketch of
                        [ circuit ] ->
                            printTime (Dict.toList circuit)

                        _ ->
                            Err NoAnswer
            )
        |> Puzzle.int


{-| Nothing is above the first trace or to its left, so it connects down and to the right. Leaving it to the right finds
each circuit once.
-}
circuits : Sketch -> List (Dict Position Shape)
circuits sketch =
    case Dict.toList sketch of
        ( start, tile ) :: _ ->
            List.filter (\shape -> shape.sides == [ Down, Right ]) (candidates tile)
                |> List.concatMap (\shape -> walk sketch start Right (neighbour Right start) (Dict.singleton start shape))

        [] ->
            []


{-| Not a tail call, but no deeper than `maxTraces`.
-}
walk : Sketch -> Position -> Direction -> Position -> Dict Position Shape -> List (Dict Position Shape)
walk sketch start heading position visited =
    let
        onwards shape =
            List.filter (\side -> side /= opposite heading) shape.sides
                |> List.concatMap
                    (\side -> walk sketch start side (neighbour side position) (Dict.insert position shape visited))
    in
    if position == start && heading == Up && Dict.size visited == Dict.size sketch then
        [ visited ]

    else if Dict.member position visited then
        []

    else
        case Dict.get position sketch of
            Just tile ->
                List.filter (connects (opposite heading)) (candidates tile)
                    |> List.concatMap onwards

            Nothing ->
                []



-- REFERENCE: decides sides, not shapes. Every trace has two joined sides in the end, which decides others in turn. In
-- part two a side that would close a circuit too early is cut, and where nothing follows, the search tries both ways.


solveOne : Solver
solveOne text =
    parse text
        |> Result.andThen (draw Nothing)
        |> Result.andThen deduce
        |> Result.andThen (shapesOf >> printTime)
        |> Puzzle.int


{-| The limit is a parameter for the tests: within 1 step it answers only where no guess is needed.
-}
solveTwoWithin : Int -> Solver
solveTwoWithin steps text =
    parse text
        |> Result.andThen
            (\sketch ->
                if Dict.isEmpty sketch || not (sameColours sketch) then
                    Err NoAnswer

                else
                    draw (Just { missing = Dict.size sketch, farEnds = Dict.empty }) sketch
            )
        |> Result.andThen deduce
        |> Result.andThen (\board -> search steps Nothing [ { board | unfinished = openTraces board } ])
        |> Result.andThen (shapesOf >> printTime)
        |> Puzzle.int


{-| Every step along a circuit changes the colour of a chessboard, so it has as many black traces as white ones.
-}
sameColours : Sketch -> Bool
sameColours sketch =
    Dict.foldl (\( row, column ) _ balance -> balance + 1 - 2 * modBy 2 (row + column)) 0 sketch == 0


{-| `toCheck` are the traces with a side decided since they were last looked at, `unfinished` those that the search has
yet to finish.
-}
type alias Board =
    { traces : Dict Position Sides
    , toCheck : List Position
    , circuit : Maybe Circuit
    , unfinished : List Position
    }


{-| The sides of a trace that connect, and those not decided yet. All others are cut.
-}
type alias Sides =
    { joined : List Direction, open : List Direction }


{-| What part two knows about the paths of joined traces: how many joints are missing in the whole board, and for each end
of a path the other one. A trace in the middle of a path keeps an old value that nobody reads.
-}
type alias Circuit =
    { missing : Int, farEnds : Dict Position Position }


{-| The board with the sides of the known traces decided.
-}
draw : Maybe Circuit -> Sketch -> Result Error Board
draw circuit sketch =
    let
        openSides position _ =
            { joined = [], open = List.filter (\side -> Dict.member (neighbour side position) sketch) directions }

        drawTile ( position, tile ) board =
            case tile of
                Damaged ->
                    Ok board

                Trace shape ->
                    Results.foldl (drawSide position shape) board directions

        drawSide position shape side board =
            if connects side shape then
                join position side board

            else
                cut position side board
    in
    Results.foldl drawTile
        { traces = Dict.map openSides sketch, toCheck = Dict.keys sketch, circuit = circuit, unfinished = [] }
        (Dict.toList sketch)


deduce : Board -> Result Error Board
deduce board =
    case board.toCheck of
        [] ->
            Ok board

        position :: rest ->
            case check position { board | toCheck = rest } of
                Ok next ->
                    deduce next

                Err error ->
                    Err error


check : Position -> Board -> Result Error Board
check position board =
    let
        { joined, open } =
            sidesOf position board

        possible =
            List.length joined + List.length open
    in
    if List.length joined > 2 || possible < 2 then
        Err NoAnswer

    else if List.length joined == 2 then
        Results.foldl (cut position) board open

    else if possible == 2 then
        Results.foldl (join position) board open

    else
        Ok board


sidesOf : Position -> Board -> Sides
sidesOf position board =
    Maybe.withDefault { joined = [], open = [] } (Dict.get position board.traces)


cut : Position -> Direction -> Board -> Result Error Board
cut position side board =
    let
        { joined, open } =
            sidesOf position board
    in
    if List.member side open then
        Ok (decide (\_ sides -> sides) position side board)

    else if List.member side joined then
        Err NoAnswer

    else
        Ok board


join : Position -> Direction -> Board -> Result Error Board
join position side board =
    let
        { joined, open } =
            sidesOf position board
    in
    if List.member side open then
        decide (::) position side board
            |> connectPaths position (neighbour side position)

    else if List.member side joined then
        Ok board

    else
        Err NoAnswer


{-| Decides an open side for both traces it lies between: `(::)` adds it to their joined sides, a cut adds it to nothing.
-}
decide : (Direction -> List Direction -> List Direction) -> Position -> Direction -> Board -> Board
decide addTo position side board =
    let
        other =
            neighbour side position

        close decided { joined, open } =
            { joined = addTo decided joined, open = List.filter (\direction -> direction /= decided) open }
    in
    { board
        | traces =
            board.traces
                |> Dict.update position (Maybe.map (close side))
                |> Dict.update other (Maybe.map (close (opposite side)))
        , toCheck = position :: other :: board.toCheck
    }


{-| Two paths become one. Unless it holds every trace, its ends must not meet: that would close a smaller circuit.
-}
connectPaths : Position -> Position -> Board -> Result Error Board
connectPaths one other board =
    case board.circuit of
        Nothing ->
            Ok board

        Just { missing, farEnds } ->
            let
                farEnd end =
                    Maybe.withDefault end (Dict.get end farEnds)

                ( first, last ) =
                    ( farEnd one, farEnd other )

                circuit =
                    { missing = missing - 1, farEnds = Dict.insert first last (Dict.insert last first farEnds) }

                next =
                    { board | circuit = Just circuit }
            in
            if circuit.missing == 1 then
                Ok next

            else
                (sidesOf first next).open
                    |> List.filter (\side -> neighbour side first == last)
                    |> Results.foldl (cut first) next


openTraces : Board -> List Position
openTraces board =
    Dict.keys (Dict.filter (\_ sides -> sides.open /= []) board.traces)


{-| Goes through the boards in the queue, the last one first, and stops at a second circuit.
-}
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
                    ( position :: rest, _ ) ->
                        case check position { board | toCheck = rest } of
                            Ok next ->
                                search (steps - 1) found (next :: others)

                            Err _ ->
                                search (steps - 1) found others

                    ( [], position :: rest ) ->
                        case (sidesOf position board).open of
                            [] ->
                                search (steps - 1) found ({ board | unfinished = rest } :: others)

                            side :: _ ->
                                search (steps - 1) found (guesses position side board ++ others)

                    ( [], [] ) ->
                        case found of
                            Nothing ->
                                search (steps - 1) (Just board) others

                            Just _ ->
                                Err NoAnswer


guesses : Position -> Direction -> Board -> List Board
guesses position side board =
    List.filterMap Result.toMaybe [ join position side board, cut position side board ]


shapesOf : Board -> List ( Position, Shape )
shapesOf board =
    let
        withSides joined =
            List.filter (\shape -> List.all (\side -> List.member side joined) shape.sides) shapes
    in
    Dict.toList board.traces
        |> List.concatMap (\( position, { joined } ) -> List.map (Tuple.pair position) (withSides joined))



-- SHAPES


type alias Shape =
    { tile : Char, sides : List Direction, baseTime : Int }


shapes : List Shape
shapes =
    [ Shape '|' [ Up, Down ] 2
    , Shape '-' [ Left, Right ] 3
    , Shape 'F' [ Down, Right ] 5
    , Shape '7' [ Down, Left ] 7
    , Shape 'L' [ Up, Right ] 11
    , Shape 'J' [ Up, Left ] 13
    ]


connects : Direction -> Shape -> Bool
connects direction shape =
    List.member direction shape.sides


printTime : List ( Position, Shape ) -> Result Error Int
printTime traces =
    Results.foldl
        (\( ( row, column ), { baseTime } ) total -> Checked.add total (baseTime * (1 + row + 1000 * column)))
        0
        traces



-- DIRECTIONS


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


{-| Row and column, from 0.
-}
type alias Position =
    ( Int, Int )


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



-- PARSER


{-| The traces of the board; every other position is an obstruction or outside.
-}
type alias Sketch =
    Dict Position Tile


type Tile
    = Damaged
    | Trace Shape


{-| Empty lines around the board are fine, one inside it is a row of the wrong length.
-}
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
    in
    if List.all (\row -> String.length row == width) rows then
        Results.foldl parseRow Dict.empty (List.indexedMap Tuple.pair rows)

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


parseRow : ( Int, String ) -> Sketch -> Result Error Sketch
parseRow ( row, line ) sketch =
    let
        addTile ( column, char ) known =
            if char == '#' then
                Ok known

            else
                Result.map (\tile -> Dict.insert ( row, column ) tile known) (parseTile char)
    in
    Results.foldl addTile sketch (List.indexedMap Tuple.pair (String.toList line))


parseTile : Char -> Result Error Tile
parseTile char =
    if char == '.' then
        Ok Damaged

    else
        List.filter (\shape -> shape.tile == char) shapes
            |> List.head
            |> Maybe.map Trace
            |> Result.fromMaybe Malformed
