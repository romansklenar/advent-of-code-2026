module Day04Test exposing (suite)

import Check
import Day04
import Puzzle exposing (Error(..), Part)
import Random exposing (Generator)
import Test exposing (Test, describe, test)


both : List Part
both =
    [ Day04.partOne, Day04.partTwo ]


suite : (String -> String) -> Test
suite example =
    describe "Day 4"
        [ describe "examples"
            [ test "part one" <|
                \_ -> Check.answer [ Day04.partOne ] (example "04.txt") "16"
            , test "part two" <|
                \_ -> Check.answer [ Day04.partTwo ] (example "04-2.txt") "16"
            ]
        , describe "one barcode"
            [ oneBarcode "r" "1"
            , oneBarcode "???" "1"
            , oneBarcode "rgbrgbrgbr" "3"
            , oneBarcode "?rv" "2"
            , oneBarcode "o??v???y" "5"
            , oneBarcode "??bg?v??" "4"
            , oneBarcode "??b?????" "1"
            , oneBarcode "roygbv" "6"
            ]
        , describe "an illegible colour matches two that differ"
            [ oneBarcode "?rg" "2"
            , oneBarcode "r?g" "3"
            , oneBarcode "r?r?g" "3"
            , oneBarcode "?r?r" "1"
            , oneBarcode "r????g" "2"
            ]
        , describe "as many instructions as the barcode is long"
            [ test "2202 colours, the last one different" <|
                \_ -> Check.answer both (String.repeat 2201 "r" ++ "g") "2202"
            ]
        , describe "several lines"
            [ test "are printed one by one in part one" <|
                \_ -> Check.answer [ Day04.partOne ] "rg\nrg\nb" "5"
            , test "are one barcode in part two" <|
                \_ -> Check.answer [ Day04.partTwo ] "rg\nrg\nb" "5"
            , test "need fewer instructions when joined" <|
                \_ -> Check.answer [ Day04.partTwo ] "rgb\nrgb\nr" "3"
            , test "need more instructions when joined" <|
                \_ -> Check.answer [ Day04.partTwo ] "rr\ngg\nrr" "4"
            , test "keep their order when joined" <|
                \_ -> Check.answer [ Day04.partTwo ] "ro\nyr\noy" "3"
            ]
        , describe "no barcode"
            [ test "is an empty sum in part one" <|
                \_ -> Check.answer [ Day04.partOne ] "" "0"
            , test "leaves nothing to print in part two" <|
                \_ -> Check.error [ Day04.partTwo ] "" NoAnswer
            , test "only blanks, part one" <|
                \_ -> Check.answer [ Day04.partOne ] " \n\u{000D}\n\t\n" "0"
            , test "only blanks, part two" <|
                \_ -> Check.error [ Day04.partTwo ] " \n\u{000D}\n\t\n" NoAnswer
            ]
        , describe "format"
            [ test "blank lines, \\r\\n, blanks around a barcode: part one" <|
                \_ -> Check.answer [ Day04.partOne ] blanksAround "5"
            , test "blank lines, \\r\\n, blanks around a barcode: part two" <|
                \_ -> Check.answer [ Day04.partTwo ] blanksAround "2"
            , malformed "a space inside a line" "r g"
            , malformed "a tab inside a line" "r\tg"
            , malformed "a \\r inside a line" "r\u{000D}g"
            , malformed "another letter" "rg\nrxg"
            , malformed "a capital letter" "R"
            , malformed "a digit" "r1"
            , malformed "a no-break space" "rg\u{00A0}"
            , malformed "a character of two units" "r😀g"
            ]
        , describe "random documents"
            [ test "part one" <|
                \_ -> Check.random 1000 damagedDocument Day04.partOne
            , test "part two" <|
                \_ -> Check.random 1000 damagedDocument Day04.partTwo
            ]
        ]


oneBarcode : String -> String -> Test
oneBarcode barcode wanted =
    test barcode <| \_ -> Check.answer both barcode wanted


malformed : String -> String -> Test
malformed name input =
    test name <| \_ -> Check.error both input Malformed


{-| The barcodes `rg`, `rg` and `r`.
-}
blanksAround : String
blanksAround =
    "\n  rg\u{000D}\n\n\trg \t\u{000D}\n \nr"


{-| Up to ten lines that print one short list again and again, with most colours hidden, now and then a wrong one, and
rarely a character that is no colour. Independent random colours would nearly always need a list as long as the barcode.
-}
damagedDocument : Generator String
damagedDocument =
    Random.map2 Tuple.pair (Random.int 1 12) (Random.int 0 10)
        |> Random.andThen
            (\( count, lines ) ->
                Random.map2 (printLines count)
                    (Random.list count colour)
                    (Random.list lines (Random.list 9 damage))
            )


printLines : Int -> List String -> List (List Damage) -> String
printLines count instructions lines =
    let
        printed =
            String.repeat (9 * List.length lines // count + 1) (String.concat instructions)

        printLine index damages =
            List.map2 apply damages (String.split "" (String.slice (9 * index) (9 * index + 9) printed))
                |> String.concat
    in
    String.join "\n" (List.indexedMap printLine lines)


type Damage
    = Intact
    | Becomes String


apply : Damage -> String -> String
apply kind original =
    case kind of
        Intact ->
            original

        Becomes other ->
            other


damage : Generator Damage
damage =
    Random.weighted ( 30, Random.constant Intact )
        [ ( 68, Random.constant (Becomes "?") )
        , ( 1.5, Random.map Becomes colour )
        , ( 0.3, Random.constant (Becomes "x") )
        ]
        |> Random.andThen identity


colour : Generator String
colour =
    Random.uniform "r" [ "o", "y", "g", "b", "v" ]
