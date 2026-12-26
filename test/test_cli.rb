require "test_helper"

class TestCLI < Test::Unit::TestCase
  def parse(*args) = CMrbgem::CLI.parse([Fixtures::COUNTER_H, *args])

  def test_the_name_and_the_prefix_come_from_the_header
    assert_equal %w[counter counter_], parse.values_at(:name, :prefix)
    assert_equal %w[c c_], parse("-o", "c").values_at(:name, :prefix)
  end

  def test_include_and_define_take_a_joined_or_a_separate_value
    dir = Fixtures::COUNTER
    opts = parse("-I#{dir}", "-I", dir, "-DA=1", "-D", "B")
    assert_equal [[dir, dir], %w[A=1 B]], opts.values_at(:includes, :defines)
  end

  def test_what_is_missing_or_unknown_stops
    assert_raise(CMrbgem::Error) { CMrbgem::CLI.parse([]) }
    assert_raise(CMrbgem::Error) { parse("--source", "none.c") }
    assert_raise(CMrbgem::Error) { parse("--nope") }
    assert_raise(CMrbgem::Error) { parse("-o") }
  end
end
