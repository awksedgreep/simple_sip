defmodule SimpleSipTest do
  use ExUnit.Case
  doctest SimpleSip

  test "greets the world" do
    assert SimpleSip.hello() == :world
  end
end
