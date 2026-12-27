require "build_cache"

# Builds PicoRuby with the gems of a test.
module PicoRubyBuild
  ROOT = ENV.fetch("PICORUBY_ROOT", "")
  REPO = File.expand_path("..", __dir__)
  # What a build writes into the checkouts of PicoRuby and spinel, and what no build reads there.
  GENERATED = %r{\A(\.git|bin|build|lib/pch|fluxpinel/build|test|docs|benchmark)/|\Asrc/version\.c\z|/_autogen_|\.(o|d|a|log)\z}

  VMS = {
    mruby: ["picoruby", <<~RUBY],
      conf.cc.defines.concat(%w[MRB_INT64 MRB_NO_BOXING MRB_UTF8_STRING])
      conf.picoruby(alloc_estalloc: false)
      conf.gembox "minimum"
      conf.gem core: "picoruby-bin-picoruby"
    RUBY
    mrubyc: ["femtoruby", <<~RUBY]
      conf.cc.defines.concat(%w[PICORB_INT64 MRBC_TICK_UNIT=4 MRBC_TIMESLICE_TICK_COUNT=3 MRBC_USE_STRING_UTF8])
      conf.femtoruby
      conf.gembox "minimum"
      conf.gem core: "picoruby-require"
    RUBY
  }.freeze

  module_function

  # Builds PicoRuby for +vm+ with the gems whose directories the block returns, and returns the path of its command.
  # The block writes what it needs into the directory it gets, and may name directories of this repository.
  #: (Symbol) { (String) -> Array[String] } -> String
  def build(vm)
    command, settings = VMS.fetch(vm)
    own = %w[lib examples].map { BuildCache.digest(File.join(REPO, _1)) }.join
    dir = BuildCache.build(method(:make), reads: tools + own) do |tmp|
      root = "#{File.realpath(tmp)}/"
      gems = yield(root.chop).map { |path| path.start_with?(root) ? "\#{__dir__}/#{path.delete_prefix(root)}" : path }
      File.write(File.join(tmp, "build.rb"), <<~RUBY)
        MRuby::Build.new do |conf|
          conf.toolchain
          conf.cc.defines << "PICORB_PLATFORM_POSIX"
        #{settings.gsub(/^/, '  ')}#{gems.map { "  conf.gem gemdir: \"#{_1}\"\n" }.join}end
      RUBY
    end
    File.join(dir, "build/host/bin", command)
  end

  # Builds PicoRuby from the build config in +dir+. One build runs at a time, because each writes `src/version.c` in
  # the PicoRuby checkout.
  #: (String) -> void
  def make(dir)
    BuildCache.lock(File.join(BuildCache::DIR, "picoruby")) do
      BuildCache.run({ "MRUBY_CONFIG" => "#{dir}/build.rb", "MRUBY_BUILD_DIR" => "#{dir}/build" },
                     RbConfig.ruby, ::Gem.bin_path("rake", "rake"), chdir: ROOT)
    end
  end

  # The digest of PicoRuby, and of spinel and spinel-mrbgem when they are given. The workers of a run take it from the
  # process that starts them.
  #: () -> String
  def tools
    ENV["PICORUBY_BUILD_TOOLS"] ||= begin
      spinel = ENV.fetch("SPINEL", "")
      trees = [ROOT, *("#{ENV["SPINEL_MRBGEM"]}/lib" if ENV["SPINEL_MRBGEM"]), *(File.dirname(spinel) unless spinel.empty?)]
      [*trees.map { BuildCache.digest(_1, less: GENERATED) }, *(Digest::SHA256.file(spinel).hexdigest unless spinel.empty?)].join
    end
  end
end

PicoRubyBuild.tools unless PicoRubyBuild::ROOT.empty?
