port module Runner exposing (main)

{-| Runs one suite for `scripts/aoc.js test`. Unlike the `elm-test` program it needs no local socket, which Claude Code's
Bash sandbox forbids, and its tests are compiled with `--optimize` like the solutions.
-}

import AllTests
import Dict exposing (Dict)
import Json.Encode as Encode exposing (Value)
import Random
import Test.Runner exposing (SeededRunners(..))


port listSuites : (() -> msg) -> Sub msg


port runSuite : (String -> msg) -> Sub msg


port reply : Value -> Cmd msg


type Msg
    = ListSuites
    | RunSuite String


main : Program (List ( String, String )) (Dict String String) Msg
main =
    Platform.worker
        { init = \examples -> ( Dict.fromList examples, Cmd.none )
        , update = \msg examples -> ( examples, reply (answer examples msg) )
        , subscriptions = \_ -> Sub.batch [ listSuites (\() -> ListSuites), runSuite RunSuite ]
        }


answer : Dict String String -> Msg -> Value
answer examples msg =
    case msg of
        ListSuites ->
            Encode.list (Tuple.first >> Encode.string) AllTests.all

        RunSuite wanted ->
            let
                example name =
                    Dict.get name examples |> Maybe.withDefault ("missing example " ++ name)
            in
            case List.filter (\( name, _ ) -> name == wanted) AllTests.all of
                ( _, suite ) :: _ ->
                    run (Test.Runner.fromTest 100 (Random.initialSeed 2026) (suite example))

                [] ->
                    problem "no such suite"


run : SeededRunners -> Value
run runners =
    case runners of
        Plain tests ->
            Encode.list encodeTest tests

        Only _ ->
            problem "Test.only leaves tests out"

        Skipping _ ->
            problem "Test.skip leaves tests out"

        Invalid message ->
            problem message


encodeTest : Test.Runner.Runner -> Value
encodeTest test =
    Encode.object
        [ ( "name", Encode.string (String.join " > " (List.reverse test.labels)) )
        , ( "failures"
          , List.filterMap Test.Runner.getFailureReason (test.run ())
                |> Encode.list (\failure -> Encode.string failure.description)
          )
        ]


problem : String -> Value
problem message =
    Encode.list identity
        [ Encode.object [ ( "name", Encode.string "suite" ), ( "failures", Encode.list Encode.string [ message ] ) ] ]
