# Packs C code as a PicoRuby mrbgem: reads its public headers and writes the gem through spinel-mrbgem.
module CMrbgem
  class Error < StandardError; end
end

require "c_mrbgem/header"
require "c_mrbgem/kernel"
require "c_mrbgem/sources"
require "c_mrbgem/direct"
require "c_mrbgem/gem"
require "c_mrbgem/cli"
