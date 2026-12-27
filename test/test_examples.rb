require "test_helper"

class TestExamples < Test::Unit::TestCase
  ROOT = File.expand_path("..", __dir__)

  def test_the_readme_and_the_examples_name_one_commit_of_spinel_mrbgem
    commits = %w[README.md examples/kana/mrbgem.rake examples/koyori/mrbgem.rake].map do |file|
      File.read(File.join(ROOT, file)).scan(%r{minishibakobo/spinel-mrbgem", "(\h{40})"}).flatten
    end
    assert_equal [1, 1, 1], commits.map(&:size)
    assert_equal 1, commits.flatten.uniq.size
  end
end
