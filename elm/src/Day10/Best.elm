module Day10.Best exposing (fewestBroadcasts)

{-| The search of day 10, part two, with cheaper steps than the reference. A state is unpacked only to estimate it: the
states around another one come from adding numbers. And the fewest broadcasts are in arrays where a region is small enough.
-}

import Array exposing (Array)
import Checked
import Dict exposing (Dict)
import Puzzle exposing (Error(..))


{-| The tiles of all robots packed into one number. The digits are the tiles, their bases the sizes of the rooms.
-}
type alias State =
    Int


{-| What this search needs to know about a room: `moves` has the target of every tile for each of the four directions.
-}
type alias Room room =
    { room | size : Int, start : Int, moves : List (Array Int) }


{-| The digit of one robot. For each of its tiles it knows what a broadcast in every direction adds to the state.
-}
type alias Digit =
    { size : Int
    , changes : Array Around
    }


{-| Something for each direction.
-}
type alias Around =
    { up : Int
    , down : Int
    , left : Int
    , right : Int
    }


type alias Plan =
    { estimate : List Int -> Maybe Int
    , digits : List Digit
    }


{-| `queue` is the stack of states for the current `total`, `later` has those for the larger ones, as in the reference.
-}
type alias Search =
    { fewest : Costs
    , allowance : Int
    , total : Int
    , queue : List ( Int, State )
    , later : Dict Int (List ( Int, State ))
    }


{-| The fewest broadcasts that shelter all robots at the same time, and how many more states may be stored.

`estimate` gets the tiles of all robots and gives a lower limit for the broadcasts still needed, or `Nothing` if none
shelter them all.

-}
fewestBroadcasts : (List Int -> Maybe Int) -> List (Room room) -> Int -> Result Error ( Int, Int )
fewestBroadcasts estimate rooms allowance =
    let
        ( digits, start, placements ) =
            List.foldr addDigit ( [], 0, 1 ) rooms

        plan =
            { estimate = estimate, digits = List.reverse digits }
    in
    { fewest = noCosts placements, allowance = allowance, total = 0, queue = [], later = Dict.empty }
        |> visit plan 0 start
        |> expand plan


{-| Goes from the last room to the first. `weight` is the product of the sizes of the rooms after this one.
-}
addDigit : Room room -> ( List Digit, State, Int ) -> ( List Digit, State, Int )
addDigit { size, start, moves } ( digits, startState, weight ) =
    let
        change tile targets =
            (Maybe.withDefault tile (Array.get tile targets) - tile) * weight

        changes tile =
            case List.map (change tile) moves of
                [ up, down, left, right ] ->
                    { up = up, down = down, left = left, right = right }

                _ ->
                    { up = 0, down = 0, left = 0, right = 0 }
    in
    ( { size = size, changes = Array.initialize size changes } :: digits
    , startState + start * weight
    , weight * size
    )


expand : Plan -> Search -> Result Error ( Int, Int )
expand plan search =
    if search.allowance < 0 then
        Err Unsupported

    else
        case search.queue of
            [] ->
                if Dict.isEmpty search.later then
                    Err NoAnswer

                else
                    expand plan (nextTotal search)

            ( made, state ) :: waiting ->
                if made == search.total then
                    Ok ( made, search.allowance )

                else if costOf state search.fewest < made then
                    expand plan (Search search.fewest search.allowance search.total waiting search.later)

                else
                    let
                        { up, down, left, right } =
                            statesAround plan.digits state (Around state state state state)
                    in
                    expand plan
                        (Search search.fewest search.allowance search.total waiting search.later
                            |> visit plan (made + 1) up
                            |> visit plan (made + 1) down
                            |> visit plan (made + 1) left
                            |> visit plan (made + 1) right
                        )


nextTotal : Search -> Search
nextTotal search =
    let
        total =
            search.total + 1
    in
    { search
        | total = total
        , queue = Maybe.withDefault [] (Dict.get total search.later)
        , later = Dict.remove total search.later
    }


{-| Reads the digits of a state, the last one first, and adds up their changes. `rest` is what is still to be read.
-}
statesAround : List Digit -> Int -> Around -> Around
statesAround digits rest around =
    case digits of
        { size, changes } :: others ->
            case Array.get (modBy size rest) changes of
                Just change ->
                    statesAround others
                        (Checked.floorDiv rest size)
                        { up = around.up + change.up
                        , down = around.down + change.down
                        , left = around.left + change.left
                        , right = around.right + change.right
                        }

                Nothing ->
                    around

        [] ->
            around


tilesOf : List Digit -> Int -> List Int -> List Int
tilesOf digits rest tiles =
    case digits of
        { size } :: others ->
            tilesOf others (Checked.floorDiv rest size) (modBy size rest :: tiles)

        [] ->
            tiles


{-| Stores and queues a state, unless it is known with as few broadcasts or can never lead to the shelters.

`Search …` is faster here than `{ search | … }`, which copies the fields in a loop.

-}
visit : Plan -> Int -> State -> Search -> Search
visit plan made state search =
    let
        known =
            costOf state search.fewest
    in
    if known <= made then
        search

    else
        case plan.estimate (tilesOf plan.digits state []) of
            Just remaining ->
                let
                    fewest =
                        setCost state made search.fewest

                    allowance =
                        if known == unknown then
                            search.allowance - 1

                        else
                            search.allowance
                in
                if made + remaining == search.total then
                    Search fewest allowance search.total (( made, state ) :: search.queue) search.later

                else
                    Search fewest
                        allowance
                        search.total
                        search.queue
                        (Dict.update (made + remaining)
                            (\stack -> Just (( made, state ) :: Maybe.withDefault [] stack))
                            search.later
                        )

            Nothing ->
                search



-- COSTS


{-| The fewest broadcasts known for each state: in blocks of an array, which start as one shared empty block, or in a
`Dict` where there are too many states for that.
-}
type Costs
    = Blocks (Array (Array Int))
    | Sparse (Dict State Int)


{-| Larger than any number of broadcasts.
-}
unknown : Int
unknown =
    Checked.limit


blockSize : Int
blockSize =
    1024


{-| The most states of a region that gets blocks, so 4,096 blocks at most.
-}
maxInBlocks : Int
maxInBlocks =
    2 ^ 22


noCosts : Int -> Costs
noCosts placements =
    if placements <= maxInBlocks then
        Blocks (Array.repeat (placements // blockSize + 1) (Array.repeat blockSize unknown))

    else
        Sparse Dict.empty


costOf : State -> Costs -> Int
costOf state costs =
    case costs of
        Blocks blocks ->
            case Array.get (state // blockSize) blocks of
                Just block ->
                    Maybe.withDefault unknown (Array.get (modBy blockSize state) block)

                Nothing ->
                    unknown

        Sparse known ->
            Maybe.withDefault unknown (Dict.get state known)


setCost : State -> Int -> Costs -> Costs
setCost state made costs =
    case costs of
        Blocks blocks ->
            case Array.get (state // blockSize) blocks of
                Just block ->
                    Blocks (Array.set (state // blockSize) (Array.set (modBy blockSize state) made block) blocks)

                Nothing ->
                    costs

        Sparse known ->
            Sparse (Dict.insert state made known)
