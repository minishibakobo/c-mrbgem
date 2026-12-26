require "test_helper"

class TestSources < Test::Unit::TestCase
  def files(*paths, includes: []) = CMrbgem::Sources.new(paths, includes:).files

  def test_a_source_brings_the_headers_it_includes
    got = files("#{Fixtures::COUNTER}/counter.c", includes: ["#{Fixtures::COUNTER}/include"])
    assert_equal %w[include/counter.h src/counter.c src/step.h], got.keys.sort
  end

  def test_sources_of_one_name_stop
    Dir.mktmpdir do |dir|
      %w[a b].each { Dir.mkdir("#{dir}/#{_1}"); File.write("#{dir}/#{_1}/x.c", "int #{_1};") }
      assert_raise(CMrbgem::Error) { files("#{dir}/a/x.c", "#{dir}/b/x.c") }
    end
  end

  def test_a_source_that_is_not_c_stops
    assert_raise(CMrbgem::Error) { files("x.cpp") }
  end
end
