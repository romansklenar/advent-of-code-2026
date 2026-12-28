defmodule Aoc.MixProject do
  use Mix.Project

  def project do
    [
      app: :aoc,
      version: "1.0.0",
      elixir: "~> 1.20",
      # No dependencies on purpose: only the standard library of Elixir and Erlang/OTP.
      deps: [],
      elixirc_paths: if(Mix.env() == :test, do: ["lib", "test/support"], else: ["lib"]),
      escript: [main_module: Aoc.CLI, path: "_build/aoc"]
    ]
  end

  def application, do: [extra_applications: []]
end
