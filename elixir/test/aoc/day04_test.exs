defmodule Aoc.Day04Test do
  use ExUnit.Case, async: true

  import Aoc.Assertions

  alias Aoc.{Data, Day04}

  setup_all do
    %{parts: [part_one, part_two]} = day = Day04.day()
    %{day: day, part_one: part_one, part_two: part_two}
  end

  test "examples", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(4), 16)
    assert_answer(part_two, Data.example(4, 2), 16)
  end

  test "single barcodes, the same in both parts", %{day: day} do
    for {barcode, fewest} <- [
          {"rgbrgbrgbr", 3},
          {"?rv", 2},
          {"o??v???y", 5},
          {"??bg?v??", 4},
          {"??b?????", 1},
          {"?", 1},
          {"???", 1},
          {"r", 1},
          {"roygbv", 6},
          {"rgrgr", 2}
        ],
        do: assert_answer(day, barcode, fewest)
  end

  test "an illegible colour does not hide that its neighbours differ", %{day: day} do
    for {barcode, fewest} <- [{"?rg", 2}, {"r?g", 3}, {"r?r?g", 3}, {"r???g", 3}, {"?r?r", 1}],
        do: assert_answer(day, barcode, fewest)
  end

  test "a list as long as its barcode", %{day: day} do
    assert_answer(day, String.duplicate("r", 1_500) <> "g", 1_501)
  end

  test "joining the lines changes the answer", %{part_one: part_one, part_two: part_two} do
    for {input, sum, joined} <- [{"rg\nrg", 4, 2}, {"r\ng", 2, 2}, {"rr\nrg", 3, 4}, {"r?\n?g", 2, 2}] do
      assert_answer(part_one, input, sum)
      assert_answer(part_two, input, joined)
    end
  end

  test "blanks around the lines and blank lines", %{part_one: part_one, part_two: part_two} do
    input = "\r\n rgb\t\r\n\r\n  \nr?b \r\n\n"
    assert_answer(part_one, input, 6)
    assert_answer(part_two, input, 3)
  end

  test "no barcodes", %{part_one: part_one, part_two: part_two} do
    for input <- ["", "\n", " \r\n\t\n"] do
      assert_answer(part_one, input, 0)
      assert_error(part_two, input, :no_answer)
    end
  end

  test "malformed, also with a blank inside a line", %{day: day} do
    for line <- ["r g", "r\tg", "r\rg", "R", "rxg", "r1", "r!", "r\u00A0", "é", <<255>>, <<?r, 200>>] do
      assert_error(day, line, :malformed)
      assert_error(day, "rgb\n#{line}\nrgb\n", :malformed)
    end
  end

  # Independent random colours nearly always need a list about as long as the barcode. So these documents print
  # a short list, hide a part of it and at times show a wrong colour.
  test "random documents", %{day: day} do
    :rand.seed(:exsss, 1)

    for _ <- 1..1_500, do: assert_agreement(day, random_document())
  end

  test "accepted answers", %{day: day} do
    assert_accepted_answers(day)
  end

  defp random_document do
    palette = Enum.take(~c"roygbv", 1 + :rand.uniform(5))
    instructions = for _ <- 1..:rand.uniform(50), do: Enum.random(palette)
    legible = :rand.uniform()
    wrong = Enum.random([0, 0, 0.02])

    instructions
    |> Stream.cycle()
    |> Enum.take(:rand.uniform(250))
    |> Enum.map(fn colour ->
      cond do
        :rand.uniform() > legible -> ??
        :rand.uniform() < wrong -> Enum.random(palette)
        true -> colour
      end
    end)
    |> Enum.chunk_every(:rand.uniform(12))
    |> Enum.join("\n")
  end
end
