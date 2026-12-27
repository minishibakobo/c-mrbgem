require_relative "../../lib/c_mrbgem"
require_relative "dictionary"

kana = CMrbgem::Build.fetch("https://github.com/kyoro/kana-c-mini", "8f4153cf2f4f4c6256e4968104e1c68926b32a8f")
dictionary = File.join(CMrbgem::Build.dir("kana"), "kana_dictionary.c")
File.write(dictionary, KanaDictionary.source("#{kana}/dictionaries/kana-44k-tiny.krd"))

CMrbgem::Build.gem("kana",
  headers: ["#{kana}/include/kana_c.h", "#{__dir__}/kana_adapter.h"],
  sources: [*%w[jdict kana_c kana_num].map { "#{kana}/src/#{_1}.c" }, "#{__dir__}/kana_adapter.c", dictionary],
  includes: [__dir__, "#{kana}/include"],
  license: ["MIT", "BSD-3-Clause"],
  tool: ENV["SPINEL_MRBGEM"] || CMrbgem::Build.fetch("https://github.com/minishibakobo/spinel-mrbgem", "1ec4bef1aa93e71b763a8834e0234145152039c6"))
