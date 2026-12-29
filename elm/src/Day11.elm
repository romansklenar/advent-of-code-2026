module Day11 exposing (naiveTwoWithin, partOne, partTwo)

{-| Day 11: Sprawling Warehouse. A program of additions and subtractions, some of them conditional, for a machine with
one register: the location it gives for an item, and the number of locations for which it gives that item.
-}

import Checked
import Puzzle exposing (Error(..), Part, Solver)
import Result.Extra
import Text


{-| No naive version: the reference is already the plain simulation.
-}
partOne : Part
partOne =
    { example = "11.txt", naive = Nothing, reference = solveOne, best = Nothing }


partTwo : Part
partTwo =
    { example = "11.txt", naive = Just (naiveTwoWithin maxRanges), reference = solveTwo, best = Nothing }


item : Int
item =
    2026


{-| The naive version of part two makes at most this many ranges, counted over all lines. That bounds its time to a few
seconds, and with it the memory.
-}
maxRanges : Int
maxRanges =
    2000000



-- REFERENCE, PART ONE


solveOne : Solver
solveOne text =
    parse text
        |> Result.andThen (Result.Extra.foldlWhileOk run item)
        |> Puzzle.int


run : Instruction -> Int -> Result Error Int
run { operation, condition } acc =
    if holds condition acc then
        case operation of
            Add amount ->
                Checked.add acc amount

            SubtractFrom minuend ->
                Checked.sub minuend acc

    else
        Ok acc


holds : Condition -> Int -> Bool
holds condition acc =
    case condition of
        Always ->
            True

        Below bound ->
            acc < bound

        Above bound ->
            acc > bound



-- NAIVE, PART TWO: goes backwards from the item and keeps the set of values that still lead to it.


{-| Both ends are included.
-}
type alias Range =
    ( Int, Int )


naiveTwoWithin : Int -> Solver
naiveTwoWithin limit text =
    let
        undoLine instruction ( ranges, made ) =
            let
                before =
                    undo instruction ranges

                total =
                    made + List.length before
            in
            if total <= limit then
                Ok ( before, total )

            else
                Err Unsupported

        locations program =
            Result.Extra.foldlWhileOk undoLine ( [ ( item, item ) ], 1 ) (List.reverse program)
    in
    parse text
        |> Result.andThen (\program -> reach program |> Result.andThen (\_ -> locations program))
        |> Result.map (\( ranges, _ ) -> List.sum (List.map size ranges))
        |> Puzzle.int


size : Range -> Int
size ( low, high ) =
    high - low + 1


{-| The values before an instruction that lead to one of these: those it leaves alone, and those it moves there.
-}
undo : Instruction -> List Range -> List Range
undo { operation, condition } ranges =
    let
        moved =
            List.map (undoOperation operation) ranges
    in
    case condition of
        Always ->
            moved

        Below bound ->
            join (List.filterMap (upTo (bound - 1)) moved ++ List.filterMap (from bound) ranges)

        Above bound ->
            join (List.filterMap (upTo bound) ranges ++ List.filterMap (from (bound + 1)) moved)


undoOperation : Operation -> Range -> Range
undoOperation operation ( low, high ) =
    case operation of
        Add amount ->
            ( low - amount, high - amount )

        SubtractFrom minuend ->
            ( minuend - high, minuend - low )


upTo : Int -> Range -> Maybe Range
upTo last ( low, high ) =
    if low <= last then
        Just ( low, min high last )

    else
        Nothing


from : Int -> Range -> Maybe Range
from first ( low, high ) =
    if high >= first then
        Just ( max low first, high )

    else
        Nothing


{-| Sorts disjoint ranges and joins those that touch.
-}
join : List Range -> List Range
join ranges =
    let
        add ( low, high ) joined =
            case joined of
                ( previousLow, previousHigh ) :: others ->
                    if low == previousHigh + 1 then
                        ( previousLow, high ) :: others

                    else
                        ( low, high ) :: joined

                [] ->
                    [ ( low, high ) ]
    in
    List.foldl add [] (List.sort ranges)



-- REFERENCE, PART TWO: goes forwards and follows how many locations lead to each value, not which ones.


{-| From the value `at` upwards, `by` more locations lead to each value. An unsorted list of changes, which add up to 0,
describes the number of locations for every value.
-}
type alias Change =
    { at : Int, by : Int }


solveTwo : Solver
solveTwo text =
    let
        locations program =
            reach program
                |> Result.andThen (\far -> Result.Extra.foldlWhileOk follow [ Change -far 1, Change (far + 1) -1 ] program)
                |> Result.andThen (locationsLeadingTo item)
    in
    parse text
        |> Result.andThen locations
        |> Puzzle.int


follow : Instruction -> List Change -> Result Error (List Change)
follow { operation, condition } changes =
    let
        moved =
            List.map (move operation)
    in
    case condition of
        Always ->
            Ok (moved changes)

        Below bound ->
            cutAbove (bound - 1) changes
                |> Result.map (\( lower, upper ) -> moved lower ++ upper)

        Above bound ->
            cutAbove bound changes
                |> Result.map (\( lower, upper ) -> lower ++ moved upper)


{-| `minuend - acc` turns the order of the values around, so a rise becomes a drop just above its mirror image.
-}
move : Operation -> Change -> Change
move operation { at, by } =
    case operation of
        Add amount ->
            Change (at + amount) by

        SubtractFrom minuend ->
            Change (minuend - at + 1) -by


{-| Splits the changes into those for the values up to `last` and those for the values above it. Each part gets a change
at the cut that makes it 0 on the other side.
-}
cutAbove : Int -> List Change -> Result Error ( List Change, List Change )
cutAbove last changes =
    let
        ( lower, upper ) =
            List.partition (\{ at } -> at <= last) changes

        close count =
            if count == 0 then
                ( lower, upper )

            else
                ( Change (last + 1) -count :: lower, Change (last + 1) count :: upper )
    in
    Result.map close (locationsLeadingTo last changes)


{-| The result always fits, but as the changes are not sorted, their sum may leave the exact range on the way.
-}
locationsLeadingTo : Int -> List Change -> Result Error Int
locationsLeadingTo value changes =
    let
        addChange { at, by } count =
            if at <= value then
                Checked.add count by

            else
                Ok count
    in
    Result.Extra.foldlWhileOk addChange 0 changes



-- BOTH VERSIONS OF PART TWO


{-| No location further from 0 than this leads to the item, as an instruction changes the distance from 0 by at most its
constant.

Refuses a program with more locations within reach than the exact range can count. After that no value on the way can
leave the range, so the rest of part two moves values with plain `+` and `-`.

-}
reach : List Instruction -> Result Error Int
reach program =
    let
        constant { operation } =
            case operation of
                Add amount ->
                    abs amount

                SubtractFrom minuend ->
                    abs minuend
    in
    Result.Extra.foldlWhileOk (constant >> Checked.add) item program
        |> Result.andThen
            (\far ->
                Checked.add far far
                    |> Result.andThen (Checked.add 1)
                    |> Result.map (\_ -> far)
            )



-- PROGRAM


type alias Instruction =
    { operation : Operation, condition : Condition }


type Operation
    = Add Int
    | SubtractFrom Int


type Condition
    = Always
    | Below Int
    | Above Int


parse : String -> Result Error (List Instruction)
parse text =
    Result.Extra.combineMap toInstruction (Text.linesOfWords text)


toInstruction : List String -> Result Error Instruction
toInstruction words =
    case words of
        "acc" :: "=" :: "acc" :: "+" :: amount :: condition ->
            Result.map2 Instruction (Result.map Add (Text.toNumber amount)) (toCondition condition)

        "acc" :: "=" :: minuend :: "-" :: "acc" :: condition ->
            Result.map2 Instruction (Result.map SubtractFrom (Text.toNumber minuend)) (toCondition condition)

        _ ->
            Err Malformed


toCondition : List String -> Result Error Condition
toCondition words =
    case words of
        [] ->
            Ok Always

        [ "if", "acc", "<", bound ] ->
            Result.map Below (Text.toNumber bound)

        [ "if", "acc", ">", bound ] ->
            Result.map Above (Text.toNumber bound)

        _ ->
            Err Malformed
