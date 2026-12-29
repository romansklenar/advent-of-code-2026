module Day05 exposing (partOne, partTwo, solveOneWithin, solveTwoWithin)

{-| Day 5: Rhythmic Factory. The sum of all the numbers that a microwave's buttons can bring to its display.
-}

import Array exposing (Array)
import Checked
import Puzzle exposing (Error(..), Part, Solver)
import Results
import Set exposing (Set)
import Text


partOne : Part
partOne =
    { example = "05.txt", naive = Just naiveOne, reference = solveOneWithin maxPresses, best = Nothing }


partTwo : Part
partTwo =
    { example = "05.txt", naive = Just naiveTwo, reference = solveTwoWithin maxPresses, best = Nothing }


{-| The most presses that a search may try. It bounds the time to a few seconds, and as every press shows one value at
most, also the memory for the values. It allows 170 buttons in part one and 500 in part two, more where values repeat.
-}
maxPresses : Int
maxPresses =
    5000000


{-| The most buttons for the naive versions, which more would take too long.
-}
maxNaiveButtons : Int
maxNaiveButtons =
    50



-- NAIVE: presses the labels on the display as text. Part one tries every sequence of three presses, part two presses
-- every button on every known display until nothing new appears.


naiveOne : Solver
naiveOne text =
    fewLabels text
        |> Result.andThen (\labels -> everySequence 3 labels "0")
        |> Result.andThen sumOfDistinct
        |> Puzzle.int


{-| The displays after every sequence of up to so many presses.
-}
everySequence : Int -> List String -> String -> Result Error (List String)
everySequence presses labels shown =
    if presses == 0 then
        Ok [ shown ]

    else
        labels
            |> Results.traverse
                (\label -> pressLabel label shown |> Result.andThen (everySequence (presses - 1) labels))
            |> Result.map (\displays -> shown :: List.concat displays)


naiveTwo : Solver
naiveTwo text =
    fewLabels text
        |> Result.map (\labels -> untilNothingNew labels (Set.singleton "0"))
        |> Result.andThen (Set.toList >> sumOfDistinct)
        |> Puzzle.int


untilNothingNew : List String -> Set String -> Set String
untilNothingNew labels known =
    let
        fits shown =
            String.length shown <= 4

        pressAll shown =
            List.filterMap (\label -> Result.toMaybe (pressLabel label shown)) labels

        more =
            Set.toList known
                |> List.concatMap pressAll
                |> List.filter fits
                |> Set.fromList
                |> Set.union known
    in
    if Set.size more == Set.size known then
        known

    else
        untilNothingNew labels more


{-| The labels of the buttons, without their brackets.
-}
fewLabels : String -> Result Error (List String)
fewLabels text =
    parse text
        |> Result.andThen
            (\buttons ->
                if List.length buttons > maxNaiveButtons then
                    Err Unsupported

                else
                    Ok (List.map (String.slice 1 -1) (Text.words text))
            )


pressLabel : String -> String -> Result Error String
pressLabel label shown =
    let
        value =
            Result.withDefault 0 (fromDigits shown)

        operand =
            Result.withDefault 0 (fromDigits (String.dropLeft 1 label))
    in
    if label == "oct" then
        display (octalDigits value)

    else if label == "bksp" then
        display (String.dropRight 1 shown)

    else if String.startsWith "*" label then
        Checked.mul value operand |> Result.map String.fromInt

    else if String.startsWith "/" label then
        Ok (String.fromInt (dividedExactlyBy operand (value - modBy operand value)))

    else
        case String.split "->" label of
            [ old, new ] ->
                display (replaceFromLeft old new shown "")

            _ ->
                display (shown ++ label)


dividedExactlyBy : Int -> Int -> Int
dividedExactlyBy divisor value =
    round (toFloat value / toFloat divisor)


octalDigits : Int -> String
octalDigits value =
    if value == 0 then
        ""

    else
        octalDigits (dividedExactlyBy 8 (value - modBy 8 value)) ++ String.fromInt (modBy 8 value)


replaceFromLeft : String -> String -> String -> String -> String
replaceFromLeft old new rest done =
    if rest == "" then
        done

    else if String.startsWith old rest then
        replaceFromLeft old new (String.dropLeft (String.length old) rest) (done ++ new)

    else
        replaceFromLeft old new (String.dropLeft 1 rest) (done ++ String.left 1 rest)


{-| Digits as the display shows them: without leading zeros, and 0 instead of nothing.
-}
display : String -> Result Error String
display digits =
    if digits == "" then
        Ok "0"

    else
        fromDigits digits |> Result.map String.fromInt


sumOfDistinct : List String -> Result Error Int
sumOfDistinct displays =
    Set.toList (Set.fromList displays)
        |> Results.traverse fromDigits
        |> Result.andThen (Results.foldl Checked.add 0)



-- REFERENCE: presses every button on every value once. Part one goes round by round with a Set, part two follows the
-- values until none is left, with an Array of the 10 000 values that its display can show.


solveOneWithin : Int -> Solver
solveOneWithin presses text =
    parse text
        |> Result.andThen (\buttons -> pressRounds 3 presses buttons [ 0 ] (Set.singleton 0))
        |> Result.andThen (Set.toList >> Results.foldl Checked.add 0)
        |> Puzzle.int


{-| All known values after so many more rounds. Only the values that were new in the last round can lead to others.
-}
pressRounds : Int -> Int -> List Button -> List Int -> Set Int -> Result Error (Set Int)
pressRounds rounds pressesLeft buttons newest known =
    let
        pressesAfter =
            pressesLeft - List.length newest * List.length buttons
    in
    if rounds == 0 then
        Ok known

    else if pressesAfter < 0 then
        Err Unsupported

    else
        case Results.foldl (pressEach buttons) ( [], known ) newest of
            Ok ( next, nowKnown ) ->
                pressRounds (rounds - 1) pressesAfter buttons next nowKnown

            Err error ->
                Err error


{-| Presses every button on one value and adds the results that are not known yet, also to the list of new ones.
-}
pressEach : List Button -> Int -> ( List Int, Set Int ) -> Result Error ( List Int, Set Int )
pressEach buttons shown found =
    let
        add value ( new, known ) =
            if Set.member value known then
                ( new, known )

            else
                ( value :: new, Set.insert value known )
    in
    Results.foldl (\button before -> Result.map (\value -> add value before) (press button shown)) found buttons


solveTwoWithin : Int -> Solver
solveTwoWithin presses text =
    let
        onlyZeroKnown =
            Array.set 0 True (Array.repeat 10000 False)
    in
    parse text
        |> Result.andThen (\buttons -> pressUntilDone presses buttons [ 0 ] onlyZeroKnown)
        |> Result.map (Array.toIndexedList >> List.filter Tuple.second >> List.map Tuple.first >> List.sum)
        |> Puzzle.int


{-| Marks every value that the values in the queue lead to. The order does not matter, so the queue is a plain list.
-}
pressUntilDone : Int -> List Button -> List Int -> Array Bool -> Result Error (Array Bool)
pressUntilDone pressesLeft buttons queue known =
    case queue of
        [] ->
            Ok known

        shown :: rest ->
            let
                pressesAfter =
                    pressesLeft - List.length buttons

                ( nextQueue, nowKnown ) =
                    List.foldl (pressOnSmallDisplay shown) ( rest, known ) buttons
            in
            if pressesAfter < 0 then
                Err Unsupported

            else
                pressUntilDone pressesAfter buttons nextQueue nowKnown


{-| Adds the result to the queue if it is new. A result beyond the display has no place in the array, so that press does
nothing, and neither does one beyond the exact range.
-}
pressOnSmallDisplay : Int -> Button -> ( List Int, Array Bool ) -> ( List Int, Array Bool )
pressOnSmallDisplay shown button ( queue, known ) =
    case press button shown of
        Ok value ->
            if Maybe.withDefault True (Array.get value known) then
                ( queue, known )

            else
                ( value :: queue, Array.set value True known )

        Err _ ->
            ( queue, known )


{-| What a button makes of the displayed value, on a display without a limit.
-}
press : Button -> Int -> Result Error Int
press button shown =
    case button of
        Append digits ->
            fromDigits (String.fromInt shown ++ digits)

        Multiply factor ->
            Checked.mul shown factor

        Divide divisor ->
            Ok (Checked.floorDiv shown divisor)

        Replace old new ->
            fromDigits (String.replace old new (String.fromInt shown))

        Octal ->
            fromDigits (octal shown "")

        Backspace ->
            Ok (Checked.floorDiv shown 10)


{-| The octal digits of a value, put in front of those already found.
-}
octal : Int -> String -> String
octal value found =
    if value < 8 then
        String.fromInt value ++ found

    else
        octal (Checked.floorDiv value 8) (String.fromInt (modBy 8 value) ++ found)


{-| The value of displayed digits, whose leading zeros vanish. Digits only, so a failure means that it is out of range.
-}
fromDigits : String -> Result Error Int
fromDigits digits =
    Text.toNumber digits |> Result.mapError (\_ -> Unsupported)



-- BUTTONS


{-| Digits that are appended, searched for or inserted stay text, because their leading zeros count.
-}
type Button
    = Append String
    | Multiply Int
    | Divide Int
    | Replace String String
    | Octal
    | Backspace


parse : String -> Result Error (List Button)
parse text =
    Results.traverse toButton (Text.words text)


toButton : String -> Result Error Button
toButton word =
    if String.startsWith "[" word && String.endsWith "]" word then
        fromLabel (String.slice 1 -1 word)

    else
        Err Malformed


fromLabel : String -> Result Error Button
fromLabel label =
    case ( label, String.uncons label ) of
        ( "oct", _ ) ->
            Ok Octal

        ( "bksp", _ ) ->
            Ok Backspace

        ( _, Just ( '*', factor ) ) ->
            Result.map Multiply (toOperand factor)

        ( _, Just ( '/', divisor ) ) ->
            toOperand divisor |> Result.andThen toDivide

        _ ->
            case String.split "->" label of
                [ digits ] ->
                    Result.map Append (checkDigits digits)

                [ old, new ] ->
                    Result.map2 Replace (checkDigits old) (checkDigits new)

                _ ->
                    Err Malformed


toDivide : Int -> Result Error Button
toDivide divisor =
    if divisor == 0 then
        Err Malformed

    else
        Ok (Divide divisor)


{-| The digits unchanged, if they are a valid operand.
-}
checkDigits : String -> Result Error String
checkDigits digits =
    Result.map (\_ -> digits) (toOperand digits)


{-| A number of digits only: `Text.toNumber` alone would accept a sign.
-}
toOperand : String -> Result Error Int
toOperand digits =
    if String.all Char.isDigit digits then
        Text.toNumber digits

    else
        Err Malformed
