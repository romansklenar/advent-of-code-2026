defmodule Aoc.Day08Test do
  use Aoc.DayCase, async: true, day: Aoc.Day08

  alias Aoc.{Data, Day08}

  @shift 100_000_000_000_000

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(8), "dceacbed")
    assert_answer(part_two, Data.example(8), "edebcaac")
  end

  test "the first 5 000 letters of several seeds", %{part_one: part_one} do
    for seed <- ["ab", "abc", "abcde", "QwErTyUiOp"], do: assert_agreement(part_one, input(seed, 1, 5_000))
  end

  test "a password inside the seed", %{part_one: part_one} do
    assert_answer(part_one, input("abcde", 2, 3), "bcd")
    assert_answer(part_one, input("abcde", 5, 1), "e")
  end

  test "upper-case letters stay as they are", %{part_one: part_one} do
    # Step 1 copies A, step 2 copies B and c.
    assert_answer(part_one, input("ABc", 1, 6), "ABcAcB")
  end

  test "a seed of one letter grows to two", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, input("a", 1, 2), "aa")
    assert_answer(part_one, input("a", 2, 1), "a")

    for {start, length} <- [{1, 3}, {2, 2}, {3, 1}, {10 ** 40, 1}],
        do: assert_error(part_one, input("a", start, length), :no_answer)

    assert_error(part_two, input("a", 1, 1), :no_answer)
  end

  test "an empty password, wherever it starts", %{day: day} do
    for seed <- ["a", "abc"], start <- [1, 50, 10 ** 40], do: assert_answer(day, input(seed, start, 0), "")
  end

  test "lines in any order, any blanks, signs", %{part_one: part_one} do
    assert_answer(part_one, "\r\nPassword length: 8\r\n\r\n Seed:\tabcde \r\nPassword  start: +60", "dceacbed")
  end

  test "malformed", %{day: day} do
    [seed, start, length] = lines = ["Seed: abcde", "Password start: 60", "Password length: 8"]

    wrong_lines =
      [[], [start, length], [seed, length], [seed, start], lines ++ [seed], lines ++ ["Hint: x"], [seed, seed, start]] ++
        for(wrong <- ["Seed:", "Seed: ab cd", "Seed: ab1", "Seed: é", <<"Seed: a", 255>>], do: [wrong, start, length]) ++
        for(wrong <- ["", " 0", " -1", " x", " 6x", " 1.5"], do: [seed, "Password start:" <> wrong, length]) ++
        for(wrong <- ["", " -1", " x", " 8 8"], do: [seed, start, "Password length:" <> wrong])

    for lines <- wrong_lines, do: assert_error(day, Enum.join(lines, "\n"), :malformed)
  end

  test "the longest password", %{part_one: part_one} do
    longest = 2 ** 20
    # Agreement alone would also accept two refusals, as the versions share the parser.
    assert {:ok, password} = Day08.part_one(input("abc", 1, longest))
    assert byte_size(password) == longest
    assert_agreement(part_one, input("abc", 1, longest))
    for seed <- ["a", "abc"], do: assert_error(part_one, input(seed, 1, longest + 1), :unsupported)
    assert_error(part_one, input("abc", 1, 10 ** 40), :unsupported)
  end

  test "a long password at a far position would take too long", %{part_one: part_one} do
    # 1 000 digits, squared, times 268 letters is just below 2^28.
    far = 10 ** 999
    assert {:ok, password} = Day08.part_one(input("abc", far, 268))
    assert byte_size(password) == 268

    for {start, length} <- [{far, 269}, {10 ** 40, 2 ** 20}, {10 ** 20_000, 1}],
        do: assert_error(part_one, input("abc", start, length), :unsupported)
  end

  test "naive versions refuse what would take them too long", %{part_one: part_one, part_two: part_two} do
    assert Day08.part_one_naive(input("abc", 11, 10), 20) == {:ok, "bcacacbcbc"}
    assert Day08.part_one_naive(input("abc", 12, 10), 20) == {:error, :unsupported}

    for part <- [part_one, part_two],
        start <- [2 ** 47, 10 ** 40],
        do: assert(part.naive.(input("abc", start, 1)) == {:error, :unsupported})

    assert part_two.naive.(input("abc", 1, 65)) == {:error, :unsupported}
  end

  test "positions of 40 digits and more", %{part_one: part_one, part_two: part_two} do
    for digits <- [18, 19, 40, 41, 100], _ <- 1..20 do
      seed = random_seed()
      start = 10 ** (digits - 1) + :rand.uniform(10 ** (digits - 1))
      password = for position <- start..(start + 4), into: "", do: letter_by_root(seed, position)

      assert_answer(part_one, input(seed, start, 5), password, naive_may_refuse: true)
      assert_answer(part_two, input(seed, start - @shift, 5), password, naive_may_refuse: true)
    end
  end

  test "across the border of two far steps", %{part_one: part_one} do
    for step <- [10 ** 7, 2 ** 31, 10 ** 20 + 7] do
      last = 3 + div(step * (step + 1), 2)
      # The last letter of a step is a copy of the one at `step`, the next one of that at `2 * step + 1`.
      expected = letter_by_root("abc", step) <> letter_by_root("abc", 2 * step + 1)
      assert_answer(part_one, input("abc", last, 2), expected, naive_may_refuse: true)
    end
  end

  test "random passwords", %{part_one: part_one, part_two: part_two} do
    for _ <- 1..500,
        do: assert_agreement(part_one, input(random_seed(), :rand.uniform(3_000), :rand.uniform(40) - 1))

    for _ <- 1..3, do: assert_agreement(part_two, input(random_seed(), :rand.uniform(10 ** 13), 3))
  end

  defp input(seed, start, length), do: "Seed: #{seed}\nPassword start: #{start}\nPassword length: #{length}\n"

  defp random_seed, do: for(_ <- 1..(1 + :rand.uniform(9)), into: "", do: <<Enum.random(?a..?z)>>)

  # Independent of the solution: positions from 0, and the step from an exact square root instead of a search.
  defp letter_by_root(seed, position), do: <<trace(seed, position - 1)>>

  defp trace(seed, index) when index < byte_size(seed), do: :binary.at(seed, index)

  defp trace(seed, index) do
    appended = index - byte_size(seed)
    full_steps = div(root(8 * appended + 1) - 1, 2)
    trace(seed, 2 * full_steps - (appended - div(full_steps * (full_steps + 1), 2)))
  end

  # Newton's method from above: the first value that does not fall is the root rounded down.
  defp root(n), do: root(n, n)

  defp root(n, guess) do
    next = div(guess + div(n, guess), 2)
    if next >= guess, do: guess, else: root(n, next)
  end
end
