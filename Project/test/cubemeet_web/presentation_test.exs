defmodule CubeMeetWeb.PresentationTest do
  @moduledoc "Focused parser table for the recorder time input (T9)."

  use ExUnit.Case, async: true

  alias CubeMeetWeb.Presentation

  describe "parse_time_cs/1 valid inputs" do
    test "decimal seconds and minutes → integer centiseconds (no floats)" do
      assert Presentation.parse_time_cs("6.84") == {:ok, 684}
      assert Presentation.parse_time_cs("6,84") == {:ok, 684}
      assert Presentation.parse_time_cs("7") == {:ok, 700}
      assert Presentation.parse_time_cs(" 6.5 ") == {:ok, 650}
      assert Presentation.parse_time_cs("1:02.34") == {:ok, 6234}
      assert Presentation.parse_time_cs("0:30") == {:ok, 3000}
      assert Presentation.parse_time_cs("99:59.99") == {:ok, 599_999}
    end

    test "invalid inputs are strictly rejected" do
      for invalid <- [
            "",
            "   ",
            "abc",
            "-5",
            "+5",
            "6.845",
            "6.",
            ".5",
            "6.8.4",
            "1:99",
            "1e3",
            "100:00",
            "0",
            nil,
            684,
            "١٢"
          ] do
        assert Presentation.parse_time_cs(invalid) == :error,
               "expected :error for #{inspect(invalid)}"
      end
    end
  end
end
