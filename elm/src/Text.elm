module Text exposing (lines, linesOfWords, rowsOfMap, toNumber, words)

{-| Reading the input. `String.words` and `String.lines` know more than a puzzle means: the blanks of every script, a
lone carriage return as the end of a line. `String.toInt` rounds large numbers.
-}

import Checked
import Puzzle exposing (Error(..))


{-| The words of the text. Every character up to the space separates them (so also the `\r` of a `\r\n`), and no other
blank does.
-}
words : String -> List String
words text =
    split (String.replace "\n" " " (unifyBlanks text))


{-| The words of every line that is not blank. Only `\n` ends a line.
-}
linesOfWords : String -> List (List String)
linesOfWords text =
    String.split "\n" (unifyBlanks text)
        |> List.map split
        |> List.filter (\line -> line /= [])


split : String -> List String
split text =
    List.filter (\word -> word /= "") (String.split " " text)


{-| Every blank except `\n` becomes a space.
-}
unifyBlanks : String -> String
unifyBlanks text =
    List.foldl (\blank -> String.replace blank " ") text otherBlanks


otherBlanks : List String
otherBlanks =
    List.filter (\code -> code /= 10) (List.range 0 31)
        |> List.map (\code -> String.fromChar (Char.fromCode code))


{-| The lines without their `\n`, which alone ends a line. A `\n` at the end of the text does not start another line.
-}
lines : String -> List String
lines text =
    if text == "" then
        []

    else if String.endsWith "\n" text then
        String.split "\n" (String.dropRight 1 text)

    else
        String.split "\n" text


{-| The lines of a map in which blanks are not allowed: without the `\r` of a `\r\n` and without the empty lines around
the map.
-}
rowsOfMap : String -> List String
rowsOfMap text =
    lines text
        |> List.map dropCarriageReturn
        |> dropEmpty
        |> List.reverse
        |> dropEmpty
        |> List.reverse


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


{-| An integer with an optional sign (`+7` too), made of ASCII digits only. One beyond `Checked.limit` is malformed.

`String.toInt` adds each digit's character code before it subtracts that of "0", so it already rounds a little below the
limit. `String.toFloat` is exact there, but accepts more than digits.

-}
toNumber : String -> Result Error Int
toNumber word =
    case String.toInt word of
        Just number ->
            if abs number < 9007199254740000 then
                Ok number

            else
                case Maybe.map round (String.toFloat word) of
                    Just exact ->
                        if abs exact <= Checked.limit then
                            Ok exact

                        else
                            Err Malformed

                    Nothing ->
                        Err Malformed

        Nothing ->
            Err Malformed
