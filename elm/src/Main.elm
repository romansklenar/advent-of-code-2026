port module Main exposing (main)

{-| The program behind `scripts/aoc.js`, which reads the files and the clock. Everything else happens here.
-}

import Days
import Json.Encode as Encode exposing (Value)
import Puzzle exposing (Error(..), Part, Solver)


port listVersions : (() -> msg) -> Sub msg


{-| Solves the input `calls` times in a row, so that short solutions can be timed.
-}
port solve : (Request -> msg) -> Sub msg


port reply : Value -> Cmd msg


type alias Request =
    { day : Int, part : Int, version : String, input : String, calls : Int }


type Msg
    = ListVersions
    | Solve Request


main : Program () () Msg
main =
    Platform.worker
        { init = \() -> ( (), Cmd.none )
        , update = \msg model -> ( model, reply (answer msg) )
        , subscriptions = \_ -> Sub.batch [ listVersions (\() -> ListVersions), solve Solve ]
        }


answer : Msg -> Value
answer msg =
    case msg of
        ListVersions ->
            Encode.list identity (List.concatMap encodeDay Days.all)

        Solve request ->
            case findVersion request of
                Just solver ->
                    encodeOutcome (repeat request.calls solver request.input (Err Unsupported))

                Nothing ->
                    Encode.object [ ( "error", Encode.string "no such version" ) ]


repeat : Int -> Solver -> String -> Result Error String -> Result Error String
repeat calls solver input last =
    if calls <= 0 then
        last

    else
        repeat (calls - 1) solver input (solver input)


findVersion : Request -> Maybe Solver
findVersion request =
    List.filter (\( number, _ ) -> number == request.day) Days.all
        |> List.concatMap (\( _, parts ) -> List.drop (request.part - 1) parts |> List.take 1)
        |> List.concatMap Puzzle.versions
        |> List.filter (\( name, _ ) -> name == request.version)
        |> List.head
        |> Maybe.map Tuple.second


encodeOutcome : Result Error String -> Value
encodeOutcome outcome =
    case outcome of
        Ok text ->
            Encode.object [ ( "answer", Encode.string text ) ]

        Err error ->
            Encode.object [ ( "error", Encode.string (Puzzle.describe error) ) ]


encodeDay : ( Int, List Part ) -> List Value
encodeDay ( day, parts ) =
    List.indexedMap
        (\index part ->
            Encode.object
                [ ( "day", Encode.int day )
                , ( "part", Encode.int (index + 1) )
                , ( "example", Encode.string part.example )
                , ( "versions", Encode.list (Tuple.first >> Encode.string) (Puzzle.versions part) )
                ]
        )
        parts
