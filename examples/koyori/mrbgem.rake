require_relative "../../lib/c_mrbgem"

koyori = CMrbgem::Build.fetch("https://github.com/yossy79/Koyori-TTS-Nano", "20dd6719bc9cc012eaf5203051fb491ab21a4272")

CMrbgem::Build.gem("koyori",
  headers: ["#{__dir__}/koyori_adapter.h"],
  sources: ["#{__dir__}/koyori_adapter.cpp", *%w[koyori KoyoriVoice frontend/reading].map { "#{koyori}/src/#{_1}.cpp" }],
  includes: [__dir__, "#{koyori}/src"],
  license: ["MIT", "Apache-2.0", "LicenseRef-Koyori-Model-2.0"],
  tool: ENV["SPINEL_MRBGEM"] || CMrbgem::Build.fetch("https://github.com/minishibakobo/spinel-mrbgem", "b11ad25d42ee14c17550a1357b8eb7b1d2341f4b"))
