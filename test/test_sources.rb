require "test_helper"

class TestSources < Test::Unit::TestCase
  def files(*paths, includes: []) = CMrbgem::Sources.new(paths, includes:).files

  def test_a_source_brings_the_headers_it_includes
    got = files("#{Fixtures::COUNTER}/counter.c", includes: ["#{Fixtures::COUNTER}/include"])
    assert_equal %w[c/counter/counter.c c/counter/include/counter.h c/counter/step.h include/counter.h], got.keys.sort
  end

  def test_a_source_that_includes_from_a_parent_directory_keeps_its_place
    Dir.mktmpdir do |dir|
      %w[lib lib/src lib/data].each { Dir.mkdir("#{dir}/#{_1}") }
      File.write("#{dir}/lib/data/t.h", "int t;")
      File.write("#{dir}/lib/src/x.cpp", %(#include "../data/t.h"\n))
      got = files("#{dir}/lib/src/x.cpp")
      assert_equal %w[c/lib/data/t.h c/lib/src/x.cpp], got.keys.sort
    end
  end

  def test_different_sources_at_one_path_stop
    Dir.mktmpdir do |dir|
      %w[a b].each { FileUtils.mkdir_p("#{dir}/#{_1}/src"); File.write("#{dir}/#{_1}/src/x.c", "int #{_1};") }
      assert_raise(CMrbgem::Error) { files("#{dir}/a/src/x.c", "#{dir}/b/src/x.c") }
    end
  end

  def test_a_source_of_another_language_stops
    assert_raise(CMrbgem::Error) { files("x.m") }
  end
end
