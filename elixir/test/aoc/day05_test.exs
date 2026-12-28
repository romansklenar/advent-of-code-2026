defmodule Aoc.Day05Test do
  use Aoc.DayCase, async: true, day: Aoc.Day05

  alias Aoc.{Data, Day05}

  # The values other than 0 that the buttons reach, worked out by hand.
  defp assert_reached(part, input, values, options \\ []), do: assert_answer(part, input, Enum.sum(values), options)

  test "example", %{part_one: part_one, part_two: part_two} do
    assert_answer(part_one, Data.example(5), 4_268)
    assert_answer(part_two, Data.example(5), 35_332_647)
  end

  test "each kind of button", %{part_one: part_one, part_two: part_two} do
    assert_reached(part_one, "[3]", [3, 33, 333])
    assert_reached(part_two, "[3]", [3, 33, 333, 3_333])

    assert_reached(part_one, "[0->3] [*11]", [3, 33, 363])
    assert_reached(part_two, "[0->3] [*11]", [3, 33, 363, 3_993])

    assert_reached(part_one, "[0->118] [/7]", [118, 16, 2])
    assert_reached(part_two, "[0->118] [/7]", [118, 16, 2])

    assert_reached(part_one, "[101] [1->8]", [101, 101_101, 808, 101_101_101, 808_808, 808_101])
    assert_reached(part_two, "[101] [1->8]", [101, 808])

    assert_reached(part_one, "[0->123] [oct]", [123, 173, 255])
    assert_reached(part_two, "[0->123] [oct]", [123, 173, 255, 377, 571, 1_073, 2_061, 4_015, 7_657])

    assert_reached(part_one, "[26] [bksp]", [26, 2_626, 2, 262_626, 262, 226])
    assert_reached(part_two, "[26] [bksp]", [26, 2_626, 2, 262, 226, 22, 2_226, 222])
  end

  test "buttons on a displayed 0", %{day: day} do
    assert_reached(day, "[0] [00] [1->8] [*5] [/5] [oct] [bksp]", [])
    assert_reached(day, "[0->8]", [8])
    assert_reached(day, "[0->08]", [8])
  end

  test "leading zeros of a label count, those of a value vanish", %{day: day, part_one: part_one, part_two: part_two} do
    assert_reached(part_one, "[0->5] [05]", [5, 505, 555, 50_505])
    assert_reached(part_two, "[0->5] [05]", [5, 505, 555])
    assert_reached(part_two, "[1100] [1->0]", [1_100])
    # Eight zeros are a 0 and fit the display.
    assert_reached(part_two, "[1111] [1->00]", [1_111])
    assert_reached(day, "[0->5] [5->#{String.duplicate("0", 1_200)}1]", [5, 1], naive_may_refuse: true)
  end

  test "a replacement goes from left to right without overlaps", %{part_one: part_one, part_two: part_two} do
    assert_reached(part_one, "[111] [11->2]", [111, 111_111, 21, 111_111_111, 222, 21_111])
    assert_reached(part_two, "[111] [11->2]", [111, 21])
    assert_reached(part_two, "[1212] [12->3]", [1_212, 33])
  end

  test "only part two has a display limit", %{part_one: part_one, part_two: part_two} do
    assert_reached(part_two, "[4096] [*2]", [4_096, 8_192])
    assert_reached(part_two, "[9999]", [9_999])
    assert_reached(part_two, "[10000]", [])
    # A value of five digits on the way to a small one.
    assert_reached(part_one, "[60000] [/30000]", [60_000, 6_000_060_000, 2, 600_006_000_060_000, 200_002, 260_000])
    assert_reached(part_two, "[60000] [/30000]", [])
  end

  test "no buttons", %{day: day} do
    for input <- ["", " \r\n\n"], do: assert_answer(day, input, 0)
  end

  test "any blanks between the buttons, and the same button twice", %{part_one: part_one} do
    assert_answer(part_one, "\r\n [3]\t[3]\r\n\r\n[bksp] ", 3 + 33 + 333)
  end

  test "malformed buttons", %{day: day} do
    for word <-
          ~w([] [ ] 3 [3 3] [[3]] [3]] [3][4] [x] [3x] [+3] [-3] [*] [*-2] [*+2] [*x] [/] [/0] [/00] [/-1]
                   [->] [1->] [->1] [1-2] [1->2->3] [-1->2] [1->+2] [1->x] [OCT] [oct3] [bksp]x) ++
            ["[1 ->2]", "[\u0663]", <<?[, 255, ?]>>] do
      assert_error(day, word, :malformed)
      assert_error(day, "[3] #{word}", :malformed)
    end
  end

  test "very large numbers are exact", %{part_one: part_one, part_two: part_two} do
    # Forty nines: neither it nor twice it contains a 0, so the first button works only once.
    huge = Integer.pow(10, 40) - 1
    assert_reached(part_one, "[0->2] [*#{huge}]", [2, 2 * huge, 2 * huge * huge])
    assert_reached(part_two, "[0->2] [*#{huge}] [/#{huge}] [2->#{huge}]", [2])
    assert_answer(part_two, "[#{huge}]", 0)
  end

  test "part one refuses a value of more than a thousand digits", %{part_one: part_one, part_two: part_two} do
    longest = String.duplicate("9", 1_000)
    assert_answer(part_one, "[0->#{longest}]", longest, naive_may_refuse: true)
    assert_error(part_one, "[0->#{longest}9]", :unsupported)
    assert_error(part_one, "[#{longest}]", :unsupported)
    assert_answer(part_two, "[#{longest}9] [0->#{longest}9]", 0, naive_may_refuse: true)

    # 40 digits, then 1600.
    growing = "[1] [1->#{String.duplicate("1", 40)}]"
    assert_error(part_one, growing, :unsupported)
    assert_answer(part_two, growing, 1 + 11 + 111 + 1_111)
  end

  test "part one refuses to collect too many values" do
    # 0 and every number of one to three digits 1 or 2.
    assert Day05.part_one("[1] [2]", 15) == {:ok, 3 + 66 + 1_332}
    assert Day05.part_one("[1] [2]", 14) == {:error, :unsupported}
  end

  test "part one by default collects many values, but not millions", %{part_one: part_one} do
    # 40 buttons reach over 60 000 values, 150 over three million.
    assert_agreement(part_one, Enum.map_join(10..49, " ", &"[#{&1}]"))
    assert_error(part_one, Enum.map_join(101..250, " ", &"[#{&1}]"), :unsupported)
  end

  test "a very long replacement in part two does not fit the display", %{part_two: part_two} do
    # Four of them are more digits than the virtual machine can hold in a number.
    sevens = String.duplicate("7", 400_000)
    assert_reached(part_two, "[1] [1->#{sevens}]", [1, 11, 111, 1_111], naive_may_refuse: true)
  end

  # Few different digits, so that replacements often match.
  test "random buttons", %{day: day} do
    for _ <- 1..250 do
      buttons = for _ <- 1..:rand.uniform(5), do: random_button(:rand.uniform(6))
      assert_agreement(day, Enum.join(buttons, " "))
    end
  end

  defp random_button(1), do: "[#{random_digits()}]"
  defp random_button(2), do: "[*#{:rand.uniform(13) - 1}]"
  defp random_button(3), do: "[/#{:rand.uniform(12)}]"
  defp random_button(4), do: "[#{random_digits()}->#{random_digits()}]"
  defp random_button(5), do: "[oct]"
  defp random_button(6), do: "[bksp]"

  defp random_digits, do: Enum.map_join(1..:rand.uniform(3), fn _ -> :rand.uniform(4) - 1 end)
end
