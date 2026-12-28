module Day04 exposing (partOne, partTwo)

{-| Day 4: Perilous Pier. The fewest instructions with which a printer that repeats them can reprint damaged barcodes.
-}

import Dict exposing (Dict)
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Text


partOne : Part
partOne =
    { example = "04.txt", naive = Just naiveOne, reference = solveOne, best = Nothing }


partTwo : Part
partTwo =
    { example = "04-2.txt", naive = Just naiveTwo, reference = solveTwo, best = Nothing }


{-| A barcode, never empty. Only `roygbv?` occur in it, so every character is one unit long and `String.slice` finds a
position directly.
-}
type alias Barcode =
    String



-- NAIVE: goes from left to right and notes the colour of every instruction, until a colour contradicts its instruction.


naiveOne : Solver
naiveOne =
    sumOfAll canPrintNaive


naiveTwo : Solver
naiveTwo =
    joined canPrintNaive


canPrintNaive : Check
canPrintNaive barcode =
    let
        legible =
            List.indexedMap Tuple.pair (String.toList barcode)
                |> List.filter (\( _, colour ) -> colour /= '?')
    in
    -- A function, so that the list is made once per barcode and not for every count.
    \count -> noContradiction count Dict.empty legible


noContradiction : Int -> Dict Int Char -> List ( Int, Char ) -> Bool
noContradiction count instructions legible =
    case legible of
        [] ->
            True

        ( position, colour ) :: rest ->
            let
                instruction =
                    modBy count position
            in
            if Maybe.withDefault colour (Dict.get instruction instructions) == colour then
                noContradiction count (Dict.insert instruction colour instructions) rest

            else
                False



-- REFERENCE: follows one instruction at a time through its repetitions, which usually refutes a wrong count at once.


solveOne : Solver
solveOne =
    sumOfAll canPrint


solveTwo : Solver
solveTwo =
    joined canPrint


canPrint : Check
canPrint barcode count =
    let
        canPrintFrom instruction =
            if instruction == count then
                True

            else if showsOneColour count barcode instruction "?" then
                canPrintFrom (instruction + 1)

            else
                False
    in
    canPrintFrom 0


{-| Whether the legible colours at this position and every `count` further are all the same. `colour` is the first legible
one so far, else `?`. Comparing with the previous position instead would accept `r?g`.
-}
showsOneColour : Int -> Barcode -> Int -> String -> Bool
showsOneColour count barcode position colour =
    case String.slice position (position + 1) barcode of
        "" ->
            True

        "?" ->
            showsOneColour count barcode (position + count) colour

        legible ->
            if colour == legible || colour == "?" then
                showsOneColour count barcode (position + count) legible

            else
                False



-- THE SEARCH, shared by the versions


{-| Whether this many instructions can print the barcode.
-}
type alias Check =
    Barcode -> Int -> Bool


sumOfAll : Check -> Solver
sumOfAll check text =
    parse text
        |> Result.map (List.map (fewestInstructions check) >> List.sum)
        |> Puzzle.int


joined : Check -> Solver
joined check text =
    let
        printJoined barcodes =
            if List.isEmpty barcodes then
                Err NoAnswer

            else
                Ok (fewestInstructions check (String.concat barcodes))
    in
    parse text
        |> Result.andThen printJoined
        |> Puzzle.int


fewestInstructions : Check -> Barcode -> Int
fewestInstructions check barcode =
    let
        suffices =
            check barcode

        -- Ends, as one instruction per position always suffices.
        try count =
            if suffices count then
                count

            else
                try (count + 1)
    in
    try 1



-- PARSER


{-| One barcode per line that is not blank.
-}
parse : String -> Result Error (List Barcode)
parse text =
    Results.traverse toBarcode (Text.linesOfWords text)


toBarcode : List String -> Result Error Barcode
toBarcode words =
    case words of
        [ word ] ->
            if String.all isColourOrIllegible word then
                Ok word

            else
                Err Malformed

        _ ->
            Err Malformed


isColourOrIllegible : Char -> Bool
isColourOrIllegible char =
    case char of
        'r' ->
            True

        'o' ->
            True

        'y' ->
            True

        'g' ->
            True

        'b' ->
            True

        'v' ->
            True

        '?' ->
            True

        _ ->
            False
