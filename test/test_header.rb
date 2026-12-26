require "test_helper"

class TestHeader < Test::Unit::TestCase
  def header(text)
    Dir.mktmpdir do |dir|
      File.write("#{dir}/t.h", text)
      CMrbgem::Header.new(["#{dir}/t.h"])
    end
  end

  def test_functions_of_scalars_strings_and_handles_cross
    got = Fixtures.counter.functions.to_h { |f| [f.name, [f.ret.kind, f.params.map { _1.type.kind }]] }
    assert_equal({ "counter_new" => [:handle, [:int]], "counter_free" => [:void, [:handle]], "counter_add" => [:int, %i[handle int]],
                   "counter_is_even" => [:bool, [:handle]], "counter_label" => [:str, %i[handle str int]],
                   "counter_hash" => [:int, [:handle]], "counter_half" => [:float, [:handle]], "counter_scale" => [:float, %i[float bool]] }, got)
  end

  def test_the_rest_is_skipped_with_a_reason
    skipped = Fixtures.counter.skipped.to_h { [_1.name.delete_prefix("counter_"), _1.reason] }
    assert_equal %w[each format move one place read wide], skipped.keys.sort
    assert_match(/64 bits/, skipped["wide"])
    assert_match(/variable/, skipped["format"])
    assert_match(/char \*/, skipped["read"])
  end

  def test_an_enum_constant_follows_the_one_before
    assert_equal({ "COUNTER_OK" => 0, "COUNTER_FULL" => 5, "COUNTER_NEXT" => 6 }, Fixtures.counter.constants)
  end

  def test_an_enum_constant_has_the_value_of_its_expression
    h = header("enum { A = 1u, B, C = -3, D = (1u << 4) | A, E = (int)7u, F = 'a' }; int f(void);")
    assert_equal({ "A" => 1, "B" => 2, "C" => -3, "D" => 17, "E" => 7, "F" => 97 }, h.constants)
  end

  def test_a_char_and_a_pointer_to_scalars_are_skipped
    h = header("#include <stdint.h>\nchar a(void); void b(const uint8_t *p); void c(void *p); void d(int64_t v); void e(char **p);")
    assert_equal [[], %w[a b c d e]], [h.functions, h.skipped.map(&:name)]
  end

  def test_a_header_clang_cannot_read_stops
    assert_raise(CMrbgem::Error) { header(%(#include "none.h"\nnone_t f(void);)) }
  end

  def test_only_the_header_s_own_functions_are_read
    h = header("#include <stdlib.h>\n#include <math.h>\nint mine(void);")
    assert_equal ["mine"], h.functions.map(&:name) + h.skipped.map(&:name)
  end
end
