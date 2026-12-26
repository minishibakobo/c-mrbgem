require "test_helper"

class TestDirect < Test::Unit::TestCase
  def setup
    omit("SPINEL_MRBGEM is required") unless ENV["SPINEL_MRBGEM"]
    CMrbgem::Gem.load_tool(ENV["SPINEL_MRBGEM"])
  end

  def direct = CMrbgem::Direct.new(CMrbgem::Kernel.new(Fixtures.counter, name: "counter", prefix: "counter_"), name: "counter", libs: ["m"])

  def test_the_gem_needs_neither_spinel_nor_spinel_mrbgem
    Dir.mktmpdir do |dir|
      direct.write("#{dir}/gem", license: "MIT")
      assert_equal %w[include/spinel_mrbgem/counter.h mrbgem.rake mrblib/counter.rb src/counter_binding.c src/counter_entries.c],
                   Dir.glob("**/*", base: "#{dir}/gem").select { File.file?("#{dir}/gem/#{_1}") }.sort
      assert_no_match(/spinel/i, File.read("#{dir}/gem/mrbgem.rake"))
    end
  end

  def test_an_entry_calls_the_c_function
    assert_include direct.entries, "extern bool counter_is_even(long);\n"
    assert_include direct.entries, "  *ret = (bool)counter_is_even((long)a0);\n"
  end
end
