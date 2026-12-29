module Search exposing (distances, fewestSteps)

{-| Breadth-first search.
-}

import Dict exposing (Dict)


{-| Everything that can be reached from the starts, with the fewest steps to it.
-}
distances : (comparable -> List comparable) -> List comparable -> Dict comparable Int
distances next starts =
    spread next 0 starts Dict.empty


{-| The fewest steps from any of the starts to a goal. It explores everything in reach, also beyond the first goal.
-}
fewestSteps : (comparable -> List comparable) -> (comparable -> Bool) -> List comparable -> Maybe Int
fewestSteps next isGoal starts =
    distances next starts
        |> Dict.filter (\place _ -> isGoal place)
        |> Dict.values
        |> List.minimum


{-| Goes outwards one layer at a time. The layer may name something twice, or again.
-}
spread : (comparable -> List comparable) -> Int -> List comparable -> Dict comparable Int -> Dict comparable Int
spread next steps layer known =
    let
        visit place ( new, all ) =
            if Dict.member place all then
                ( new, all )

            else
                ( place :: new, Dict.insert place steps all )
    in
    case List.foldl visit ( [], known ) layer of
        ( [], all ) ->
            all

        ( new, all ) ->
            spread next (steps + 1) (List.concatMap next new) all
