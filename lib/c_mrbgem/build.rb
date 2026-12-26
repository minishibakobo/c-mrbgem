require "fileutils"
require "open3"
require "tmpdir"

module CMrbgem
  # What an mrbgem.rake calls so that the PicoRuby build itself writes the gem.
  module Build
    module_function

    # The directory in the current build that holds what this module writes for +name+.
    #: (String) -> String
    def dir(name) = File.join(MRuby::Build.current.build_dir, "c-mrbgem", name).tap { FileUtils.mkdir_p(_1) }

    # A checkout of the git repository +url+ at the commit +sha+, fetched once per build.
    #: (String, String) -> String
    def fetch(url, sha)
      checkout = File.join(dir("repos"), "#{File.basename(url, ".git")}-#{sha[0, 12]}")
      return checkout if File.directory?(checkout)
      Dir.mktmpdir(nil, dir("repos")) do |tmp|
        [%w[init -q], ["fetch", "-q", "--depth", "1", url, sha], %w[checkout -q --detach FETCH_HEAD]].each do |args|
          out, status = Open3.capture2e("git", "-C", tmp, *args)
          raise Error, "git #{args.join(' ')} failed:\n#{out}" unless status.success?
        end
        FileUtils.cp_r(tmp, checkout)
      end
      checkout
    end

    # Writes `picoruby-<name>` into the current build and defines it as the gem of the mrbgem.rake that calls this.
    # The arguments are the command line's; +tool+ is a checkout of spinel-mrbgem. A file is rewritten only when
    # its bytes differ.
    #: (String, headers: Array[String], tool: String, ?sources: Array[String], ?includes: Array[String], ?defines: Array[String], ?libs: Array[String], ?prefix: String, ?license: String, ?direct: bool) -> void
    def gem(name, headers:, tool:, sources: [], includes: [], defines: [], libs: [], prefix: "#{name}_", license: "MIT", direct: true)
      target = File.join(dir("gems"), "picoruby-#{name}")
      Dir.mktmpdir do |tmp|
        header = Header.new(headers, includes:, defines:)
        header.skipped.each { warn "c-mrbgem: left out #{_1.name}: #{_1.reason}" }
        kernel = Kernel.new(header, name:, prefix:, libs:, defines:)
        direct &&= Direct.new(kernel, name:, libs:, defines:)
        written = Gem.write(kernel, Sources.new(sources, includes:, defines:), tmp, name:, license:, direct: direct || nil, tool:)
        SpinelMrbgem::Mrbgem.sync(written, target)
      end
      load File.join(target, "mrbgem.rake")
      MRuby::Gem.current.define_singleton_method(:dir=) { |_| super(target) }
    end
  end
end
