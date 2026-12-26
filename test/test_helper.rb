require "test/unit"
require "tmpdir"
require "open3"
require "rbconfig"
require "c_mrbgem"

module Fixtures
  module_function

  COUNTER = File.expand_path("fixtures/counter", __dir__)
  COUNTER_H = File.join(COUNTER, "include/counter.h")

  def counter = CMrbgem::Header.new([COUNTER_H])
end
