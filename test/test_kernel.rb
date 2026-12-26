require "test_helper"

class TestKernel < Test::Unit::TestCase
  def kernel(**) = CMrbgem::Kernel.new(Fixtures.counter, name: "counter", prefix: "counter_", **)

  def test_a_function_is_declared_and_wrapped
    source = kernel(libs: ["m"], defines: ["X=1"]).source
    assert_include source, %(  ffi_lib "m"\n  ffi_cflags "-DX=1"\n)
    assert_include source, "ffi_func :counter_label, [:long, :str, :size_t], :str\n"
    assert_include source, "  #: (Integer, String, Integer) -> String?\n  def self.label(counter, prefix, length) = CounterC.counter_label(counter, prefix, length)\n"
  end

  def test_a_bool_return_is_read_as_one_byte
    source = kernel.source
    assert_include source, "ffi_func :counter_is_even, [:long], :uint8\n"
    assert_include source, "def self.is_even(counter) = CounterC.counter_is_even(counter) != 0\n"
  end

  def test_a_keyword_parameter_gets_a_name_by_position
    assert_include kernel.source, "def self.add(counter, a1) ="
  end

  def test_a_name_every_module_has_keeps_its_prefix
    assert_equal %w[new free counter_hash], kernel.methods.values_at("counter_new", "counter_free", "counter_hash")
  end

  def test_constants_leave_the_prefix_out
    assert_equal "module Counter\n  OK = 0\n  FULL = 5\n  NEXT = 6\nend\n", kernel.constants
  end
end
