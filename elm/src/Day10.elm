module Day10 exposing (partOne, partTwo, partTwoWithin)

{-| Day 10: Icy Expanse. The fewest instructions that bring all robots of a region into shelters, multiplied over the
regions. An instruction goes to one robot in part one and to all of them in part two.

Crystals must divide a region into compartments with one robot each. Robots that share one could block each other, and
the puzzle does not say how a broadcast resolves that.

-}

import Array exposing (Array)
import Checked
import Day10.Best as Best
import Dict exposing (Dict)
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Set exposing (Set)
import Text


partOne : Part
partOne =
    { example = "10.txt", naive = Just (naive moveOne), reference = solveOne, best = Nothing }


partTwo : Part
partTwo =
    partTwoWithin maxStates


{-| Part two with another limit for the reference and best, so that a test can reach it.
-}
partTwoWithin : Int -> Part
partTwoWithin limit =
    { example = "10.txt"
    , naive = Just (naive moveAll)
    , reference = solveTwo fewestBroadcasts limit
    , best = Just (solveTwo bestBroadcasts limit)
    }


{-| How many states part two may store for the whole input, those in the tables of its estimates included. The worst
inputs we could make reach it after 4 to 7 seconds, in less than 200 MB of heap.
-}
maxStates : Int
maxStates =
    2 ^ 19


{-| In how many ways the robots of an input can be placed at most, each way counted once for every robot, before the
naive version refuses it. Up to here it takes about 4 seconds.
-}
maxPlacements : Int
maxPlacements =
    500000


{-| Two robots get a table of exact answers if they can be placed in at most this many ways. A larger table takes more
time than it saves.
-}
maxTableSize : Int
maxTableSize =
    4096



-- NAIVE: a breadth-first search over the positions of all robots together, on the map itself.


naive : (Map -> List Position -> List (List Position)) -> Solver
naive instructions =
    productOverRegions maxPlacements
        (\allowance map compartments ->
            placements compartments
                |> Result.andThen (Checked.mul (List.length compartments))
                |> Result.andThen
                    (\size ->
                        if size > allowance then
                            Err Unsupported

                        else
                            fewestSteps (instructions map) (isSheltered map) (List.map .robot compartments)
                                |> Result.map (\fewest -> ( fewest, allowance - size ))
                    )
        )


fewestSteps : (List Position -> List (List Position)) -> (List Position -> Bool) -> List Position -> Result Error Int
fewestSteps next isGoal start =
    let
        addPlacement robots ( layer, seen ) =
            if Set.member robots seen then
                ( layer, seen )

            else
                ( robots :: layer, Set.insert robots seen )

        search steps layer seen =
            if List.isEmpty layer then
                Err NoAnswer

            else if List.any isGoal layer then
                Ok steps

            else
                let
                    ( nextLayer, nowSeen ) =
                        List.foldl addPlacement ( [], seen ) (List.concatMap next layer)
                in
                search (steps + 1) nextLayer nowSeen
    in
    search 0 [ start ] (Set.singleton start)


{-| Where the robots can be after an instruction to one of them.
-}
moveOne : Map -> List Position -> List (List Position)
moveOne map robots =
    case robots of
        [] ->
            []

        robot :: others ->
            List.map (\direction -> move map direction robot :: others) directions
                ++ List.map (\moved -> robot :: moved) (moveOne map others)


{-| Where the robots can be after an instruction to all of them.
-}
moveAll : Map -> List Position -> List (List Position)
moveAll map robots =
    List.map (\direction -> List.map (move map direction) robots) directions


move : Map -> Direction -> Position -> Position
move map direction position =
    let
        target =
            neighbour direction position
    in
    if isOpen map target then
        target

    else
        position


isSheltered : Map -> List Position -> Bool
isSheltered map robots =
    List.all (\position -> at map position == "S") robots



-- REFERENCE, PART ONE: robots in compartments of their own never meet, so each goes to its nearest shelter.


solveOne : Solver
solveOne =
    productOverRegions 0 (\allowance _ compartments -> Ok ( List.sum (List.map .toShelter compartments), allowance ))



-- REFERENCE, PART TWO: A* over the states of a region, the tiles of all its robots together.


solveTwo : (List Room -> List (List Table) -> Int -> Result Error ( Int, Int )) -> Int -> Solver
solveTwo search limit =
    productOverRegions limit
        (\allowance _ compartments ->
            -- A state is smaller than the number of placements, so this makes sure that every state is exact. It also
            -- bounds the number of robots, before any pairs of them are listed.
            placements compartments
                |> Result.andThen
                    (\_ ->
                        let
                            rooms =
                                nobody :: List.map toRoom compartments

                            stillAllowed =
                                allowance - List.sum (List.concat (forPairs tableSize rooms))
                        in
                        if stillAllowed < 0 then
                            Err Unsupported

                        else
                            search rooms (forPairs tableOf rooms) stillAllowed
                    )
        )


{-| The tiles of all robots packed into one number. The digits are the tiles, their bases the sizes of the rooms.
-}
type alias State =
    Int


pack : List Room -> List Tile -> State
pack rooms tiles =
    List.map2 (\{ size } tile -> ( size, tile )) rooms tiles
        |> List.foldl (\( size, tile ) state -> state * size + tile) 0


unpack : List Room -> State -> List Tile
unpack rooms state =
    List.foldr (\{ size } ( rest, tiles ) -> ( Checked.floorDiv rest size, modBy size rest :: tiles )) ( state, [] ) rooms
        |> Tuple.second


{-| What a region needs for its search: the moves of all robots for every direction, and the tables of the estimates.
-}
type alias Plan =
    { rooms : List Room
    , moves : List (List (Array Tile))
    , tables : List (List Table)
    }


{-| `fewest` has the fewest broadcasts known for every state stored so far, and `allowance` says how many more may be
stored.
-}
type alias Search =
    { fewest : Dict State Int
    , allowance : Int
    , queue : Queue
    }


{-| A stack of states for every estimated total of broadcasts: `current` for the total that is being searched, `later`
for the larger ones. Each state stands with the broadcasts made to reach it.
-}
type alias Queue =
    { total : Int
    , current : List ( Int, State )
    , later : Dict Int (List ( Int, State ))
    }


{-| The fewest broadcasts that shelter all robots at the same time, and how many more states may be stored.
-}
fewestBroadcasts : List Room -> List (List Table) -> Int -> Result Error ( Int, Int )
fewestBroadcasts rooms tables allowance =
    let
        plan =
            { rooms = rooms, moves = byDirection rooms, tables = tables }
    in
    { fewest = Dict.empty, allowance = allowance, queue = { total = 0, current = [], later = Dict.empty } }
        |> visit plan 0 (List.map .start rooms)
        |> expand plan


{-| The same search with cheaper steps. It leaves out `nobody`, the first room, whose tile is always 0.
-}
bestBroadcasts : List Room -> List (List Table) -> Int -> Result Error ( Int, Int )
bestBroadcasts rooms tables allowance =
    Best.fewestBroadcasts (\tiles -> estimate tables (0 :: tiles) 0) (List.drop 1 rooms) allowance


{-| Takes state after state off the queue. An estimate is never too high, and a broadcast lowers it by at most one. So
the totals never fall, and the first state that comes off with nothing left to do took the fewest broadcasts.
-}
expand : Plan -> Search -> Result Error ( Int, Int )
expand plan search =
    let
        { total, current, later } =
            search.queue
    in
    if search.allowance < 0 then
        Err Unsupported

    else
        case current of
            [] ->
                if Dict.isEmpty later then
                    Err NoAnswer

                else
                    expand plan { search | queue = nextTotal search.queue }

            ( made, state ) :: waiting ->
                if made == total then
                    Ok ( made, search.allowance )

                else
                    let
                        withoutState =
                            { search | queue = { total = total, current = waiting, later = later } }
                    in
                    if isOutdated made state search then
                        expand plan withoutState

                    else
                        expand plan (visitNeighbours plan (made + 1) (unpack plan.rooms state) withoutState)


{-| Whether a shorter way to this state was found after it was queued.
-}
isOutdated : Int -> State -> Search -> Bool
isOutdated made state search =
    case Dict.get state search.fewest of
        Just fewest ->
            fewest < made

        Nothing ->
            False


visitNeighbours : Plan -> Int -> List Tile -> Search -> Search
visitNeighbours plan made tiles search =
    List.foldl (\moves -> visit plan made (List.map2 follow moves tiles)) search plan.moves


{-| Stores a state, unless it is known with as few broadcasts, and queues it, unless it can never lead to the shelters.
States of the second kind count too, as their estimates take as long.
-}
visit : Plan -> Int -> List Tile -> Search -> Search
visit plan made tiles search =
    let
        state =
            pack plan.rooms tiles

        store allowance =
            { fewest = Dict.insert state made search.fewest
            , allowance = allowance
            , queue =
                case estimate plan.tables tiles 0 of
                    Just remaining ->
                        push (made + remaining) ( made, state ) search.queue

                    Nothing ->
                        search.queue
            }
    in
    case Dict.get state search.fewest of
        Just known ->
            if made < known then
                store search.allowance

            else
                search

        Nothing ->
            store (search.allowance - 1)


push : Int -> ( Int, State ) -> Queue -> Queue
push total entry queue =
    if total == queue.total then
        { queue | current = entry :: queue.current }

    else
        { queue | later = Dict.update total (\stack -> Just (entry :: Maybe.withDefault [] stack)) queue.later }


nextTotal : Queue -> Queue
nextTotal { total, later } =
    { total = total + 1
    , current = Maybe.withDefault [] (Dict.get (total + 1) later)
    , later = Dict.remove (total + 1) later
    }



-- ESTIMATES: the largest of the exact answers for one robot alone and for two robots.


{-| The fewest broadcasts that shelter two robots at the same time, for all their tiles, or `Nothing` where none do. The
index is a state of the two, and the number the size of the second room.
-}
type Table
    = Table Int (Array (Maybe Int))
    | NoTable


{-| For every room a list with something for each of the later ones.
-}
forPairs : (Room -> Room -> a) -> List Room -> List (List a)
forPairs combine rooms =
    case rooms of
        [] ->
            []

        room :: later ->
            List.map (combine room) later :: forPairs combine later


{-| Every robot has a table with `nobody`, whatever the size of its room. 0 means no table.
-}
tableSize : Room -> Room -> Int
tableSize first second =
    if first.size > 1 && first.size * second.size > maxTableSize then
        0

    else
        first.size * second.size


{-| Filled backwards from the shelters.
-}
tableOf : Room -> Room -> Table
tableOf first second =
    let
        size =
            tableSize first second

        mark broadcasts tile other ( layer, table ) =
            let
                index =
                    tile * second.size + other
            in
            case Array.get index table of
                Just Nothing ->
                    ( ( tile, other ) :: layer, Array.set index (Just broadcasts) table )

                _ ->
                    ( layer, table )

        markAll broadcasts tiles others marked =
            List.foldl (\tile before -> List.foldl (mark broadcasts tile) before others) marked tiles

        originsOfBoth =
            List.map2 Tuple.pair first.origins second.origins

        markOrigins broadcasts ( tile, other ) marked =
            List.foldl
                (\( origins, others ) -> markAll broadcasts (originsOf tile origins) (originsOf other others))
                marked
                originsOfBoth

        fill broadcasts ( layer, table ) =
            if List.isEmpty layer then
                table

            else
                fill (broadcasts + 1) (List.foldl (markOrigins (broadcasts + 1)) ( [], table ) layer)
    in
    if size == 0 then
        NoTable

    else
        ( [], Array.repeat size Nothing )
            |> markAll 0 first.shelters second.shelters
            |> fill 0
            |> Table second.size


{-| `Nothing` if some robots can never be sheltered together.
-}
estimate : List (List Table) -> List Tile -> Int -> Maybe Int
estimate tables tiles highest =
    case ( tables, tiles ) of
        ( tablesOfFirst :: otherTables, first :: others ) ->
            case estimatePairs tablesOfFirst first others highest of
                Just higher ->
                    estimate otherTables others higher

                Nothing ->
                    Nothing

        _ ->
            Just highest


{-| The first robot with each of the others.
-}
estimatePairs : List Table -> Tile -> List Tile -> Int -> Maybe Int
estimatePairs tables first others highest =
    case ( tables, others ) of
        ( (Table size broadcasts) :: otherTables, second :: rest ) ->
            case Array.get (first * size + second) broadcasts of
                Just (Just fewest) ->
                    estimatePairs otherTables first rest (max fewest highest)

                _ ->
                    Nothing

        ( NoTable :: otherTables, _ :: rest ) ->
            estimatePairs otherTables first rest highest

        _ ->
            Just highest



-- ROOMS: compartments with numbered tiles.


type alias Tile =
    Int


{-| `moves` and `origins` have an entry for every direction: where a broadcast takes a robot from each tile, and from
which tiles it brings one there. A robot that a crystal stops stays where it is.
-}
type alias Room =
    { size : Int
    , start : Tile
    , shelters : List Tile
    , moves : List (Array Tile)
    , origins : List (Array (List Tile))
    }


{-| A robot alone is a pair with this one, which is always sheltered. As the first room it does not change a state.
-}
nobody : Room
nobody =
    { size = 1
    , start = 0
    , shelters = [ 0 ]
    , moves = List.map (\_ -> Array.fromList [ 0 ]) directions
    , origins = List.map (\_ -> Array.fromList [ [ 0 ] ]) directions
    }


toRoom : Compartment -> Room
toRoom { robot, tiles, shelters } =
    let
        size =
            List.length tiles

        numbers =
            Dict.fromList (List.indexedMap (\tile position -> ( position, tile )) tiles)

        numberOf position =
            Maybe.withDefault 0 (Dict.get position numbers)

        movesTo direction =
            List.indexedMap (\tile position -> Maybe.withDefault tile (Dict.get (neighbour direction position) numbers)) tiles

        addOrigin ( from, to ) origins =
            Array.set to (from :: originsOf to origins) origins

        moves =
            List.map movesTo directions
    in
    { size = size
    , start = numberOf robot
    , shelters = List.map numberOf shelters
    , moves = List.map Array.fromList moves
    , origins = List.map (List.indexedMap Tuple.pair >> List.foldl addOrigin (Array.repeat size [])) moves
    }


follow : Array Tile -> Tile -> Tile
follow moves tile =
    Maybe.withDefault tile (Array.get tile moves)


originsOf : Tile -> Array (List Tile) -> List Tile
originsOf tile origins =
    Maybe.withDefault [] (Array.get tile origins)


{-| For every direction the moves of all rooms.
-}
byDirection : List Room -> List (List (Array Tile))
byDirection rooms =
    List.foldr (\room moves -> List.map2 (::) room.moves moves) (List.map (\_ -> []) directions) rooms



-- COMPARTMENTS


{-| All the tiles that a robot can reach, and how far the nearest shelter is.
-}
type alias Compartment =
    { robot : Position
    , tiles : List Position
    , shelters : List Position
    , toShelter : Int
    }


{-| The product of what `fewest` finds for each region. It also gets what is left of the limit, and returns what
it leaves for the regions after it.
-}
productOverRegions : Int -> (Int -> Map -> List Compartment -> Result Error ( Int, Int )) -> Solver
productOverRegions limit fewest text =
    let
        multiply map ( product, allowance ) =
            Results.traverse (explore map) (robotsOn map)
                |> Result.andThen (Results.traverse (toCompartment map))
                |> Result.andThen (fewest allowance map)
                |> Result.andThen
                    (\( instructions, stillAllowed ) ->
                        Checked.mul product instructions |> Result.map (\newProduct -> ( newProduct, stillAllowed ))
                    )
    in
    parse text
        |> Result.andThen (Results.foldl multiply ( 1, limit ))
        |> Result.map Tuple.first
        |> Puzzle.int


{-| The distance of every tile that this robot can reach, unless it can reach another robot.
-}
explore : Map -> Position -> Result Error ( Position, Dict Position Int )
explore map robot =
    let
        distances =
            flood map 0 [ robot ] Dict.empty
    in
    if List.length (List.filter (\position -> at map position == "@") (Dict.keys distances)) > 1 then
        Err Unsupported

    else
        Ok ( robot, distances )


toCompartment : Map -> ( Position, Dict Position Int ) -> Result Error Compartment
toCompartment map ( robot, distances ) =
    let
        shelters =
            Dict.filter (\position _ -> at map position == "S") distances
    in
    case List.minimum (Dict.values shelters) of
        Just toShelter ->
            Ok { robot = robot, tiles = Dict.keys distances, shelters = Dict.keys shelters, toShelter = toShelter }

        Nothing ->
            Err NoAnswer


{-| The distance of every tile that can be reached, going outwards one layer at a time.
-}
flood : Map -> Int -> List Position -> Dict Position Int -> Dict Position Int
flood map distance reached distances =
    let
        visitTile position ( layer, seen ) =
            if Dict.member position seen || not (isOpen map position) then
                ( layer, seen )

            else
                ( position :: layer, Dict.insert position distance seen )
    in
    case List.foldl visitTile ( [], distances ) reached of
        ( [], all ) ->
            all

        ( layer, more ) ->
            flood map (distance + 1) (List.concatMap neighbours layer) more


{-| In how many ways the robots can be placed in their compartments.
-}
placements : List Compartment -> Result Error Int
placements compartments =
    Results.foldl (\{ tiles } -> Checked.mul (List.length tiles)) 1 compartments



-- MAP


{-| The rows of a region. They may differ in length: everything outside them is crystal.
-}
type alias Map =
    Array String


{-| Row and column.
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


{-| The tile at a position, or an empty string outside the rows.
-}
at : Map -> Position -> String
at map ( row, column ) =
    case Array.get row map of
        Just tiles ->
            String.slice column (column + 1) tiles

        Nothing ->
            ""


isOpen : Map -> Position -> Bool
isOpen map position =
    case at map position of
        "" ->
            False

        "#" ->
            False

        _ ->
            True


robotsOn : Map -> List Position
robotsOn map =
    Array.toIndexedList map
        |> List.concatMap (\( row, tiles ) -> List.map (Tuple.pair row) (String.indexes "@" tiles))


{-| The regions, separated by blank lines.
-}
parse : String -> Result Error (List Map)
parse text =
    case Result.map regions (Results.traverse parseRow (Text.lines text)) of
        Ok [] ->
            Err NoAnswer

        outcome ->
            outcome


{-| A blank line becomes an empty row. Blanks at the end of a row are ignored, but not those before it.
-}
parseRow : String -> Result Error String
parseRow line =
    case Text.words line of
        [] ->
            Ok ""

        [ row ] ->
            if String.startsWith row line && String.all isTile row then
                Ok row

            else
                Err Malformed

        _ ->
            Err Malformed


isTile : Char -> Bool
isTile char =
    char == '#' || char == '.' || char == '@' || char == 'S'


regions : List String -> List Map
regions rows =
    let
        close region done =
            if List.isEmpty region then
                done

            else
                Array.fromList region :: done

        add row ( region, done ) =
            if row == "" then
                ( [], close region done )

            else
                ( row :: region, done )

        ( first, others ) =
            List.foldr add ( [], [] ) rows
    in
    close first others
