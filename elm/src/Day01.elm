module Day01 exposing (partOne, partTwo)

{-| Day 1: Dusty Shed. The product of the three most common and of the three least common IDs in a list.
-}

import Checked
import Dict exposing (Dict)
import Dict.Extra
import List.Extra
import Puzzle exposing (Error(..), Part, Solver)
import Result.Extra
import Set
import Text


partOne : Part
partOne =
    { example = "01.txt", naive = Just (naive mostCommonFirst), reference = solve mostCommonFirst, best = Nothing }


partTwo : Part
partTwo =
    { example = "01.txt", naive = Just (naive leastCommonFirst), reference = solve leastCommonFirst, best = Nothing }



-- NAIVE: counts each distinct ID by going through the whole list again, then sorts them all.


naive : Ranking -> Solver
naive ranking text =
    let
        rankAll ids =
            Set.toList (Set.fromList ids)
                |> List.map (\id -> ranking id (List.Extra.count ((==) id) ids))
                |> List.sort
    in
    parse text
        |> Result.andThen (rankAll >> productOfFirstThree)
        |> Puzzle.int



-- REFERENCE: counts in a Dict, then keeps the best three in one pass over the counts.


solve : Ranking -> Solver
solve ranking text =
    parse text
        |> Result.andThen (Dict.Extra.frequencies >> firstThree ranking >> productOfFirstThree)
        |> Puzzle.int


firstThree : Ranking -> Dict Int Int -> List Rank
firstThree ranking counts =
    Dict.foldl (\id count best -> List.take 3 (List.sort (ranking id count :: best))) [] counts



-- RANKING


{-| Sorts IDs: the lower rank comes first. The second part is the ID itself, so the smaller of two equally common IDs
comes first, and no two IDs have the same rank.
-}
type alias Rank =
    ( Int, Int )


{-| The rank of an ID with this count.
-}
type alias Ranking =
    Int -> Int -> Rank


mostCommonFirst : Ranking
mostCommonFirst id count =
    ( -count, id )


leastCommonFirst : Ranking
leastCommonFirst id count =
    ( count, id )


productOfFirstThree : List Rank -> Result Error Int
productOfFirstThree ranks =
    case ranks of
        ( _, first ) :: ( _, second ) :: ( _, third ) :: _ ->
            Checked.mul first second |> Result.andThen (Checked.mul third)

        _ ->
            Err NoAnswer


parse : String -> Result Error (List Int)
parse text =
    Result.Extra.combineMap Text.toNumber (Text.words text)
