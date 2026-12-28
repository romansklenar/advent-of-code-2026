defmodule Aoc.SupportTest do
  use ExUnit.Case, async: true

  import Aoc.Assertions
  import ExUnit.CaptureIO

  alias Aoc.{Bench, Day, Part, Result, Text}

  test "words and lines" do
    assert Text.words("  a\tbc\r\n\nd ") == ["a", "bc", "d"]
    assert Text.words(" \r\n") == []
    # Control characters separate words, but no other blank does.
    assert Text.words("a\0b\u00a0c\u0085d\u2028e") == ["a", "b\u00a0c\u0085d\u2028e"]
    assert Text.lines_of_words("a\rb\r\n \nc") == [["a", "b"], ["c"]]
  end

  test "every byte up to the space separates words, and no other" do
    for byte <- 0..255 do
      words = if byte <= ?\s, do: ["a", "b"], else: [<<?a, byte, ?b>>]
      assert Text.words(<<?a, byte, ?b>>) == words
      assert Text.lines_of_words(<<?a, byte, ?b>>) == if(byte == ?\n, do: [["a"], ["b"]], else: [words])
    end
  end

  test "a condition in a with, and a condition on every byte" do
    assert Result.check(true, :malformed) == :ok
    assert Result.check(false, :no_answer) == {:error, :no_answer}
    assert Text.all_bytes?("", &(&1 == ?a))
    assert Text.all_bytes?("aa", &(&1 == ?a))
    for word <- ["ab", "ba", <<?a, 255>>], do: refute(Text.all_bytes?(word, &(&1 == ?a)))
  end

  test "numbers" do
    huge = Integer.pow(10, 40)

    assert Enum.map(["7", "+7", "-7", "#{huge}"], &Text.to_number/1) == [
             ok: 7,
             ok: 7,
             ok: -7,
             ok: huge
           ]

    for word <- ["", "-", "7x", "x7", "1_0", " 7", "٣", <<255>>] do
      assert Text.to_number(word) == {:error, :malformed}, inspect(word)
    end
  end

  test "map and reduce stop at the first error" do
    assert Result.map(["1", "2"], &Text.to_number/1) == {:ok, [1, 2]}
    assert Result.map([], &Text.to_number/1) == {:ok, []}

    fun = fn
      1 -> {:ok, 1}
      2 -> {:error, :no_answer}
      _ -> raise "went on"
    end

    assert Result.map([1, 2, 3], fun) == {:error, :no_answer}
    assert Result.reduce([1, 2], 10, &{:ok, &1 + &2}) == {:ok, 13}
  end

  test "a refusing naive version does not pass silently" do
    part = %Part{naive: fn _ -> {:error, :unsupported} end, reference: fn _ -> {:ok, 1} end}
    assert_raise ExUnit.AssertionError, fn -> assert_answer(part, "", 1) end
    assert_raise ExUnit.AssertionError, fn -> assert_agreement(part, "") end
    assert_answer(part, "", 1, naive_may_refuse: true)
  end

  test "different outcomes and crashes fail" do
    one = fn _ -> {:ok, 1} end
    crash = fn _ -> raise "bug" end

    for part <- [
          %Part{naive: fn _ -> {:ok, 2} end, reference: one},
          %Part{naive: one, reference: fn _ -> {:error, :no_answer} end},
          # No other version may refuse, and the same crash in every version is no agreement.
          %Part{naive: one, reference: one, best: fn _ -> {:error, :unsupported} end},
          %Part{naive: crash, reference: crash},
          %Part{reference: fn _ -> :nonsense end}
        ] do
      assert_raise ExUnit.AssertionError, fn -> assert_agreement(part, "") end
      day = %Day{number: 1, parts: [part]}
      capture_io(fn -> refute Bench.check([day]) end)
    end

    assert_agreement(%Part{reference: fn _ -> {:error, :unsupported} end}, "")
  end

  test "a number beyond the limit of the virtual machine is unsupported, not a crash" do
    assert Part.outcome(fn _ -> {:ok, Integer.pow(2, 1_000_000_000)} end, "") == {:error, :unsupported}
  end

  test "a crash does not show the input" do
    assert {:crash, text} = Part.outcome(fn input -> String.to_integer(input) end, "secret")
    assert text =~ "ArgumentError at"
    refute text =~ "secret"
  end
end
