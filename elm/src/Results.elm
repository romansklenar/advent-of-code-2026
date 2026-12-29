module Results exposing (foldl, traverse)

{-| Loops over a list that stop at the first error.
-}


foldl : (a -> b -> Result e b) -> b -> List a -> Result e b
foldl step state list =
    case list of
        [] ->
            Ok state

        first :: rest ->
            case step first state of
                Ok next ->
                    foldl step next rest

                Err error ->
                    Err error


{-| Every element converted, or the first error.
-}
traverse : (a -> Result e b) -> List a -> Result e (List b)
traverse convert list =
    foldl (\item done -> Result.map (\new -> new :: done) (convert item)) [] list
        |> Result.map List.reverse
