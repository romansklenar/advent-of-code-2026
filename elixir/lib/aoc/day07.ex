defmodule Aoc.Day07 do
  @moduledoc """
  Day 7: the coordinates of one location, given many statements that relate locations to each other.

  A location may have several statements or none of its own, so a statement is not a definition but an
  equation, and the answer comes from all of them together.
  """

  alias Aoc.{Day, Part, Result, Text}

  def day do
    %Day{
      number: 7,
      parts: [
        %Part{naive: &part_one_naive/1, reference: &part_one/1},
        %Part{naive: &part_two_naive/1, reference: &part_two/1, example: 2}
      ]
    }
  end

  # The naive version goes through all the earlier equations for every new one.
  @naive_limit 2_000

  # Fractions are `{numerator, denominator}` in lowest terms, with a positive denominator.
  @zero {0, 1}
  @one {1, 1}

  @spec part_one_naive(String.t(), non_neg_integer()) :: Aoc.result(String.t())
  def part_one_naive(input, limit \\ @naive_limit), do: locate_naive(input, "SHOVEL", limit)

  @spec part_two_naive(String.t(), non_neg_integer()) :: Aoc.result(String.t())
  def part_two_naive(input, limit \\ @naive_limit), do: locate_naive(input, "X", limit)

  # Gauss-Jordan elimination in whole numbers. An equation `{factors, x, y}` says that the sum of
  # factor * location is the point x,y. `solved` maps a location to the only equation that mentions it.
  defp locate_naive(input, wanted, limit) do
    with {:ok, statements} <- parse(input),
         :ok <- if(length(statements) > limit, do: {:error, :unsupported}, else: :ok),
         {:ok, solved} <- Result.reduce(statements, %{}, &add_equation(equation(&1), &2)) do
      case solved do
        %{^wanted => {factors, x, y}} when map_size(factors) == 1 ->
          %{^wanted => factor} = factors
          answer(reduce(x, factor), reduce(y, factor))

        _ ->
          {:error, :no_answer}
      end
    end
  end

  defp equation({:at, name, {x, y}}), do: {%{name => 1}, x, y}
  defp equation({:from, name, {x, y}, a}), do: {combine(%{name => 1}, 1, %{a => 1}, -1), x, y}

  defp equation({:between, name, a, b}),
    do: {combine(%{name => 2}, 1, combine(%{a => 1}, 1, %{b => 1}, 1), -1), 0, 0}

  defp add_equation({factors, _, _} = equation, solved) do
    case Enum.reduce(Map.keys(factors), equation, &eliminate(&1, &2, solved[&1])) do
      {factors, 0, 0} when factors == %{} ->
        {:ok, solved}

      {factors, _, _} when factors == %{} ->
        {:error, :malformed}

      {factors, _, _} = equation ->
        name = factors |> Map.keys() |> Enum.min()
        solved = Map.new(solved, fn {key, older} -> {key, eliminate(name, older, equation)} end)
        {:ok, Map.put(solved, name, equation)}
    end
  end

  # Makes `name` disappear from an equation by subtracting a multiple of the one solved for it.
  defp eliminate(name, {factors, x, y}, {solved_factors, solved_x, solved_y})
       when is_map_key(factors, name) do
    %{^name => factor} = factors
    %{^name => scale} = solved_factors

    factors = combine(factors, scale, solved_factors, -factor)
    x = scale * x - factor * solved_x
    y = scale * y - factor * solved_y
    divisor = Enum.reduce(Map.values(factors), Integer.gcd(x, y), &Integer.gcd/2)

    if divisor > 1,
      do: {Map.new(factors, fn {key, f} -> {key, div(f, divisor)} end), div(x, divisor), div(y, divisor)},
      else: {factors, x, y}
  end

  defp eliminate(_name, equation, _solved), do: equation

  # a * scale_a + b * scale_b for two maps of factors, without the zeros.
  defp combine(a, scale_a, b, scale_b) do
    a = Map.new(a, fn {name, factor} -> {name, factor * scale_a} end)
    b = Map.new(b, fn {name, factor} -> {name, factor * scale_b} end)
    Map.merge(a, b, fn _, p, q -> p + q end) |> Map.reject(fn {_, factor} -> factor == 0 end)
  end

  @spec part_one(String.t()) :: Aoc.result(String.t())
  def part_one(input), do: locate(input, "SHOVEL")

  @spec part_two(String.t()) :: Aoc.result(String.t())
  def part_two(input), do: locate(input, "X")

  # An expression `{terms, x, y}` is the point x,y plus the sum of factor * location over its terms.
  # `solutions` maps a solved location to the expression that equals it.
  defp locate(input, wanted) do
    with {:ok, statements} <- parse(input),
         {:ok, solutions} <- Result.reduce(statements, %{}, &add_statement/2) do
      # Terms that are left are free locations. So the wanted one is unique only if there are none.
      case update({%{wanted => @one}, @zero, @zero}, solutions) do
        {{terms, x, y}, _} when terms == %{} -> answer(x, y)
        _ -> {:error, :no_answer}
      end
    end
  end

  # Solves the statement for one of its locations. The older solutions that mention it are left stale.
  defp add_statement(statement, solutions) do
    case update(difference(statement), solutions) do
      {{terms, @zero, @zero}, solutions} when terms == %{} -> {:ok, solutions}
      {{terms, _, _}, _} when terms == %{} -> {:error, :malformed}
      {expression, solutions} -> {:ok, solve(expression, solutions)}
    end
  end

  # A statement as an expression that equals zero.
  defp difference({:at, name, {x, y}}), do: {%{name => {-1, 1}}, {x, 1}, {y, 1}}

  defp difference({:from, name, {x, y}, a}),
    do: {add_term(%{a => @one}, name, {-1, 1}), {x, 1}, {y, 1}}

  defp difference({:between, name, a, b}),
    do: {%{a => @one} |> add_term(b, @one) |> add_term(name, {-2, 1}), @zero, @zero}

  # A factor of 1 or -1 keeps whole numbers whole. The smallest name, as a map has no order of its own.
  defp solve({terms, x, y}, solutions) do
    {name, factor} = Enum.min_by(terms, fn {name, {n, d}} -> {abs(n) != 1 or d != 1, name} end)
    scale = negative_inverse(factor)
    rest = Map.new(Map.delete(terms, name), fn {other, f} -> {other, multiply(f, scale)} end)
    Map.put(solutions, name, {rest, multiply(x, scale), multiply(y, scale)})
  end

  # Replaces every solved location in an expression. The solutions used are updated first and kept, so
  # a long chain of stale ones is walked only once. This ends, as a solution mentions only locations
  # solved after it, and the recursion may be deep: the stack grows on the heap.
  defp update({terms, _, _} = expression, solutions) do
    Enum.reduce(terms, {expression, solutions}, fn {name, _}, {expression, solutions} ->
      case solutions do
        %{^name => stale} ->
          {solution, solutions} = update(stale, solutions)
          {replace(expression, name, solution), Map.put(solutions, name, solution)}

        _ ->
          {expression, solutions}
      end
    end)
  end

  defp replace({terms, x, y}, name, {solution_terms, solution_x, solution_y}) do
    {factor, terms} = Map.pop!(terms, name)

    terms =
      Enum.reduce(solution_terms, terms, fn {other, f}, terms ->
        add_term(terms, other, multiply(f, factor))
      end)

    {terms, add(x, multiply(solution_x, factor)), add(y, multiply(solution_y, factor))}
  end

  defp add_term(terms, name, factor) do
    case add(Map.get(terms, name, @zero), factor) do
      @zero -> Map.delete(terms, name)
      sum -> Map.put(terms, name, sum)
    end
  end

  defp add({a, b}, {c, d}), do: reduce(a * d + c * b, b * d)
  defp multiply({a, b}, {c, d}), do: reduce(a * c, b * d)
  defp negative_inverse({n, d}) when n < 0, do: {d, -n}
  defp negative_inverse({n, d}), do: {-d, n}

  defp reduce(n, d) when d < 0, do: reduce(-n, -d)

  defp reduce(n, d) do
    divisor = Integer.gcd(n, d)
    {div(n, divisor), div(d, divisor)}
  end

  defp answer({x, 1}, {y, 1}), do: {:ok, "#{x},#{y}"}
  defp answer(_, _), do: {:error, :no_answer}

  defp parse(input), do: Result.map(Text.lines_of_words(input), &statement/1)

  defp statement([name, "is", "at", point]) do
    with :ok <- names([name]), {:ok, point} <- pair(point), do: {:ok, {:at, name, point}}
  end

  defp statement([name, "is", offset, "from", a]) do
    with :ok <- names([name, a]), {:ok, offset} <- pair(offset), do: {:ok, {:from, name, offset, a}}
  end

  defp statement([name, "is", "between", a, "and", b]) do
    with :ok <- names([name, a, b]), do: {:ok, {:between, name, a, b}}
  end

  defp statement(_), do: {:error, :malformed}

  defp names(words), do: if(Enum.all?(words, &capitals?/1), do: :ok, else: {:error, :malformed})

  defp capitals?(<<letter, rest::binary>>) when letter in ?A..?Z, do: capitals?(rest)
  defp capitals?(rest), do: rest == ""

  defp pair(word) do
    with [x, y] <- :binary.split(word, ","),
         {:ok, x} <- Text.to_number(x),
         {:ok, y} <- Text.to_number(y) do
      {:ok, {x, y}}
    else
      _ -> {:error, :malformed}
    end
  end
end
