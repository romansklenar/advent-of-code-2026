module Day02 exposing (naiveTwoWithin, partOne, partTwo)

{-| Day 2: Fulminating Farmland. How far a robot travels when each instruction sends it to the next waypoint of a colour.
-}

import Puzzle exposing (Error(..), Part, Solver)
import Results


partOne : Part
partOne =
    { example = "02.txt", naive = Just naiveOne, reference = solveOne, best = Nothing }


partTwo : Part
partTwo =
    { example = "02-2.txt", naive = Just (naiveTwoWithin maxInstructions), reference = solveTwo, best = Nothing }


{-| Limits the naive part two, whose time grows with the square of the program: two to three seconds for this many. Its
memory stays small.
-}
maxInstructions : Int
maxInstructions =
    10000



-- NAIVE: the robot goes from waypoint to waypoint. In part two it tries every remaining instruction before each move.


type alias Robot =
    { colour : Colour, travelled : Int }


start : Robot
start =
    { colour = red, travelled = 0 }


naiveOne : Solver
naiveOne text =
    parse text
        |> Result.map (List.foldl follow start >> .travelled)
        |> Puzzle.int


naiveTwoWithin : Int -> Solver
naiveTwoWithin limit text =
    let
        travelFurthest program =
            if List.length program > limit then
                Err Unsupported

            else
                Ok (followFurthest start program).travelled
    in
    parse text
        |> Result.andThen travelFurthest
        |> Puzzle.int


follow : Colour -> Robot -> Robot
follow wanted robot =
    let
        next =
            { colour = modBy 6 (robot.colour + 1), travelled = robot.travelled + 1 }
    in
    if next.colour == wanted then
        next

    else
        follow wanted next


followFurthest : Robot -> List Colour -> Robot
followFurthest robot program =
    case program of
        [] ->
            robot

        first :: rest ->
            let
                furthest =
                    List.foldl (\colour best -> further (follow colour robot) best) (follow first robot) rest
            in
            followFurthest furthest (removeOne furthest.colour program)


{-| Never a tie between two colours: the next waypoints of the six lie at six different distances.
-}
further : Robot -> Robot -> Robot
further one other =
    if one.travelled > other.travelled then
        one

    else
        other


removeOne : Colour -> List Colour -> List Colour
removeOne colour program =
    let
        ( same, others ) =
            List.partition (\other -> other == colour) program
    in
    List.drop 1 same ++ others



-- REFERENCE: adds up the distances in part one, and needs only the length and the lowest colour in part two.


solveOne : Solver
solveOne text =
    parse text
        |> Result.map (\program -> List.sum (List.map2 distance (red :: program) program))
        |> Puzzle.int


{-| From 1 to 6, as the colour the robot stands on is a whole lap away.
-}
distance : Colour -> Colour -> Int
distance from to =
    modBy 6 (to - from - 1) + 1


solveTwo : Solver
solveTwo text =
    parse text
        |> Result.map furthestDistance
        |> Puzzle.int


{-| The furthest waypoint has the robot's own colour, a lap away, and the next furthest the colour just behind. So the
robot uses up red, then steps back through violet, blue, green, yellow and orange, and never passes red again. Every
move is a lap less the steps back, and these add up to the way from red back to the lowest other colour.
-}
furthestDistance : List Colour -> Int
furthestDistance program =
    let
        laps =
            6 * List.length program
    in
    case List.minimum (List.filter (\colour -> colour /= red) program) of
        Just lowest ->
            laps - (6 - lowest)

        Nothing ->
            laps



-- PROGRAM


{-| The place in the repeating pattern, from red = 0 to violet = 5.
-}
type alias Colour =
    Int


red : Colour
red =
    0


{-| Not with `Text.words`, which skips every control character: on this day all ports skip only the five below.
-}
parse : String -> Result Error (List Colour)
parse text =
    String.toList text
        |> List.filter (\letter -> not (isBlank letter))
        |> Results.traverse toColour


isBlank : Char -> Bool
isBlank letter =
    case letter of
        ' ' ->
            True

        '\t' ->
            True

        '\n' ->
            True

        '\u{000D}' ->
            True

        '\u{000C}' ->
            True

        _ ->
            False


toColour : Char -> Result Error Colour
toColour letter =
    case letter of
        'r' ->
            Ok red

        'o' ->
            Ok 1

        'y' ->
            Ok 2

        'g' ->
            Ok 3

        'b' ->
            Ok 4

        'v' ->
            Ok 5

        _ ->
            Err Malformed
