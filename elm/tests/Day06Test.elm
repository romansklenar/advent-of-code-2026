module Day06Test exposing (suite)

import Check
import Day06 exposing (Anchor, Point)
import Dict
import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day06.partOne, Day06.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 6"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day06.partOne ] (example "06.txt") "6"
            , test "part two, every light" <|
                \_ ->
                    [ ( 4, "10,20" ), ( 9, "10,21" ), ( 2, "10,22" ), ( 1, "11,20" ), ( 6, "11,21" ), ( 5, "11,22" ) ]
                        ++ [ ( 3, "12,20" ), ( 8, "12,21" ), ( 7, "12,22" ) ]
                        |> every (\( light, point ) -> Check.answer [ inExample light ] (example "06.txt") point)
            , test "the puzzle's own anchors do not fit it" <|
                \_ -> Check.error [ Day06.partTwo ] (example "06.txt") NoAnswer
            ]
        , describe "the puzzle's own anchors"
            [ test "on a grid that has them, turned and flipped in every way" <|
                \_ -> every (\orient -> Check.answer [ Day06.partTwo ] (withPuzzleAnchors orient) "40,45") orientations
            , test "without light 2026" <|
                \_ -> Check.error [ Day06.partTwo ] (String.replace "2026" "9999" (withPuzzleAnchors identity)) NoAnswer
            ]
        , describe "placements of a grid of side 3, lights 1 to 9 row by row"
            [ test "a mirrored grid" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 0, 1 ) ), ( 4, ( 1, 0 ) ) ] 6 (Ok "1,2")
            , test "negative coordinates" <|
                \_ -> placed [ ( 1, ( -5, -5 ) ), ( 2, ( -6, -5 ) ), ( 4, ( -5, -6 ) ) ] 9 (Ok "-7,-7")
            , test "anchors on one line, the wanted light on it too" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 1, 0 ) ) ] 3 (Ok "2,0")
            , test "anchors on a diagonal, the wanted light on it too" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 5, ( 1, 1 ) ) ] 9 (Ok "2,2")
            , test "anchors on one line, the wanted light beside it" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 1, 0 ) ), ( 3, ( 2, 0 ) ) ] 4 (Err NoAnswer)
            , test "anchors on one point" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 0, 0 ) ) ] 1 (Err NoAnswer)
            , test "anchors twice as far apart" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 2, 0 ) ), ( 4, ( 0, 2 ) ) ] 9 (Err NoAnswer)
            , test "a tilted grid" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 3, 4 ) ), ( 4, ( -4, 3 ) ) ] 9 (Err NoAnswer)
            , test "a missing anchor" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 1, 0 ) ), ( 10, ( 0, 1 ) ) ] 9 (Err NoAnswer)
            , test "a missing wanted light" <|
                \_ -> placed [ ( 1, ( 0, 0 ) ), ( 2, ( 1, 0 ) ), ( 4, ( 0, 1 ) ) ] 10 (Err NoAnswer)
            ]
        , describe "size"
            [ test "no wires" <|
                \_ -> every (\input -> Check.error both input NoAnswer) [ "", " \n\n" ]
            , test "an even side has no middle" <|
                \_ -> every (\side -> Check.error [ Day06.partOne ] (text (wires side identity)) NoAnswer) [ 2, 4, 10 ]
            , test "but its lights have places" <|
                \_ ->
                    Check.answer [ Day06.partTwoWith [ ( 1, ( 0, 0 ) ), ( 2, ( 1, 0 ) ), ( 3, ( 0, 1 ) ) ] 4 ]
                        "1-2,3\n4-2,3"
                        "1,1"
            ]
        , describe "format"
            [ test "wires listed twice and from both ends, blanks, tabs and \\r\\n" <|
                \_ -> Check.answer [ Day06.partOne ] ("\n\t" ++ String.replace "\n" "\u{000D}\n\n " (threeByThree ++ "\n2-1,1,3,5")) "5"
            , test "signs and leading zeros" <|
                \_ -> Check.answer [ Day06.partOne ] (String.replace "5" "+05" threeByThree ++ "\n5-2") "5"
            , test "the largest ID" <|
                \_ -> Check.answer [ Day06.partOne ] (String.replace "5" "9007199254740991" threeByThree) "9007199254740991"
            , test "an ID beyond it" <|
                \_ -> malformed (String.replace "5" "9007199254740992" threeByThree)
            , test "lines that are no lists" <|
                \_ ->
                    [ "1", "-", "1-", "-1", "1-2,", "1-,2", "1-2,,4", "1--2", "-1-2", "1-2-3", "a-1", "1-a", "1-2.0", "1-2, 4", "1-\u{00A0}2" ]
                        |> every (\line -> Expect.all [ \_ -> malformed line, \_ -> malformed (threeByThree ++ "\n" ++ line) ] ())
            ]
        , describe "wires that are no square grid"
            [ test "one light, one wire, a triangle, a ring" <|
                \_ -> every malformed [ "1-1", "1-2", "1-2,3\n2-3", text (List.range 1 9 |> List.map (\n -> ( n, modBy 9 n + 1 ))) ]
            , test "a rectangle" <|
                \_ -> malformed "1-2,4\n2-3,5\n3-6\n4-5\n5-6"
            , test "two grids" <|
                \_ -> malformed (text (wires 3 identity ++ wires 3 ((+) 9)))
            , test "a torus" <|
                \_ -> malformed (threeByThree ++ "\n1-3,7\n4-6\n7-9\n2-8\n3-9")
            , test "a light wired to itself" <|
                \_ -> malformed (threeByThree ++ "\n5-5")
            , test "two such lights in place of one wire" <|
                \_ -> every (\wire -> malformed (text (( 1, 1 ) :: ( 5, 5 ) :: without wire (wires 3 identity)))) (wires 3 identity)
            , test "any wire missing, added or in the wrong place" <|
                \_ -> every (\side -> every malformed (brokenGrids side)) [ 2, 3, 4 ]
            ]
        , describe "random grids"
            [ test "whose middle and points are known" <|
                \_ -> every checkKnown (sample 200 knownGrid)
            , test "part one, some of them broken" <|
                \_ -> Check.random 500 maybeBroken Day06.partOne
            , test "part two, some of them broken" <|
                \_ -> Check.random 500 maybeBroken (Day06.partTwoWith [ ( 1, ( 5, 5 ) ), ( 2, ( 5, 6 ) ), ( 4, ( 4, 5 ) ) ] 9)
            ]
        , describe "large inputs end without a crash"
            [ test "a grid of side 101" <|
                \_ -> Check.answer [ Day06.partOne ] (text (wires 101 identity)) "5101"
            , test "a chain, a ring, a star and a wheel without a piece of its rim, 20 000 lights each" <|
                \_ ->
                    let
                        chain =
                            List.range 1 19999 |> List.map (\n -> ( n, n + 1 ))

                        star =
                            "1-" ++ String.join "," (List.map String.fromInt (List.range 2 20000))
                    in
                    every malformed
                        [ text chain
                        , text (( 1, 20000 ) :: chain)
                        , star
                        , star ++ "\n" ++ text (List.drop 1 chain)
                        ]
            ]
        ]


malformed : String -> Expectation
malformed input =
    Check.error both input Malformed


{-| Part two with the anchors of the example.
-}
inExample : Int -> Part
inExample =
    Day06.partTwoWith [ ( 1, ( 11, 20 ) ), ( 2, ( 10, 22 ) ), ( 3, ( 12, 20 ) ) ]


placed : List Anchor -> Int -> Result Error String -> Expectation
placed anchors wanted outcome =
    case outcome of
        Ok point ->
            Check.answer [ Day06.partTwoWith anchors wanted ] threeByThree point

        Err error ->
            Check.error [ Day06.partTwoWith anchors wanted ] threeByThree error


{-| The check holds for every item. An empty list would prove nothing.
-}
every : (a -> Expectation) -> List a -> Expectation
every check items =
    Expect.all (List.map (\item () -> check item) items) ()



-- MADE-UP GRIDS


threeByThree : String
threeByThree =
    text (wires 3 identity)


{-| The wires of a grid. The function turns the number of a cell, counted from 1 row by row, into the light's ID.
-}
wires : Int -> (Int -> Int) -> List ( Int, Int )
wires side idOf =
    List.range 1 (side * side)
        |> List.concatMap
            (\cell ->
                (if modBy side cell == 0 then
                    []

                 else
                    [ ( idOf cell, idOf (cell + 1) ) ]
                )
                    ++ (if cell > side * (side - 1) then
                            []

                        else
                            [ ( idOf cell, idOf (cell + side) ) ]
                       )
            )


text : List ( Int, Int ) -> String
text list =
    String.join "\n" (List.map (\( a, b ) -> String.fromInt a ++ "-" ++ String.fromInt b) list)


without : a -> List a -> List a
without item =
    List.filter ((/=) item)


{-| Every grid that differs from a whole one by one wire missing, one more, or one replaced by another.
-}
brokenGrids : Int -> List String
brokenGrids side =
    let
        whole =
            wires side identity

        wrong =
            List.range 1 (side * side)
                |> List.concatMap (\a -> List.map (Tuple.pair a) (List.range (a + 1) (side * side)))
                |> List.filter (\wire -> not (List.member wire whole))

        less =
            List.map (\wire -> without wire whole) whole
    in
    List.map text (less ++ List.concatMap (\extra -> List.map ((::) extra) (whole :: less)) wrong)


{-| A grid of side 51 that covers x and y from 20 to 70 once the puzzle's anchors are in place, with light 2026 at 40,45.
The other IDs start at 10 000. The orientation changes only which cells the named lights are in.
-}
withPuzzleAnchors : (Point -> Point) -> String
withPuzzleAnchors orient =
    let
        named =
            Dict.fromList [ ( ( 47, 30 ), 1 ), ( ( 29, 59 ), 2 ), ( ( 56, 35 ), 3 ), ( ( 40, 45 ), 2026 ) ]

        fromCentre cell =
            ( modBy 51 (cell - 1) - 25, (cell - 1) // 51 - 25 )

        idOf cell =
            Dict.get (Tuple.mapBoth ((+) 45) ((+) 45) (orient (fromCentre cell))) named
                |> Maybe.withDefault (10000 + cell)
    in
    text (wires 51 idOf)


{-| Quarter turns, then the same after a flip. Written differently from the ones in the solution.
-}
orientations : List (Point -> Point)
orientations =
    let
        turn ( x, y ) =
            ( -y, x )

        flip ( x, y ) =
            ( y, x )

        turns =
            [ identity, turn, turn >> turn, turn >> turn >> turn ]
    in
    turns ++ List.map (\turned -> flip >> turned) turns



-- RANDOM GRIDS


sample : Int -> Generator a -> List a
sample count generator =
    Tuple.first (Random.step (Random.list count generator) (Random.initialSeed 2026))


shuffled : List a -> Generator (List a)
shuffled items =
    Random.list (List.length items) (Random.float 0 1)
        |> Random.map (\keys -> List.map2 Tuple.pair keys items |> List.sortBy Tuple.first |> List.map Tuple.second)


{-| A grid with shuffled IDs and wires, and the point of each light, row by row, after some orientation and shift.
-}
type alias Known =
    { side : Int, wires : List ( Int, Int ), lights : List Anchor }


knownGrid : Generator Known
knownGrid =
    Random.map3 (\side turned shift -> ( side, turned, shift ))
        (Random.int 2 7)
        (Random.uniform identity (List.drop 1 orientations))
        (Random.pair (Random.int -50 50) (Random.int -50 50))
        |> Random.andThen
            (\( side, orient, ( shiftX, shiftY ) ) ->
                shuffled (List.range 1 (side * side))
                    |> Random.andThen
                        (\ids ->
                            let
                                idOf cell =
                                    Maybe.withDefault 0 (List.head (List.drop (cell - 1) ids))

                                pointOf index =
                                    orient ( modBy side index, index // side )
                                        |> Tuple.mapBoth ((+) shiftX) ((+) shiftY)
                            in
                            Random.map
                                (\list -> Known side list (List.indexedMap (\index id -> ( id, pointOf index )) ids))
                                (shuffled (wires side idOf))
                        )
            )


{-| Lights 1 to 4 are the anchors. If they happen to be on one line, the versions must only agree.
-}
checkKnown : Known -> Expectation
checkKnown grid =
    let
        input =
            text grid.wires

        anchors =
            List.filter (\( id, _ ) -> id <= 4) grid.lights

        checkLight ( id, ( x, y ) ) =
            if onOneLine (List.map Tuple.second anchors) then
                Check.agree [ Day06.partTwoWith anchors id ] input

            else
                Check.answer [ Day06.partTwoWith anchors id ] input (String.fromInt x ++ "," ++ String.fromInt y)

        checkMiddle =
            case ( modBy 2 grid.side, List.drop (grid.side * grid.side // 2) grid.lights ) of
                ( 1, ( id, _ ) :: _ ) ->
                    Check.answer [ Day06.partOne ] input (String.fromInt id)

                _ ->
                    Check.error [ Day06.partOne ] input NoAnswer
    in
    every identity (checkMiddle :: List.map checkLight (List.take 5 grid.lights))


onOneLine : List Point -> Bool
onOneLine points =
    case points of
        ( x, y ) :: ( x2, y2 ) :: others ->
            List.all (\( x3, y3 ) -> (x2 - x) * (y3 - y) == (x3 - x) * (y2 - y)) others

        _ ->
            True


{-| Grids of side 2 to 4 with lights numbered row by row. Half of them get one or two more wires, which may be
anything, and half of them, whether they got any or not, lose one or two.
-}
maybeBroken : Generator String
maybeBroken =
    Random.map3 (\side added removed -> ( side, added, removed ))
        (Random.weighted ( 1, 2 ) [ ( 4, 3 ), ( 1, 4 ) ])
        (Random.uniform 0 [ 0, 1, 2 ])
        (Random.uniform 0 [ 0, 1, 2 ])
        |> Random.andThen
            (\( side, added, removed ) ->
                let
                    light =
                        Random.int 1 (side * side)
                in
                Random.map2 (\list extra -> text (extra ++ List.drop removed list))
                    (shuffled (wires side identity))
                    (Random.list added (Random.pair light light))
            )
