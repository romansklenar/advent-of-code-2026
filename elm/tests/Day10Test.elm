module Day10Test exposing (suite)

import Check
import Day10
import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day10.partOne, Day10.partTwo ]


{-| Both parts, on inputs that are too large for the naive versions.
-}
bothLarge : List Part
bothLarge =
    List.map Check.naiveMayRefuse both


suite : (String -> String) -> Test
suite example =
    let
        exampleRegion index =
            String.split "\n\n" (example "10.txt")
                |> List.drop index
                |> List.head
                |> Maybe.withDefault ""
    in
    describe "Day 10"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day10.partOne ] (example "10.txt") "48384"
            , test "part two" <|
                \_ -> Check.answer [ Day10.partTwo ] (example "10.txt") "11424"
            , test "the first region, part one" <|
                \_ -> Check.answer [ Day10.partOne ] (exampleRegion 0) "28"
            , test "the first region, part two" <|
                \_ -> Check.answer [ Day10.partTwo ] (exampleRegion 0) "21"
            , test "the second region, part two" <|
                \_ -> Check.answer [ Day10.partTwo ] (exampleRegion 1) "16"
            , test "the third region, part two" <|
                \_ -> Check.answer [ Day10.partTwo ] (exampleRegion 2) "34"
            ]
        , describe "broadcasts"
            [ test "every direction" <|
                \_ -> Check.answer both "@S\n\nS@\n\n@\nS\n\nS\n@\n\n@..S" "3"
            , test "robots that move as one" <|
                \_ -> Check.answer [ Day10.partTwo ] "@.S#@.S" "2"
            , test "the same robots one by one" <|
                \_ -> Check.answer [ Day10.partOne ] "@.S#@.S" "4"
            , test "a robot waits at a crystal" <|
                \_ -> Check.answer [ Day10.partTwo ] "@S#@.S" "2"
            , test "a robot leaves its shelter and returns" <|
                \_ -> Check.answer [ Day10.partTwo ] "@S.#@..\n######S" "4"
            , test "the nearest shelter is not the best one" <|
                \_ -> Check.answer [ Day10.partTwo ] "S@..S#@..S" "3"
            , test "robots that are never sheltered together" <|
                \_ -> Check.error [ Day10.partTwo ] "@S.#@.S" NoAnswer
            , test "three robots of which only pairs can be sheltered" <|
                \_ -> Check.error [ Day10.partTwo ] "@SS.#@S.S#@.SS" NoAnswer
            ]
        , describe "shelters and robots"
            [ test "no region" <|
                \_ -> Check.error both "" NoAnswer
            , test "only blank lines" <|
                \_ -> Check.error both " \n\n" NoAnswer
            , test "a region without robots" <|
                \_ -> Check.answer both "@S\n\n#.S" "0"
            , test "a robot without a shelter" <|
                \_ -> Check.error both "@.#S" NoAnswer
            , test "two robots in one compartment" <|
                \_ -> Check.error both "@S#@.S@" Unsupported
            , test "two robots in one compartment without a shelter" <|
                \_ -> Check.error both "@.@" Unsupported
            , test "two robots in one compartment and another one without a shelter" <|
                \_ -> Check.error both "@.#@S@" Unsupported
            , test "the first region with an error counts" <|
                \_ -> Check.error both "@S\n\n@.\n\n@@S" NoAnswer
            ]
        , describe "format"
            [ test "blank lines, blanks at the end of a row and \\r\\n" <|
                \_ -> Check.answer both "\n\u{000D}\n@.S \u{000D}\n \t\n\n\n@.S\t\n\n" "4"
            , test "rows of different length" <|
                \_ -> Check.answer both "@\n...\n#.S#" "4"
            , test "nothing wraps around at the edge of a row" <|
                \_ -> Check.error both "@.\n#.\nS#" NoAnswer
            , test "a blank before a row" <|
                \_ -> Check.error both " @S" Malformed
            , test "a blank inside a row" <|
                \_ -> Check.error both "@ S" Malformed
            , test "a no-break space" <|
                \_ -> Check.error both "@S\u{00A0}" Malformed
            , test "a small letter" <|
                \_ -> Check.error both "@s" Malformed
            , test "an unknown tile wins over the errors before it" <|
                \_ -> Check.error both "@.@\n\n@\n\n@x" Malformed
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "the largest power of two" <|
                \_ -> Check.answer both (regions 52 "@.S") "4503599627370496"
            , test "a product beyond it" <|
                \_ -> Check.error both (regions 53 "@.S") Unsupported
            , test "a state of 52 bits" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day10.partTwo ] (robots 52 "@S") "1"
            , test "a state of 53 bits" <|
                \_ -> Check.error [ Day10.partTwo ] (robots 53 "@S") Unsupported
            , test "the same robots one by one" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day10.partOne ] (robots 53 "@S") "53"
            ]
        , describe "limits"
            -- A region "@S" stores 2 states in the table of its robot and 2 in the search.
            [ test "just enough states for one region" <|
                \_ -> Check.answer [ Day10.partTwoWithin 4 ] "@S" "1"
            , test "one state too few" <|
                \_ -> Check.error [ onlyLimited 3 ] "@S" Unsupported
            , test "states that never lead to the shelters count too, just enough" <|
                \_ -> Check.answer [ Day10.partTwoWithin 28 ] "@.S.#.@.S" "2"
            , test "states that never lead to the shelters count too, one too few" <|
                \_ -> Check.error [ onlyLimited 27 ] "@.S.#.@.S" Unsupported
            , test "no room for the table" <|
                \_ -> Check.error [ onlyLimited 1 ] "@S" Unsupported
            , test "just enough states for many regions" <|
                \_ -> Check.answer [ Day10.partTwoWithin 4000 ] (regions 1000 "@S") "1"
            , test "the limit is for all regions together" <|
                \_ -> Check.error [ onlyLimited 3999 ] (regions 1000 "@S") Unsupported
            , test "a search with too many states" <|
                \_ -> Check.error [ onlyLimited 16384 ] neverTogether Unsupported
            , test "the real limit" <|
                \_ -> Check.error [ Day10.partTwo ] (regions 5 manyShelters) Unsupported
            ]
        , describe "large compartments"
            [ test "a long way" <|
                \_ -> Check.answer bothLarge ("@" ++ String.repeat 20000 "." ++ "S") "20001"
            , test "two robots without a table for the pair" <|
                \_ -> Check.answer [ Check.naiveMayRefuse Day10.partTwo ] (corridor 100 ++ "#" ++ corridor 200) "201"
            , test "three robots with millions of placements" <|
                \_ ->
                    Check.answer [ Check.naiveMayRefuse Day10.partTwo ]
                        (String.join "#" [ corridor 200, corridor 200, corridor 200 ])
                        "201"
            ]
        , describe "random regions"
            [ test "part one" <|
                \_ -> Check.random 300 (input 3 3) Day10.partOne
            , test "part two" <|
                \_ -> Check.random 300 (input 3 3) Day10.partTwo
            , test "eight robots, too many for the naive version" <|
                \_ -> crowdedRegionsAgree
            ]
        ]


{-| Part two with a limit that the naive version does not have.
-}
onlyLimited : Int -> Part
onlyLimited limit =
    Check.withoutNaive (Day10.partTwoWithin limit)


regions : Int -> String -> String
regions count region =
    String.join "\n\n" (List.repeat count region)


{-| One region with the same compartment, of any number of rows, again and again.
-}
robots : Int -> String -> String
robots count compartment =
    String.split "\n" compartment
        |> List.map (\row -> String.join "#" (List.repeat count row))
        |> String.join "\n"


{-| The robot has to go one tile further than the gap is long.
-}
corridor : Int -> String
corridor gap =
    "@" ++ String.repeat gap "." ++ "S"


{-| Eight robots in rooms of 8 × 8 tiles that are all shelters: 28 pairs with a table of 4,096 states each.
-}
manyShelters : String
manyShelters =
    robots 8 (String.join "\n" ("@SSSSSSS" :: List.repeat 7 "SSSSSSSS"))


{-| Two robots in equal rooms always move alike, but their shelters are at different places. The third robot multiplies
the states that a search has to try.
-}
neverTogether : String
neverTogether =
    let
        row width =
            String.repeat width "."

        rows first last =
            String.join "#" [ first ++ row 59, last ++ row 59, "@" ++ row 65 ]
    in
    String.join "\n"
        (rows "@" "@"
            :: List.repeat 48 (rows "." ".")
            ++ [ String.join "#" [ row 59 ++ "S", row 58 ++ "S.", row 65 ++ "S" ] ]
        )



-- RANDOM INPUTS


{-| Up to so many regions with up to so many robots each.
-}
input : Int -> Int -> Generator String
input maxRegions maxRobots =
    Random.map2 Tuple.pair (Random.int 1 maxRobots) (Random.weighted ( 15, "#" ) [ ( 1, "." ) ])
        |> Random.andThen (\( count, wall ) -> Random.map (sideBySide wall) (Random.list count room))
        |> listUpTo maxRegions
        |> Random.map (String.join "\n\n")


{-| Eight robots in rooms of three kinds. Robots in equal rooms always move alike, so the answer is that for one room of
each kind, which the naive version finds.
-}
crowdedRegionsAgree : Expectation
crowdedRegionsAgree =
    let
        ( regionsOfThree, _ ) =
            Random.step (Random.list 60 (Random.list 3 room)) (Random.initialSeed 2026)

        naive =
            Maybe.withDefault Day10.partTwo.reference Day10.partTwo.naive

        agree rooms _ =
            let
                crowded =
                    sideBySide "#" (List.take 8 (List.concat (List.repeat 3 rooms)))
            in
            case naive (sideBySide "#" rooms) of
                Ok answer ->
                    Check.answer [ Check.withoutNaive Day10.partTwo ] crowded answer

                Err error ->
                    Check.error [ Check.withoutNaive Day10.partTwo ] crowded error
    in
    Expect.all (List.map agree regionsOfThree) ()


listUpTo : Int -> Generator a -> Generator (List a)
listUpTo count item =
    Random.int 1 count |> Random.andThen (\length -> Random.list length item)


{-| Three rows of tiles with a robot in the first column. Usually it can reach a shelter.
-}
room : Generator (List String)
room =
    let
        tiles count =
            Random.weighted ( 6, "." ) [ ( 2, "#" ), ( 2, "S" ) ]
                |> Random.list count
                |> Random.map String.concat
    in
    Random.int 2 4
        |> Random.andThen
            (\width ->
                Random.map3 (\first second third -> [ first, "@" ++ second, third ])
                    (tiles width)
                    (tiles (width - 1))
                    (tiles width)
            )


sideBySide : String -> List (List String) -> String
sideBySide wall rooms =
    List.foldr (List.map2 (::)) [ [], [], [] ] rooms
        |> List.map (String.join wall)
        |> String.join "\n"
