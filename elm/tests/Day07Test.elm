module Day07Test exposing (suite)

import Array exposing (Array)
import Check
import Day07
import Expect exposing (Expectation)
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


{-| The tests ask for `SHOVEL`; part two differs only in the name.
-}
shovel : List Part
shovel =
    [ Day07.partOne ]


{-| For inputs longer than the naive version accepts.
-}
longInput : List Part
longInput =
    [ Check.naiveMayRefuse Day07.partOne ]


suite : (String -> String) -> Test
suite example =
    describe "Day 7"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer shovel (example "07.txt") "10185,13797"
            , test "part two" <|
                \_ -> Check.answer [ Day07.partTwo ] (example "07-2.txt") "10,7"
            , test "part two is about X only" <|
                \_ -> Check.error [ Day07.partTwo ] (example "07.txt") NoAnswer
            ]
        , describe "statements read in every direction"
            [ test "placed directly" <|
                \_ -> Check.answer shovel "SHOVEL is at -3,+4" "-3,4"
            , test "from its own offset" <|
                \_ -> Check.answer shovel "SHOVEL is +2,-5 from A\nA is at 10,20" "12,15"
            , test "from the offset of another" <|
                \_ -> Check.answer shovel "A is +2,-5 from SHOVEL\nA is at 10,20" "8,25"
            , test "halfway" <|
                \_ -> Check.answer shovel "SHOVEL is between A and B\nA is at 1,2\nB is at 5,-8" "3,-3"
            , test "one end of a halfway statement" <|
                \_ -> Check.answer shovel "M is between A and SHOVEL\nA is at 1,2\nM is at 5,-8" "9,-18"
            , test "negative zero" <|
                \_ -> Check.answer shovel "A is -0,-0 from SHOVEL\nA is at -0,0" "0,0"
            ]
        , describe "statements that need each other"
            [ test "a sum and a difference" <|
                \_ -> Check.answer shovel "M is at 5,7\nM is between A and SHOVEL\nA is 4,-2 from SHOVEL" "3,8"
            , test "a cycle whose solution needs thirds" <|
                \_ -> Check.answer shovel "SHOVEL is between A and Q\nQ is between SHOVEL and B\nA is at 0,0\nB is at 3,-6" "1,-2"
            , test "thirds that add up to whole numbers" <|
                \_ ->
                    Check.answer shovel
                        "P is between A and Q\nQ is between P and B\nA is at 0,0\nB is at 2,-4\nSHOVEL is between P and Q"
                        "1,-2"
            , test "thirds as the result" <|
                \_ -> Check.error shovel "SHOVEL is between A and Q\nQ is between SHOVEL and B\nA is at 0,0\nB is at 1,1" NoAnswer
            ]
        , describe "halves"
            [ test "on the way" <|
                \_ -> Check.answer shovel "H is between A and B\nA is at 0,0\nB is at 1,3\nH is between B and SHOVEL" "0,0"
            , test "in x" <|
                \_ -> Check.error shovel "SHOVEL is between A and B\nA is at 0,0\nB is at 1,2" NoAnswer
            , test "in y" <|
                \_ -> Check.error shovel "SHOVEL is between A and B\nA is at 0,0\nB is at 2,1" NoAnswer
            , test "a half against a whole number" <|
                \_ -> Check.error shovel "SHOVEL is between A and B\nA is at 0,0\nB is at 1,0\nSHOVEL is at 0,0" Malformed
            ]
        , describe "not determined"
            [ test "an empty input" <|
                \_ -> Check.error shovel "" NoAnswer
            , test "not mentioned" <|
                \_ -> Check.error shovel "A is at 1,2" NoAnswer
            , test "relative to a free location" <|
                \_ -> Check.error shovel "SHOVEL is 1,2 from Z\nB is at 1,2" NoAnswer
            , test "a free location relative to it" <|
                \_ -> Check.error shovel "A is 1,2 from SHOVEL\nB is at 1,2" NoAnswer
            , test "between a known and a free location" <|
                \_ -> Check.error shovel "SHOVEL is between A and Z\nA is at 1,2" NoAnswer
            , test "beside free locations that do not matter" <|
                \_ -> Check.answer shovel "C is between A and B\nSHOVEL is at 1,2\nD is 1,2 from A" "1,2"
            , test "through a free location that cancels out" <|
                \_ ->
                    Check.answer shovel
                        "W is between F and A\nW is between F and SHOVEL\nA is at 1,2"
                        "1,2"
            ]
        , describe "a location twice in one statement"
            [ test "between itself and another" <|
                \_ -> Check.answer shovel "SHOVEL is between SHOVEL and A\nA is at 1,2" "1,2"
            , test "between a location and the same one" <|
                \_ -> Check.answer shovel "SHOVEL is between A and A\nA is at 1,2" "1,2"
            , test "between itself and itself says nothing" <|
                \_ -> Check.error shovel "SHOVEL is between SHOVEL and SHOVEL" NoAnswer
            , test "no offset from itself says nothing" <|
                \_ -> Check.answer shovel "A is 0,-0 from A\nSHOVEL is at 1,2" "1,2"
            , test "an offset from itself" <|
                \_ -> Check.error shovel "A is 0,1 from A\nSHOVEL is at 1,2" Malformed
            ]
        , describe "repeated descriptions"
            [ test "that agree" <|
                \_ -> Check.answer shovel "SHOVEL is at 1,2\nSHOVEL is 1,1 from A\nA is at 0,1\nSHOVEL is at 1,2" "1,2"
            , test "that contradict each other in x" <|
                \_ -> Check.error shovel "SHOVEL is at 1,2\nSHOVEL is at 2,2" Malformed
            , test "that contradict each other in y" <|
                \_ -> Check.error shovel "SHOVEL is at 1,2\nSHOVEL is at 1,3" Malformed
            , test "a contradiction far from the wanted location" <|
                \_ -> Check.error shovel "SHOVEL is at 1,2\nA is 1,0 from B\nB is 1,0 from C\nC is 1,0 from A" Malformed
            , test "a contradiction without the wanted location" <|
                \_ -> Check.error shovel "A is at 1,2\nA is at 2,1" Malformed
            ]
        , describe "format"
            [ test "blank lines, tabs and \\r\\n" <|
                \_ -> Check.answer shovel "\n  SHOVEL  is\t1,2 from A \u{000D}\n\u{000D}\nA is at +01,-2\u{000D}\n" "2,0"
            , describe "malformed lines" (List.map malformed malformedLines)
            ]
        , describe "the exact range, up to 2^53 - 1"
            [ test "a location at its corner" <|
                \_ -> Check.answer shovel "SHOVEL is at 9007199254740991,-9007199254740991" "9007199254740991,-9007199254740991"
            , test "a sum at its end" <|
                \_ -> Check.answer shovel "SHOVEL is 1,0 from A\nA is at 9007199254740990,0" "9007199254740991,0"
            , test "a sum beyond it in x" <|
                \_ -> Check.error shovel "SHOVEL is 1,0 from Z\nZ is at 9007199254740991,0" Unsupported
            , test "a sum beyond it in y" <|
                \_ -> Check.error shovel "SHOVEL is 0,-1 from A\nA is at 0,-9007199254740991" Unsupported
            , test "52 doublings" <|
                \_ -> Check.answer shovel (doublings 52) "4503599627370496,-4503599627370496"
            , test "53 doublings" <|
                \_ -> Check.error shovel (doublings 53) Unsupported
            , test "52 halvings" <|
                \_ -> Check.error shovel (halvings 52) NoAnswer
            , test "53 halvings" <|
                \_ -> Check.error shovel (halvings 53) Unsupported
            , test "a sum of 3^10ths and 2^20ths" <|
                \_ -> Check.error shovel thirdsAndHalves Unsupported
            ]
        , describe "long chains of offsets"
            [ test "each definition needs the next one" <|
                \_ -> Check.answer longInput (lines (chain 100000 ++ [ "SHOVEL is 0,0 from " ++ name 0 ])) "100000,-200000"
            , test "backwards" <|
                \_ ->
                    Check.answer longInput
                        (lines (List.reverse (chain 20000) ++ [ "SHOVEL is 0,0 from " ++ name 0 ]))
                        "20000,-40000"
            , test "shuffled" <|
                \_ ->
                    Check.answer longInput
                        (lines (("SHOVEL is 0,0 from " ++ name 0) :: shuffled (chain 20000)))
                        "20000,-40000"
            , test "with a statement about both ends after each one" <|
                \_ -> Check.answer longInput (lines (chainWithRepeats 10000)) "10000,-20000"
            ]
        , describe "statements that mention many free locations"
            [ test "as many as allowed" <|
                \_ -> Check.answer shovel (lines (fillingUp 48 ++ [ "SHOVEL is at 1,2" ])) "1,2"
            , test "one more" <|
                \_ -> Check.error shovel (lines (fillingUp 49 ++ [ "SHOVEL is at 1,2" ])) Unsupported
            ]
        , describe "random statements about hidden places"
            [ test "the versions agree" <|
                \_ -> Check.random 2000 (Random.map .text statements) Day07.partOne
            , test "an answer is the hidden place" <|
                \_ -> findsHiddenPlaces
            ]
        ]


lines : List String -> String
lines =
    String.join "\n"



-- MALFORMED LINES


malformed : String -> Test
malformed line =
    test ("\"" ++ line ++ "\"") <|
        \_ -> Check.error shovel ("SHOVEL is at 1,2\n" ++ line) Malformed


malformedLines : List String
malformedLines =
    [ "A"
    , "A is"
    , "A is at"
    , "A is at 1"
    , "A is at 1,"
    , "A is at ,1"
    , "A is at 1,2,3"
    , "A is at 1, 2"
    , "A is at 1.5,2"
    , "A is at 1,x"
    , "A is at --1,2"
    , "A is at 9007199254740992,0"
    , "A is at 1,2 from B"
    , "A was at 1,2"
    , "A is 1,2"
    , "A is 1,2 of B"
    , "A is 1 from B"
    , "A is between B"
    , "A is between B and"
    , "A is between B or C"
    , "A is between B and C and D"
    , "a is at 1,2"
    , "Ab is at 1,2"
    , "A1 is at 1,2"
    , "Č is at 1,2"
    , "A is 1,2 from b"
    , "A is between b and C"
    , "A is between B and c"
    , "A is at 1,2\u{00A0}"
    ]



-- CHAINS


{-| A name for each number. The names are in the order of the numbers, which decides what a statement is solved for.
-}
name : Int -> String
name number =
    [ 17576, 676, 26, 1 ]
        |> List.map (\unit -> String.fromChar (Char.fromCode (65 + modBy 26 (number // unit))))
        |> String.concat


{-| Every location is an offset from the next one, and only the last one is placed, at the end.
-}
chain : Int -> List String
chain length =
    List.map link (List.range 0 (length - 1)) ++ [ name length ++ " is at 0,0" ]


link : Int -> String
link number =
    name number ++ " is 1,-2 from " ++ name (number + 1)


chainWithRepeats : Int -> List String
chainWithRepeats length =
    let
        ends =
            name 0 ++ " is " ++ String.fromInt length ++ "," ++ String.fromInt (-2 * length) ++ " from " ++ name length
    in
    chain length ++ List.repeat length ends ++ [ "SHOVEL is 0,0 from " ++ name 0 ]


doublings : Int -> String
doublings count =
    lines
        ("ORIGIN is at 0,0"
            :: (name 0 ++ " is at 1,-1")
            :: List.map (\number -> name number ++ " is between ORIGIN and " ++ name (number + 1)) (List.range 0 (count - 1))
            ++ [ "SHOVEL is 0,0 from " ++ name count ]
        )


halvings : Int -> String
halvings count =
    lines
        ("ORIGIN is at 0,0"
            :: (name 0 ++ " is at 1,-1")
            :: List.map (\number -> name (number + 1) ++ " is between ORIGIN and " ++ name number) (List.range 0 (count - 1))
            ++ [ "SHOVEL is 0,0 from " ++ name count ]
        )


{-| Ten times two thirds of one place, and twenty times a half of another. The two places nearly add up to 0, so their
sum stays small, but bringing it to one denominator leaves the range.
-}
thirdsAndHalves : String
thirdsAndHalves =
    let
        named prefix number =
            prefix ++ name number

        twoThirds number =
            [ named "P" (number + 1) ++ " is between " ++ named "P" number ++ " and " ++ named "Q" number
            , named "Q" number ++ " is between " ++ named "P" (number + 1) ++ " and ORIGIN"
            ]

        half number =
            named "H" (number + 1) ++ " is between " ++ named "H" number ++ " and ORIGIN"
    in
    lines
        ([ "ORIGIN is at 0,0", named "P" 0 ++ " is at 8400001,0", named "H" 0 ++ " is at -152744879597,0" ]
            ++ List.concatMap twoThirds (List.range 0 9)
            ++ List.map half (List.range 0 19)
            ++ [ "SHOVEL is between " ++ named "P" 10 ++ " and " ++ named "H" 20 ]
        )


{-| Each statement defines a location by the one before it and a new free one, so the last statement is about two
more free locations than there are statements. The names make every version solve for the same locations.
-}
fillingUp : Int -> List String
fillingUp count =
    let
        defined number =
            if number == 0 then
                "ZZZZZ"

            else
                "A" ++ name (1000 - number)

        statement number =
            "Z" ++ name number ++ " is between " ++ defined number ++ " and " ++ defined (number + 1)
    in
    List.map statement (List.range 0 (count - 1))


shuffled : List String -> List String
shuffled list =
    Random.step (Random.list (List.length list) (Random.float 0 1)) (Random.initialSeed 7)
        |> Tuple.first
        |> List.map2 (\item key -> ( key, item )) list
        |> List.sort
        |> List.map Tuple.second



-- RANDOM STATEMENTS


{-| Statements and where `SHOVEL` was when they were made. `honest` is false if one of them may be a lie.
-}
type alias Puzzle =
    { text : String, hidden : String, honest : Bool }


{-| Nine locations at equal distances on a line, so that many are halfway between two others. Which name is where is
random.
-}
statements : Generator Puzzle
statements =
    Random.map3 toPuzzle
        (Random.map2 Tuple.pair (Random.int -5 5) (Random.int -5 5))
        (Random.map shuffledNames (Random.list 9 (Random.float 0 1)))
        (Random.map2 Tuple.pair (Random.weighted ( 3, False ) [ ( 1, True ) ]) (Random.int 1 12 |> Random.andThen rules))


rules : Int -> Generator (List Rule)
rules count =
    Random.list count
        (Random.map3 Rule
            (Random.weighted ( 1, At ) [ ( 3, From ), ( 6, Between ) ])
            (Random.int 0 8)
            (Random.int -4 4)
        )


{-| A kind of statement about the location with this index, and how far away the others in it are.
-}
type alias Rule =
    { kind : Kind, index : Int, distance : Int }


type Kind
    = At
    | From
    | Between


shuffledNames : List Float -> Array String
shuffledNames keys =
    List.map2 Tuple.pair keys [ "A", "B", "C", "D", "SHOVEL", "T", "U", "V", "W" ]
        |> List.sort
        |> List.map Tuple.second
        |> Array.fromList


toPuzzle : ( Int, Int ) -> Array String -> ( Bool, List Rule ) -> Puzzle
toPuzzle ( stepX, stepY ) names ( lie, chosen ) =
    let
        nameAt index =
            Array.get index names |> Maybe.withDefault ""

        place index =
            pair (stepX * index + 1) (stepY * index - 2)

        statement { kind, index, distance } =
            case kind of
                At ->
                    nameAt index ++ " is at " ++ place index

                From ->
                    let
                        start =
                            modBy 9 (index + distance)
                    in
                    nameAt index ++ " is " ++ pair (stepX * (index - start)) (stepY * (index - start)) ++ " from " ++ nameAt start

                Between ->
                    let
                        reach =
                            min (abs distance) (min index (8 - index))
                    in
                    nameAt index ++ " is between " ++ nameAt (index - reach) ++ " and " ++ nameAt (index + reach)

        hidden =
            List.range 0 8
                |> List.filter (\index -> nameAt index == "SHOVEL")
                |> List.map place
                |> String.concat

        lies =
            if lie then
                [ nameAt 3 ++ " is 1,0 from " ++ nameAt 5 ]

            else
                []
    in
    { text = lines (List.map statement chosen ++ lies), hidden = hidden, honest = not lie }


pair : Int -> Int -> String
pair x y =
    String.fromInt x ++ "," ++ String.fromInt y


findsHiddenPlaces : Expectation
findsHiddenPlaces =
    let
        ( puzzles, _ ) =
            Random.step (Random.list 2000 statements) (Random.initialSeed 7)

        wrong { text, hidden, honest } =
            honest && not (List.member (Day07.partOne.reference text) [ Ok hidden, Err NoAnswer ])
    in
    case List.filter wrong puzzles of
        [] ->
            Expect.pass

        first :: _ ->
            Expect.fail ("SHOVEL is at " ++ first.hidden ++ " in " ++ String.replace "\n" "; " first.text)
