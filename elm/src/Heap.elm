module Heap exposing (Heap, empty, insert, pop)

{-| A priority queue, which neither elm/core nor core-extra has: a leftist heap. The path to the right is the shortest way
out of every node, so `merge` goes only O(log n) deep.
-}


{-| The length of the path to the right, the lowest priority with its item, and the rest.
-}
type Heap a
    = Empty
    | Node Int Int a (Heap a) (Heap a)


empty : Heap a
empty =
    Empty


insert : Int -> a -> Heap a -> Heap a
insert priority item =
    merge (Node 1 priority item Empty Empty)


{-| The lowest priority, its item, and the heap without them.
-}
pop : Heap a -> Maybe ( Int, a, Heap a )
pop heap =
    case heap of
        Empty ->
            Nothing

        Node _ priority item left right ->
            Just ( priority, item, merge left right )


merge : Heap a -> Heap a -> Heap a
merge one two =
    case ( one, two ) of
        ( Empty, _ ) ->
            two

        ( _, Empty ) ->
            one

        ( Node _ first item left right, Node _ second otherItem otherLeft otherRight ) ->
            if first <= second then
                node first item left (merge right two)

            else
                node second otherItem otherLeft (merge one otherRight)


node : Int -> a -> Heap a -> Heap a -> Heap a
node priority item one two =
    if depth one >= depth two then
        Node (depth two + 1) priority item one two

    else
        Node (depth one + 1) priority item two one


depth : Heap a -> Int
depth heap =
    case heap of
        Empty ->
            0

        Node length _ _ _ _ ->
            length
