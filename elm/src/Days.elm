module Days exposing (all)

import Day01
import Day07
import Puzzle exposing (Part)


{-| Every solved day with its parts.
-}
all : List ( Int, List Part )
all =
    [ ( 1, [ Day01.partOne, Day01.partTwo ] )
    , ( 7, [ Day07.partOne, Day07.partTwo ] )
    ]
