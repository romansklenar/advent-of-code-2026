module Day12.Best exposing (fewestSteps)

{-| Day 12, best version: finds the routes through every room once, then only adds up their steps on each level.

The puzzle's rooms are mazes without loops, so there is one route between two doors, and it is the same on every level
from which the same doors are connected. Every other schematic is left to the reference.

-}

import Array exposing (Array)
import Checked
import Dict exposing (Dict)


{-| Rows of room names, or of walls `#` and empty space `.`.
-}
type alias Diagram =
    List (List Char)


{-| The way through a room or a cell from one door to another, packed into a number by `wayThrough`.
-}
type alias Way =
    Int


{-| All the ways that exist on a level, with their steps.
-}
type alias Steps =
    Dict Way Int


{-| A way through a room and the ways through the smaller rooms on it.
-}
type alias Route =
    ( Way, List Way )


{-| The steps across room `T`, `Just Nothing` if there is no way across. `Nothing` if a room has a loop or connects
openings off the middle of its sides, even a room that `T` does not contain.
-}
fewestSteps : Int -> { side : Int, rooms : Dict Char { recursive : Diagram, mundane : Diagram } } -> Maybe (Maybe Int)
fewestSteps expansions { side, rooms } =
    let
        findIn diagramOf =
            findRoutes side (Dict.toList (Dict.map (\_ room -> flatten side (diagramOf room)) rooms))

        -- The routes stay valid while the same ways exist on the next level; otherwise they are searched again.
        climb levels routes steps =
            if levels == 0 then
                Just (Dict.get (wayThrough (Char.toCode 'T') west east) steps)

            else
                let
                    next =
                        addUp routes steps
                in
                if Dict.keys next == Dict.keys steps then
                    climb (levels - 1) routes next

                else
                    climbAnew (levels - 1) next

        climbAnew levels steps =
            case findIn .recursive steps of
                Just routes ->
                    climb levels routes steps

                Nothing ->
                    Nothing
    in
    findIn .mundane emptyCell
        |> Maybe.andThen (\routes -> climbAnew (expansions + 1) (addUp routes emptyCell))


addUp : List Route -> Steps -> Steps
addUp routes steps =
    let
        addWay way sum =
            addSteps sum (1 + Maybe.withDefault 0 (Dict.get way steps))
    in
    -- Every way inside comes with a step into it, except for the first.
    Dict.fromList (List.map (Tuple.mapSecond (List.foldl addWay -1)) routes)


{-| Beyond the exact range the steps stay at 2^53, as in the reference.
-}
addSteps : Int -> Int -> Int
addSteps steps more =
    Result.withDefault (Checked.limit + 1) (Checked.add steps more)



-- ROUTES


{-| Where a walk enters the next small room: its place in the diagram, the door, and the ways walked before.
-}
type alias Entrance =
    { place : Int, door : Int, before : List Way }


{-| The door through which a walk leaves the diagram, and the ways it took.
-}
type alias WayOut =
    ( Int, List Way )


{-| The routes between the middle doors of all rooms, or `Nothing` if a room has a loop or another opening that leads to
one more.
-}
findRoutes : Int -> List ( Char, Array Int ) -> Steps -> Maybe (List Route)
findRoutes side diagrams steps =
    let
        exits =
            exitsByEntrance steps

        ( middleDoors, sideDoors ) =
            List.range 1 side
                |> List.concatMap (\i -> List.map (Tuple.pair i) doors)
                |> List.partition (\( i, _ ) -> i == side // 2 + 1)

        walkFrom diagram ( i, door ) =
            walk (2 * side * (side + 1)) exits diagram (side + 2) [ Entrance (entrance side i door) door [] ] []

        routesFrom name diagram (( _, from ) as start) =
            walkFrom diagram start
                |> Maybe.map (List.map (\( to, ways ) -> ( wayThrough (Char.toCode name) from to, ways )))

        routesThrough ( name, diagram ) =
            if List.all (\start -> walkFrom diagram start == Just []) sideDoors then
                combine (List.map (routesFrom name diagram) middleDoors)

            else
                Nothing
    in
    combine (List.map routesThrough diagrams)


combine : List (Maybe (List a)) -> Maybe (List a)
combine =
    List.foldl (Maybe.map2 (++)) (Just [])


{-| Every way out of the diagram from these entrances. There is no list of visited doors: a walk without
loops passes each at most once, so one that uses up `budget` is in a loop.
-}
walk : Int -> Exits -> Array Int -> Int -> List Entrance -> List WayOut -> Maybe (List WayOut)
walk budget exits diagram width queue found =
    case queue of
        [] ->
            Just found

        { place, door, before } :: others ->
            case Array.get place diagram of
                Just name ->
                    if name == outside then
                        walk budget exits diagram width others (( opposite door, before ) :: found)

                    else if budget == 0 then
                        Nothing

                    else
                        let
                            enter ( exit, way ) =
                                (::) (Entrance (place + offset width exit) (opposite exit) (way :: before))

                            next =
                                List.foldl enter others (Maybe.withDefault [] (Dict.get (4 * name + door) exits))
                        in
                        walk (budget - 1) exits diagram width next found

                Nothing ->
                    Just found


{-| The doors in reach from a door of a room, by the room's code times 4 plus the door.
-}
type alias Exits =
    Dict Int (List ( Int, Way ))


exitsByEntrance : Steps -> Exits
exitsByEntrance steps =
    let
        add way _ =
            Dict.update (way // 4) (\ways -> Just (( modBy 4 way, way ) :: Maybe.withDefault [] ways))
    in
    Dict.foldl add Dict.empty steps



-- DOORS AND PLACES


{-| Numbered so that opposite doors add up to 3.
-}
doors : List Int
doors =
    [ north, west, east, south ]


north : Int
north =
    0


west : Int
west =
    1


east : Int
east =
    2


south : Int
south =
    3


opposite : Int -> Int
opposite door =
    3 - door


offset : Int -> Int -> Int
offset width door =
    if door == north then
        -width

    else if door == west then
        -1

    else if door == east then
        1

    else
        width


{-| The place behind opening number `i`, from 1, on that side of a flattened diagram.
-}
entrance : Int -> Int -> Int -> Int
entrance side i door =
    let
        width =
            side + 2
    in
    if door == north then
        width + i

    else if door == west then
        width * i + 1

    else if door == east then
        width * i + side

    else
        width * side + i


wayThrough : Int -> Int -> Int -> Way
wayThrough room from to =
    16 * room + 4 * from + to


emptyCell : Steps
emptyCell =
    List.concatMap (\from -> List.map (wayThrough (Char.toCode '.') from) doors) doors
        |> List.filter (\way -> modBy 4 way /= modBy 4 (way // 4))
        |> List.map (\way -> ( way, 0 ))
        |> Dict.fromList


{-| The character codes row by row, inside a frame of `outside`.
-}
flatten : Int -> Diagram -> Array Int
flatten side diagram =
    let
        edge =
            List.repeat (side + 2) outside

        row names =
            outside :: List.map Char.toCode names ++ [ outside ]
    in
    Array.fromList (edge ++ List.concatMap row diagram ++ edge)


{-| No room has this code, as every control character is a blank in the input.
-}
outside : Int
outside =
    0
