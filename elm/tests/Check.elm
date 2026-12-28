module Check exposing (agree, answer, error, naiveMayRefuse, only, random, withoutNaive)

{-| The checks every day's tests share. Each runs every version of the given parts on one input.

Messages are plain text made here, as `Expect.equal` cannot print values in an optimised program.

-}

import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part, Solver)
import Random exposing (Generator)


{-| Every version gives this answer.
-}
answer : List Part -> String -> String -> Expectation
answer parts input wanted =
    check (\_ -> ( "wanted", Ok wanted )) parts input


{-| Every version fails with this kind of error.
-}
error : List Part -> String -> Error -> Expectation
error parts input wanted =
    check (\_ -> ( "wanted", Err wanted )) parts input


{-| Every version gives the same answer or the same kind of error.
-}
agree : List Part -> String -> Expectation
agree parts input =
    check (byReference input) parts input


{-| A naive version that refuses an input as unsupported fails every check above, since nothing would be compared. Where
the refusal is intended, wrap the part in this: the refusal then counts as whatever the reference says.
-}
naiveMayRefuse : Part -> Part
naiveMayRefuse part =
    { part
        | naive =
            Maybe.map
                (\naive input ->
                    case naive input of
                        Err Unsupported ->
                            part.reference input

                        outcome ->
                            outcome
                )
                part.naive
    }


{-| A part with this version alone, for a version with a lowered limit.
-}
only : Solver -> Part
only solver =
    { example = "", naive = Nothing, reference = solver, best = Nothing }


withoutNaive : Part -> Part
withoutNaive part =
    { part | naive = Nothing }


{-| The versions of a part agree on `count` random inputs, always the same ones. The inputs must reach both answers and
errors, or they test less than they seem to.
-}
random : Int -> Generator String -> Part -> Expectation
random count generator part =
    let
        ( inputs, _ ) =
            Random.step (Random.list count generator) (Random.initialSeed 2026)

        answers =
            List.length (List.filter (\input -> isOk (part.reference input)) inputs)
    in
    if answers == 0 || answers == count then
        Expect.fail (String.fromInt answers ++ " of " ++ String.fromInt count ++ " random inputs have an answer")

    else
        firstFailure (List.concatMap (\input -> failures (byReference input part) part input) inputs)


{-| What an outcome should be, with a word for the message that says where that comes from.
-}
type alias Wanted =
    ( String, Result Error String )


{-| Which of two versions that disagree is wrong stays open, so the message names both.
-}
byReference : String -> Part -> Wanted
byReference input part =
    ( "but the reference gives", part.reference input )


check : (Part -> Wanted) -> List Part -> String -> Expectation
check wanted parts input =
    if List.isEmpty parts then
        Expect.fail "no part to check"

    else
        firstFailure (List.concatMap (\part -> failures (wanted part) part input) parts)


failures : Wanted -> Part -> String -> List String
failures ( source, wanted ) part input =
    List.filterMap
        (\( name, solver ) ->
            let
                outcome =
                    solver input
            in
            if outcome == wanted then
                Nothing

            else
                Just (name ++ " on " ++ quote input ++ ": " ++ show outcome ++ ", " ++ source ++ " " ++ show wanted)
        )
        (Puzzle.versions part)


firstFailure : List String -> Expectation
firstFailure messages =
    case messages of
        [] ->
            Expect.pass

        first :: _ ->
            Expect.fail first


show : Result Error String -> String
show outcome =
    case outcome of
        Ok text ->
            text

        Err kind ->
            Puzzle.describe kind


quote : String -> String
quote input =
    "\"" ++ String.replace "\n" "\\n" (String.left 300 input) ++ "\""


isOk : Result e a -> Bool
isOk result =
    case result of
        Ok _ ->
            True

        Err _ ->
            False
