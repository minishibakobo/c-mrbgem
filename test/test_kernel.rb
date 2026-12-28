require "test_helper"

class TestKernel < Test::Unit::TestCase
  def kernel = CMrbgem::Kernel.new(Fixtures.counter, name: "counter", prefix: "counter_")

  def test_a_name_every_module_has_keeps_its_prefix
    assert_equal %w[new free counter_hash], kernel.methods.values_at("counter_new", "counter_free", "counter_hash")
  end

  def test_constants_leave_the_prefix_out
    assert_equal "module Counter\n  OK = 0\n  FULL = 5\n  NEXT = 6\nend\n", kernel.constants
  end
end
