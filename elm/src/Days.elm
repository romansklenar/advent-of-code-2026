module Days exposing (all)

import Day01
import Day02
import Day03
import Day04
import Day05
import Day06
import Day07
import Day08
import Day09
import Day10
import Day11
import Day12
import Puzzle exposing (Part)


{-| Every solved day with its parts.
-}
all : List ( Int, List Part )
all =
    [ ( 1, [ Day01.partOne, Day01.partTwo ] )
    , ( 2, [ Day02.partOne, Day02.partTwo ] )
    , ( 3, [ Day03.partOne, Day03.partTwo ] )
    , ( 4, [ Day04.partOne, Day04.partTwo ] )
    , ( 5, [ Day05.partOne, Day05.partTwo ] )
    , ( 6, [ Day06.partOne, Day06.partTwo ] )
    , ( 7, [ Day07.partOne, Day07.partTwo ] )
    , ( 8, [ Day08.partOne, Day08.partTwo ] )
    , ( 9, [ Day09.partOne, Day09.partTwo ] )
    , ( 10, [ Day10.partOne, Day10.partTwo ] )
    , ( 11, [ Day11.partOne, Day11.partTwo ] )
    , ( 12, [ Day12.partOne ] )
    ]
