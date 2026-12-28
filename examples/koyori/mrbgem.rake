require_relative "../../lib/c_mrbgem"

koyori = CMrbgem::Build.fetch("https://github.com/yossy79/Koyori-TTS-Nano", "5c923f01cc77edd9ccd8f4e3f8e8b6beb5d91c88")

CMrbgem::Build.gem("koyori",
  headers: ["#{__dir__}/koyori_adapter.h"],
  sources: ["#{__dir__}/koyori_adapter.cpp", *%w[koyori KoyoriVoice frontend/reading].map { "#{koyori}/src/#{_1}.cpp" }],
  includes: [__dir__, "#{koyori}/src"],
  license: ["MIT", "Apache-2.0", "LicenseRef-Koyori-Model-2.0"],
  tool: ENV["SPINEL_MRBGEM"] || CMrbgem::Build.fetch("https://github.com/minishibakobo/spinel-mrbgem", "c5b55d6ee5a2e48f02e0fd56270b058248d6aadf"))
