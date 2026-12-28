# Packs C code as a PicoRuby mrbgem: reads its public headers and writes the gem through spinel-mrbgem.
module CMrbgem
  class Error < StandardError; end
end

require_relative "c_mrbgem/header"
require_relative "c_mrbgem/kernel"
require_relative "c_mrbgem/sources"
require_relative "c_mrbgem/archives"
require_relative "c_mrbgem/entries"
require_relative "c_mrbgem/gem"
require_relative "c_mrbgem/build"
require_relative "c_mrbgem/cli"
