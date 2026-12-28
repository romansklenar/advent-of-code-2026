module Puzzle exposing (Error(..), Part, Solver, describe, int, unsolved, versions)

{-| What a solution is: up to three versions of a part, each from the input text to an answer or a kind of error.
-}


{-| Why there is no answer. A solution never crashes on an input and never returns a silently wrong value.

  - `NoAnswer`: the input is well-formed but has no answer.
  - `Malformed`: the input breaks the puzzle's format.
  - `Unsupported`: a well-formed input this solution does not handle: a number out of range (see `Checked`), a shape
    outside the day's model, or a search that would take too much time or memory.

-}
type Error
    = NoAnswer
    | Malformed
    | Unsupported


type alias Solver =
    String -> Result Error String


{-| `naive` is the oracle for the tests, `reference` the algorithm that every port shares, `best` a faster one where that
is worth it. `example` is the file in `data/examples/` that stands in for the real input where that is missing.
-}
type alias Part =
    { example : String
    , naive : Maybe Solver
    , reference : Solver
    , best : Maybe Solver
    }


versions : Part -> List ( String, Solver )
versions part =
    List.filterMap (\( name, solver ) -> Maybe.map (Tuple.pair name) solver)
        [ ( "naive", part.naive )
        , ( "reference", Just part.reference )
        , ( "best", part.best )
        ]


{-| The answer of a part whose answer is a number.
-}
int : Result Error Int -> Result Error String
int =
    Result.map String.fromInt


describe : Error -> String
describe error =
    case error of
        NoAnswer ->
            "no answer"

        Malformed ->
            "malformed input"

        Unsupported ->
            "unsupported input"


{-| The stub of a day nobody has solved yet.
-}
unsolved : Part
unsolved =
    { example = "", naive = Nothing, reference = \_ -> Err Unsupported, best = Nothing }
