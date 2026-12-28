module Day06 exposing (Anchor, Point, partOne, partTwo, partTwoWith)

{-| Day 6: Obscured Airfield. A square grid of lights, put together from a list of its wires.
-}

import Dict exposing (Dict)
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Set exposing (Set)
import Text


partOne : Part
partOne =
    { example = "06.txt"
    , naive = Just naiveOne
    , reference = solveOne
    , best = Nothing
    }


partTwo : Part
partTwo =
    partTwoWith [ ( 1, ( 47, 30 ) ), ( 2, ( 29, 59 ) ), ( 3, ( 56, 35 ) ) ] 2026


{-| Part two with other anchors and another wanted light, as the puzzle's own do not fit its example.
-}
partTwoWith : List Anchor -> Int -> Part
partTwoWith anchors wanted =
    { example = "06.txt"
    , naive = Just (naiveTwo anchors wanted)
    , reference = solveTwo anchors wanted
    , best = Nothing
    }


{-| The lights wired to each light. A wire is listed at both of its ends.
-}
type alias Wires =
    Dict Int (Set Int)


{-| The lights row by row. Which corner comes first, and which way the rows run, is arbitrary.
-}
type alias Grid =
    List (List Int)


type alias Point =
    ( Int, Int )


{-| A light and the point where it has to be.
-}
type alias Anchor =
    ( Int, Point )



-- NAIVE: places each light by its distances from two corners, then compares the wires with all those of such a grid.


naiveOne : Solver
naiveOne text =
    parse text
        |> Result.andThen untangleNaive
        |> Result.andThen middle
        |> Puzzle.int


naiveTwo : List Anchor -> Int -> Solver
naiveTwo anchors wanted text =
    parse text
        |> Result.andThen untangleNaive
        |> Result.andThen (locate anchors wanted)


untangleNaive : Wires -> Result Error Grid
untangleNaive wires =
    case corners wires of
        corner :: others ->
            let
                fromCorner =
                    distancesFrom corner wires

                nearestCorner =
                    others
                        |> List.filterMap (\other -> Maybe.map (\steps -> ( steps, other )) (Dict.get other fromCorner))
                        |> List.minimum
            in
            case nearestCorner of
                Just ( steps, other ) ->
                    gridOfCells (steps + 1) (cells steps fromCorner (distancesFrom other wires))
                        |> Result.andThen (onlyIf (\grid -> wiresOf grid == wires))

                Nothing ->
                    Err Malformed

        [] ->
            Err Malformed


{-| The light in each cell, by row and column. The two corners are the ends of the first row, `steps` apart: the distances
from them add up to `steps` and twice the row, and they differ by an amount that depends only on the column. If the lights
form no grid, the cells are meaningless, and the comparison of the wires finds that out.
-}
cells : Int -> Dict Int Int -> Dict Int Int -> Dict ( Int, Int ) Int
cells steps fromCorner fromOther =
    let
        cell a b =
            ( (a + b - steps) // 2, (a - b + steps) // 2 )
    in
    Dict.merge
        (\_ _ -> identity)
        (\light a b -> Dict.insert (cell a b) light)
        (\_ _ -> identity)
        fromCorner
        fromOther
        Dict.empty


gridOfCells : Int -> Dict ( Int, Int ) Int -> Result Error Grid
gridOfCells side lights =
    let
        indices =
            List.range 0 (side - 1)

        lightAt row column =
            Result.fromMaybe Malformed (Dict.get ( row, column ) lights)
    in
    Results.traverse (\row -> Results.traverse (lightAt row) indices) indices


wiresOf : Grid -> Wires
wiresOf grid =
    let
        across =
            List.concatMap pairs grid

        down =
            List.concat (List.map2 (List.map2 Tuple.pair) grid (List.drop 1 grid))
    in
    List.foldl connect Dict.empty (across ++ down)


{-| The number of wires on the shortest way from a light to every light it is connected with.
-}
distancesFrom : Int -> Wires -> Dict Int Int
distancesFrom start wires =
    spread wires 1 [ start ] (Dict.singleton start 0)


spread : Wires -> Int -> List Int -> Dict Int Int -> Dict Int Int
spread wires distance frontier distances =
    let
        reach light ( reached, known ) =
            if Dict.member light known then
                ( reached, known )

            else
                ( light :: reached, Dict.insert light distance known )

        ( next, all ) =
            List.foldl (\light state -> Set.foldl reach state (neighbours light wires)) ( [], distances ) frontier
    in
    if List.isEmpty next then
        distances

    else
        spread wires (distance + 1) next all



-- REFERENCE: follows the edge from corner to corner, then finds each row below the one before.


solveOne : Solver
solveOne text =
    parse text
        |> Result.andThen untangle
        |> Result.andThen middle
        |> Puzzle.int


solveTwo : List Anchor -> Int -> Solver
solveTwo anchors wanted text =
    parse text
        |> Result.andThen untangle
        |> Result.andThen (locate anchors wanted)


untangle : Wires -> Result Error Grid
untangle wires =
    let
        -- Counting the wires of a light with thousands of them again and again would take quadratic time.
        noneHasTooMany =
            List.all (\others -> Set.size others <= 4) (Dict.values wires)
    in
    case ( corners wires, noneHasTooMany ) of
        ( corner :: _, True ) ->
            topRow wires corner [ corner ] (Set.singleton corner)
                |> Result.andThen
                    (\( top, placed ) -> rowsBelow wires (List.length top - 1) top [ top ] placed)
                |> Result.andThen (onlyIf (isWhole wires))

        _ ->
            Err Malformed


{-| The first row, from one corner to the next along the edge, whose lights have three wires. The row comes with the set of
its lights, and it grows at its front, so it ends up the other way round, which makes no difference to a grid.
-}
topRow : Wires -> Int -> List Int -> Set Int -> Result Error ( List Int, Set Int )
topRow wires light row placed =
    case List.filter (\next -> wireCount next wires <= 3) (unplacedNeighbours light wires placed) of
        next :: _ ->
            if wireCount next wires == 2 then
                Ok ( next :: row, Set.insert next placed )

            else
                topRow wires next (next :: row) (Set.insert next placed)

        [] ->
            Err Malformed


rowsBelow : Wires -> Int -> List Int -> Grid -> Set Int -> Result Error Grid
rowsBelow wires missing above grid placed =
    if missing == 0 then
        Ok grid

    else
        case Results.foldl (placeBelow wires) ( [], placed ) above of
            Ok ( reversed, nowPlaced ) ->
                let
                    row =
                        List.reverse reversed
                in
                rowsBelow wires (missing - 1) row (row :: grid) nowPlaced

            Err error ->
                Err error


{-| The lights to the left, to the right and above have their places already, so only the one below is left.
-}
placeBelow : Wires -> Int -> ( List Int, Set Int ) -> Result Error ( List Int, Set Int )
placeBelow wires above ( row, placed ) =
    case unplacedNeighbours above wires placed of
        [ below ] ->
            Ok ( below :: row, Set.insert below placed )

        _ ->
            Err Malformed


unplacedNeighbours : Int -> Wires -> Set Int -> List Int
unplacedNeighbours light wires placed =
    List.filter (\other -> not (Set.member other placed)) (Set.toList (neighbours light wires))


{-| Whether the grid has all the lights and all the wires. Each light is wired to the one above it, or it would not be
there. If the rows are wired too, then no wire of the grid is missing, and their number shows that there are no others.
-}
isWhole : Wires -> Grid -> Bool
isWhole wires grid =
    let
        side =
            List.length grid

        wireEnds =
            Dict.foldl (\_ others total -> total + Set.size others) 0 wires

        isWire ( a, b ) =
            Set.member b (neighbours a wires)
    in
    (Dict.size wires == side * side)
        && (wireEnds == 4 * side * (side - 1))
        && List.all (pairs >> List.all isWire) grid



-- BOTH PARTS


middle : Grid -> Result Error Int
middle grid =
    let
        side =
            List.length grid

        atMiddle list =
            List.head (List.drop (side // 2) list)
    in
    if modBy 2 side == 0 then
        Err NoAnswer

    else
        Result.fromMaybe NoAnswer (atMiddle grid |> Maybe.andThen atMiddle)


{-| Where the wanted light is once the anchors are in their places. Anchors on one line fit two orientations, which may
still agree on the wanted light.
-}
locate : List Anchor -> Int -> Grid -> Result Error String
locate anchors wanted grid =
    let
        points =
            pointsOf grid

        pointOf light =
            Result.fromMaybe NoAnswer (Dict.get light points)

        placements from =
            List.filterMap (place (List.map2 Tuple.pair from (List.map Tuple.second anchors))) orientations
    in
    Result.map2 (\from target -> List.map (\placement -> placement target) (placements from))
        (Results.traverse (Tuple.first >> pointOf) anchors)
        (pointOf wanted)
        |> Result.andThen theOnlyPoint


pointsOf : Grid -> Dict Int Point
pointsOf grid =
    List.indexedMap (\y row -> List.indexedMap (\x light -> ( light, ( x, y ) )) row) grid
        |> List.concat
        |> Dict.fromList


{-| The orientation followed by a shift, if one and the same shift takes every point to its goal.
-}
place : List ( Point, Point ) -> (Point -> Point) -> Maybe (Point -> Point)
place goals orient =
    let
        shift ( from, ( goalX, goalY ) ) =
            let
                ( x, y ) =
                    orient from
            in
            ( goalX - x, goalY - y )
    in
    case Set.toList (Set.fromList (List.map shift goals)) of
        [ ( shiftX, shiftY ) ] ->
            Just (orient >> Tuple.mapBoth ((+) shiftX) ((+) shiftY))

        _ ->
            Nothing


{-| The four turns, each with and without a flip.
-}
orientations : List (Point -> Point)
orientations =
    [ \( x, y ) -> ( x, y )
    , \( x, y ) -> ( -y, x )
    , \( x, y ) -> ( -x, -y )
    , \( x, y ) -> ( y, -x )
    , \( x, y ) -> ( -x, y )
    , \( x, y ) -> ( -y, -x )
    , \( x, y ) -> ( x, -y )
    , \( x, y ) -> ( y, x )
    ]


theOnlyPoint : List Point -> Result Error String
theOnlyPoint points =
    case Set.toList (Set.fromList points) of
        [ ( x, y ) ] ->
            Ok (String.fromInt x ++ "," ++ String.fromInt y)

        _ ->
            Err NoAnswer



-- WIRES


neighbours : Int -> Wires -> Set Int
neighbours light wires =
    Maybe.withDefault Set.empty (Dict.get light wires)


wireCount : Int -> Wires -> Int
wireCount light wires =
    Set.size (neighbours light wires)


{-| The lights with two wires.
-}
corners : Wires -> List Int
corners wires =
    Dict.keys (Dict.filter (\_ others -> Set.size others == 2) wires)


{-| Each element with the next one.
-}
pairs : List a -> List ( a, a )
pairs list =
    List.map2 Tuple.pair list (List.drop 1 list)


onlyIf : (a -> Bool) -> a -> Result Error a
onlyIf isValid value =
    if isValid value then
        Ok value

    else
        Err Malformed


parse : String -> Result Error Wires
parse text =
    case Text.words text of
        [] ->
            Err NoAnswer

        words ->
            Results.traverse parseLine words
                |> Result.map (List.concat >> List.foldl connect Dict.empty)


{-| The wires in a line such as `5-7,6,2`, as pairs of lights.
-}
parseLine : String -> Result Error (List ( Int, Int ))
parseLine line =
    case String.split "-" line of
        [ light, others ] ->
            Result.map2 (\from -> List.map (Tuple.pair from))
                (Text.toNumber light)
                (Results.traverse Text.toNumber (String.split "," others))

        _ ->
            Err Malformed


{-| Adds a wire at both of its ends. One that is there already changes nothing.
-}
connect : ( Int, Int ) -> Wires -> Wires
connect ( a, b ) wires =
    let
        add other known =
            Just (Set.insert other (Maybe.withDefault Set.empty known))
    in
    wires
        |> Dict.update a (add b)
        |> Dict.update b (add a)
