MRuby::Build.current.gem(File.expand_path("../kana", __dir__))
MRuby::Build.current.gem(File.expand_path("../koyori", __dir__))

MRuby::Gem::Specification.new("picoruby-speech") do |spec|
  spec.license = "MIT"
  spec.author = "bash0C7"
  spec.summary = "examples/kana and examples/koyori together"
end
