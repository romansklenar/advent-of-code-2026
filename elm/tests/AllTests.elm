module AllTests exposing (Examples, all)

import Day01Test
import Day02Test
import Day03Test
import Day04Test
import Day05Test
import Day06Test
import Day07Test
import Day08Test
import Day09Test
import Day10Test
import Day11Test
import Day12Test
import HarnessTest
import Test exposing (Test)


{-| The text of a file in `data/examples/` by its name.
-}
type alias Examples =
    String -> String


{-| Every suite by the name that `make test FILTER=…` takes.
-}
all : List ( String, Examples -> Test )
all =
    [ ( "harness", \_ -> HarnessTest.suite )
    , ( "day01", Day01Test.suite )
    , ( "day02", Day02Test.suite )
    , ( "day03", Day03Test.suite )
    , ( "day04", Day04Test.suite )
    , ( "day05", Day05Test.suite )
    , ( "day06", Day06Test.suite )
    , ( "day07", Day07Test.suite )
    , ( "day08", Day08Test.suite )
    , ( "day09", Day09Test.suite )
    , ( "day10", Day10Test.suite )
    , ( "day11", Day11Test.suite )
    , ( "day12", Day12Test.suite )
    ]
