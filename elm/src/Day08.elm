module Day08 exposing (partOne, partTwo)

{-| Day 8: Word Pass. A seed grows step by step into a long string, and the password is a part of that string.
-}

import Checked
import Puzzle exposing (Error(..), Part, Solver)
import Text


partOne : Part
partOne =
    { example = "08.txt", naive = Just naiveOne, reference = solve 0, best = Nothing }


partTwo : Part
partTwo =
    { example = "08.txt", naive = Just naiveTwo, reference = solve shiftOfPartTwo, best = Nothing }


{-| How much later the password starts in part two.
-}
shiftOfPartTwo : Int
shiftOfPartTwo =
    100000000000000


{-| The longest password, about a million letters: they are all in memory, and each is traced back on its own.
-}
maxPasswordLength : Int
maxPasswordLength =
    2 ^ 20


{-| Up to this position the naive version of part one builds the string. Every step copies the whole string, so this
bounds the time more than the memory.
-}
maxBuiltLength : Int
maxBuiltLength =
    2 ^ 20


{-| The naive version of part two walks through up to 17 million steps to a position within `maxWalkedPosition`, and it
does so again for each letter of the password.
-}
maxWalkedPosition : Int
maxWalkedPosition =
    2 ^ 47


maxWalkedLetters : Int
maxWalkedLetters =
    64


{-| No exact position lies beyond the letters of this step, as 1 + 2 + … + 2^27 is more than 2^53.
-}
maxStep : Int
maxStep =
    2 ^ 27



-- NAIVE, PART ONE: builds the string.


naiveOne : Solver
naiveOne text =
    parse 0 text
        |> Result.andThen
            (\{ seed, first, last } ->
                if last > maxBuiltLength then
                    Err Unsupported

                else
                    Ok (String.slice (first - 1) last (grow last 1 seed))
            )


{-| Takes steps from this one on until the string has the wanted length.
-}
grow : Int -> Int -> String -> String
grow wanted step string =
    if String.length string >= wanted then
        string

    else
        grow wanted (step + 1) (string ++ String.reverse (String.slice (step - 1) (2 * step - 1) string))



-- NAIVE, PART TWO: traces each letter back to the seed, walking through all the steps to find the one that wrote it.


naiveTwo : Solver
naiveTwo text =
    parse shiftOfPartTwo text
        |> Result.andThen
            (\password ->
                if password.last > maxWalkedPosition || password.last - password.first >= maxWalkedLetters then
                    Err Unsupported

                else
                    Ok (trace (walkToStep 1) password)
            )


{-| Compares with 0 on purpose: Elm compiles `appended <= step` to a call, which made the walk six times slower.
-}
walkToStep : Int -> Int -> Int
walkToStep step appended =
    let
        rest =
            appended - step
    in
    if rest <= 0 then
        step

    else
        walkToStep (step + 1) rest



-- REFERENCE: traces each letter back too, but finds its step by binary search.


solve : Int -> Solver
solve shift text =
    Result.map (trace (searchStep 1 maxStep)) (parse shift text)


{-| The first step from `low` to `high` after which at least this many letters are appended. It never tries `maxStep`
itself, so `appendedAfter` stays exact.
-}
searchStep : Int -> Int -> Int -> Int
searchStep low high appended =
    if low >= high then
        low

    else
        let
            middle =
                (low + high) // 2
        in
        if appendedAfter middle >= appended then
            searchStep low middle appended

        else
            searchStep (middle + 1) high appended


{-| The sum 1 + 2 + … + step. It halves the even factor before it multiplies, as step \* (step + 1) would pass 2^53.
-}
appendedAfter : Int -> Int
appendedAfter step =
    if modBy 2 step == 0 then
        (step // 2) * (step + 1)

    else
        step * ((step + 1) // 2)



-- TRACING


{-| Reads the password without the string. `stepOf` gives the step that wrote the n-th appended letter.
-}
trace : (Int -> Int) -> Password -> String
trace stepOf { seed, first, last } =
    List.range first last
        |> List.map (letterAt stepOf seed)
        |> String.concat


{-| A step N appends N letters, and its k-th one is a copy of the letter at position 2N - k, long before it.
-}
letterAt : (Int -> Int) -> String -> Int -> String
letterAt stepOf seed position =
    let
        appended =
            position - String.length seed
    in
    if appended <= 0 then
        String.slice (position - 1) position seed

    else
        let
            step =
                stepOf appended

            indexInStep =
                appended - appendedAfter (step - 1)
        in
        letterAt stepOf seed (2 * step - indexInStep)



-- PARSER


{-| The seed and the positions (from 1) of the password's first and last letter. An empty password ends before it
starts.
-}
type alias Password =
    { seed : String, first : Int, last : Int }


{-| Sorting the lines allows them in any order.
-}
parse : Int -> String -> Result Error Password
parse shift text =
    case List.sort (Text.linesOfWords text) of
        [ [ "Password", "length:", length ], [ "Password", "start:", start ], [ "Seed:", seed ] ] ->
            if String.all Char.isAlpha seed then
                Result.map2 Tuple.pair (Text.toNumber start) (Text.toNumber length)
                    |> Result.andThen (locate shift seed)

            else
                Err Malformed

        _ ->
            Err Malformed


locate : Int -> String -> ( Int, Int ) -> Result Error Password
locate shift seed ( start, length ) =
    if start < 1 || length < 0 then
        Err Malformed

    else if length == 0 then
        Ok { seed = seed, first = 1, last = 0 }

    else if length > maxPasswordLength then
        Err Unsupported

    else
        Checked.add start shift
            |> Result.andThen (\first -> Result.map (Password seed first) (Checked.add first (length - 1)))
            |> Result.andThen refuseBeyondGrowth


{-| From two letters on a seed grows forever. A single letter only becomes two, as step 2 would copy a third one.
-}
refuseBeyondGrowth : Password -> Result Error Password
refuseBeyondGrowth password =
    if String.length password.seed == 1 && password.last > 2 then
        Err NoAnswer

    else
        Ok password
