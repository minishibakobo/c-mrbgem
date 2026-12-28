require "test_helper"

class TestArchives < Test::Unit::TestCase
  def test_a_static_library_goes_into_the_gem_as_it_is
    Dir.mktmpdir do |dir|
      File.binwrite("#{dir}/libx.a", "!<arch>\n\xff".b)
      archives = CMrbgem::Archives.new(["#{dir}/libx.a"])
      assert_equal [["archive/libx.a"], { "archive/libx.a" => "!<arch>\n\xff".b }], [archives.names, archives.files]
    end
  end

  def test_another_kind_of_file_and_one_name_twice_stop
    assert_raise(CMrbgem::Error) { CMrbgem::Archives.new(["libx.so"]) }
    assert_raise(CMrbgem::Error) { CMrbgem::Archives.new(["a/libx.a", "b/libx.a"]) }
  end
end
