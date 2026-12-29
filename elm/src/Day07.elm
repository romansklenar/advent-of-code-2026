module Day07 exposing (partOne, partTwo)

{-| Day 7: Lava Flows. Where a named location is, by statements that place locations relative to each other.
-}

import Dict exposing (Dict)
import Dict.Extra
import Fraction exposing (Fraction)
import Maybe.Extra
import Puzzle exposing (Error(..), Part, Solver)
import Result.Extra
import Text


partOne : Part
partOne =
    { example = "07.txt", naive = Just (naive "SHOVEL"), reference = solve "SHOVEL", best = Nothing }


partTwo : Part
partTwo =
    { example = "07-2.txt", naive = Just (naive "X"), reference = solve "X", best = Nothing }


{-| The most free locations that a definition, or a statement about to be solved, may mention. Without this limit they
can fill up, and an input of 100 kB can take several times as long as the worst one found with it, which takes some
seconds. It also bounds the memory: at most this many factors for each line.
-}
maxUnknowns : Int
maxUnknowns =
    50


{-| The most lines for the naive version, which goes through all the definitions for each line.
-}
maxNaiveLines : Int
maxNaiveLines =
    2000


{-| What the statements so far say about each location they could be solved for. The others are still free.
-}
type alias Definitions =
    Dict String Expression



-- NAIVE: Gauss-Jordan elimination. A new definition is put into all the earlier ones at once, so they mention only free
-- locations.


naive : String -> Solver
naive wanted text =
    parse text
        |> Result.Extra.filter Unsupported (\statements -> List.length statements <= maxNaiveLines)
        |> Result.andThen (Result.Extra.foldlWhileOk defineEverywhere Dict.empty)
        |> Result.andThen (placeOf wanted)


defineEverywhere : Expression -> Definitions -> Result Error Definitions
defineEverywhere statement definitions =
    let
        update new ( name, definition ) updated =
            if List.isEmpty (definedIn new definition) then
                Ok updated

            else
                Result.map (\current -> Dict.insert name current updated) (substitute new definition)
    in
    substitute definitions statement
        |> Result.andThen (define (Dict.toList >> List.head))
        |> Result.andThen
            (\new -> Result.Extra.foldlWhileOk (update new) (Dict.union new definitions) (Dict.toList definitions))



-- REFERENCE: a new definition leaves the earlier ones as they are, now perhaps stale. They are brought up to date only
-- when they are needed.


solve : String -> Solver
solve wanted text =
    parse text
        |> Result.andThen (Result.Extra.foldlWhileOk learn Dict.empty)
        |> Result.andThen (refresh [ wanted ])
        |> Result.andThen (placeOf wanted)


learn : Expression -> Definitions -> Result Error Definitions
learn statement definitions =
    refresh (definedIn definitions statement) definitions
        |> Result.andThen
            (\current ->
                substitute current statement
                    |> Result.andThen (define easiestTerm)
                    |> Result.map (\new -> Dict.union new current)
            )


{-| Dividing by 1 or -1 keeps whole factors whole.
-}
easiestTerm : Dict String Fraction -> Maybe ( String, Fraction )
easiestTerm terms =
    Dict.Extra.find (\_ factor -> Fraction.isUnit factor) terms
        |> Maybe.Extra.orElse (List.head (Dict.toList terms))


{-| Brings the definitions of these locations up to date, so that they mention only free locations.

The list is a stack: a stale definition waits below the stale ones that it needs. That can be a chain as long as the
input, too deep for a recursion. It ends, since a definition mentions only locations that were free when it was made.

-}
refresh : List String -> Definitions -> Result Error Definitions
refresh names definitions =
    case names of
        [] ->
            Ok definitions

        name :: others ->
            case Dict.get name definitions of
                Nothing ->
                    refresh others definitions

                Just definition ->
                    case List.filter (isStale definitions) (definedIn definitions definition) of
                        [] ->
                            case substitute definitions definition of
                                Ok current ->
                                    refresh others (Dict.insert name current definitions)

                                Err error ->
                                    Err error

                        needed ->
                            refresh (needed ++ names) definitions


isStale : Definitions -> String -> Bool
isStale definitions name =
    Dict.get name definitions
        |> Maybe.Extra.unwrap False (\definition -> not (List.isEmpty (definedIn definitions definition)))



-- DEFINITIONS


{-| The locations in the expression that have a definition.
-}
definedIn : Definitions -> Expression -> List String
definedIn definitions expression =
    List.filter (\name -> Dict.member name definitions) (Dict.keys expression.terms)


{-| Replaces every defined location in the expression by its definition. Refuses a result that mentions too many.
-}
substitute : Definitions -> Expression -> Result Error Expression
substitute definitions expression =
    let
        replace ( name, factor ) result =
            case Dict.get name definitions of
                Just definition ->
                    addMultiple factor definition { result | terms = Dict.remove name result.terms }

                Nothing ->
                    Ok result
    in
    Result.Extra.foldlWhileOk replace expression (Dict.toList expression.terms)
        |> Result.Extra.filter Unsupported (\{ terms } -> Dict.size terms <= maxUnknowns)


{-| Solves a statement about free locations for the one that `choose` picks. The result has this one definition, or none
if the statement says nothing new.
-}
define : (Dict String Fraction -> Maybe ( String, Fraction )) -> Expression -> Result Error Definitions
define choose statement =
    case choose statement.terms of
        Just ( name, factor ) ->
            addMultiple (Fraction.negativeReciprocal factor) { statement | terms = Dict.remove name statement.terms } zero
                |> Result.map (Dict.singleton name)

        Nothing ->
            if statement == zero then
                Ok Dict.empty

            else
                Err Malformed


{-| The place of a location whose definition is up to date. It is certain only if no free location is left in it.
-}
placeOf : String -> Definitions -> Result Error String
placeOf wanted definitions =
    case Dict.get wanted definitions of
        Just { terms, x, y } ->
            case ( Dict.isEmpty terms, Fraction.toInt x, Fraction.toInt y ) of
                ( True, Just wholeX, Just wholeY ) ->
                    Ok (String.fromInt wholeX ++ "," ++ String.fromInt wholeY)

                _ ->
                    Err NoAnswer

        Nothing ->
            Err NoAnswer



-- EXPRESSIONS


{-| A point plus multiples of locations; no factor is zero. Both coordinates have the same factors.
-}
type alias Expression =
    { terms : Dict String Fraction, x : Fraction, y : Fraction }


zero : Expression
zero =
    point 0 0


point : Int -> Int -> Expression
point x y =
    { terms = Dict.empty, x = Fraction.fromInt x, y = Fraction.fromInt y }


{-| `addMultiple factor added expression` is `expression + factor * added`.
-}
addMultiple : Fraction -> Expression -> Expression -> Result Error Expression
addMultiple factor added expression =
    Result.map3 Expression
        (Result.Extra.foldlWhileOk (addTerm factor) expression.terms (Dict.toList added.terms))
        (Fraction.addProduct factor added.x expression.x)
        (Fraction.addProduct factor added.y expression.y)


addTerm : Fraction -> ( String, Fraction ) -> Dict String Fraction -> Result Error (Dict String Fraction)
addTerm multiplier ( name, factor ) terms =
    Fraction.addProduct multiplier factor (Maybe.withDefault (Fraction.fromInt 0) (Dict.get name terms))
        |> Result.map
            (\sum ->
                if Fraction.isZero sum then
                    Dict.remove name terms

                else
                    Dict.insert name sum terms
            )



-- PARSER


{-| Every statement as an expression that equals zero.
-}
parse : String -> Result Error (List Expression)
parse text =
    Result.Extra.combineMap toStatement (Text.linesOfWords text)


toStatement : List String -> Result Error Expression
toStatement line =
    case line of
        [ name, "is", "at", place ] ->
            Result.andThen (addLocations [ ( name, -1 ) ]) (toPoint place)

        [ name, "is", offset, "from", start ] ->
            Result.andThen (addLocations [ ( name, -1 ), ( start, 1 ) ]) (toPoint offset)

        [ name, "is", "between", first, "and", second ] ->
            addLocations [ ( name, -2 ), ( first, 1 ), ( second, 1 ) ] zero

        _ ->
            Err Malformed


{-| A statement may name the same location twice, so the factors are added up.
-}
addLocations : List ( String, Int ) -> Expression -> Result Error Expression
addLocations locations expression =
    let
        addLocation ( name, factor ) =
            addTerm (Fraction.fromInt 1) ( name, Fraction.fromInt factor )
    in
    Ok locations
        |> Result.Extra.filter Malformed (List.all (Tuple.first >> String.all Char.isUpper))
        |> Result.andThen (Result.Extra.foldlWhileOk addLocation expression.terms)
        |> Result.map (\terms -> { expression | terms = terms })


toPoint : String -> Result Error Expression
toPoint word =
    case String.split "," word of
        [ x, y ] ->
            Result.map2 point (Text.toNumber x) (Text.toNumber y)

        _ ->
            Err Malformed
