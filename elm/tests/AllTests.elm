module AllTests exposing (Examples, all)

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
    ]
