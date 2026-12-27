require "test_helper"

class TestEntries < Test::Unit::TestCase
  def setup
    omit("SPINEL_MRBGEM is required") unless ENV["SPINEL_MRBGEM"]
    CMrbgem::Gem.load_tool(ENV["SPINEL_MRBGEM"])
  end

  def kernel = CMrbgem::Kernel.new(Fixtures.counter, name: "counter", prefix: "counter_")

  def test_an_entry_calls_the_c_function
    source = CMrbgem::Entries.new(kernel, name: "counter").source
    assert_include source, "extern bool counter_is_even(long);\n"
    assert_include source, "  *ret = (bool)counter_is_even((long)a0);\n"
  end

  def test_the_library_states_the_contract_of_each_entry
    entries = CMrbgem::Entries.new(kernel, name: "counter").library.entries
    label = entries.find { _1.name == "label" }
    assert_equal ["Counter_label", "(Integer, String, Integer) -> String"], [label.func, SpinelMrbgem::Glue.signature(label)]
  end

  def test_the_gem_needs_neither_spinel_nor_spinel_mrbgem
    Dir.mktmpdir do |dir|
      sources = CMrbgem::Sources.new(["#{Fixtures::COUNTER}/counter.c"], includes: ["#{Fixtures::COUNTER}/include"])
      gem = CMrbgem::Gem.write(kernel, sources, dir, name: "counter", license: "MIT", libs: ["m"])
      assert_equal %w[c/counter/counter.c c/counter/include/counter.h c/counter/step.h include/counter.h include/spinel_mrbgem/counter.h
                      mrbgem.rake mrblib/counter.rb src/counter_binding.c src/counter_entries.c],
                   Dir.glob("**/*", base: gem).select { File.file?("#{gem}/#{_1}") }.sort
      rake = File.read("#{gem}/mrbgem.rake")
      assert_no_match(/spinel/i, rake)
      assert_include rake, 'libraries.concat(["m"] - '
      assert_nothing_raised { RubyVM::InstructionSequence.compile(rake) }
    end
  end
end
