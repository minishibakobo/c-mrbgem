require "fileutils"
require "open3"
require "tmpdir"

module CMrbgem
  # What an mrbgem.rake calls so that the PicoRuby build itself writes the gem.
  module Build
    # A C and a C++ compiler, for Gem.cxx.
    Compilers = Struct.new(:cc, :cxx)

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
        [["init", "-q", "--object-format=#{sha.size == 64 ? "sha256" : "sha1"}"], ["fetch", "-q", "--depth", "1", url, sha], %w[checkout -q --detach FETCH_HEAD]].each do |args|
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
    #: (String, headers: Array[String], tool: String, ?sources: Array[String], ?archives: Array[String], ?includes: Array[String], ?defines: Array[String], ?libs: Array[String], ?prefix: String, ?license: String) -> void
    def gem(name, headers:, tool:, sources: [], archives: [], includes: [], defines: [], libs: [], prefix: "#{name}_", license: "MIT")
      target = File.join(dir("gems"), "picoruby-#{name}")
      Dir.mktmpdir do |tmp|
        kernel = kernel(name, headers, includes:, defines:, prefix:)
        written = Gem.write(kernel, Sources.new(sources, includes:, defines:), tmp, archives: Archives.new(archives), name:, license:, libs:, defines:, tool:)
        SpinelMrbgem::Mrbgem.sync(written, target)
      end
      load File.join(target, "mrbgem.rake")
      MRuby::Gem.current.define_singleton_method(:dir=) { |_| super(target) }
    end

    # Builds the C without a binding, for a caller other than the VM, inside the spec block of the caller's gem
    # +spec+. Under +dir+ it writes the typed entries and what they call, and defines the task of one object whose
    # only global symbols are `<name>_init`, the last error's class and message, and the entries, so that the
    # caller has a copy of the C of its own. Returns spinel-mrbgem's Library of the entries, the object, and the
    # include directory of their header. The other arguments are those of #gem.
    #: (untyped, String, dir: String, headers: Array[String], tool: String, ?sources: Array[String], ?archives: Array[String], ?includes: Array[String], ?defines: Array[String], ?libs: Array[String], ?prefix: String) -> [untyped, String, String]
    def entries(spec, name, dir:, headers:, tool:, sources: [], archives: [], includes: [], defines: [], libs: [], prefix: "#{name}_")
      Gem.load_tool(tool)
      kernel = kernel(name, headers, includes:, defines:, prefix:)
      from = Sources.new(sources, includes:, defines:)
      held = Archives.new(archives)
      gen = File.join(dir, "gen")
      obj = File.join(dir, "obj")
      Dir.mktmpdir do |tmp|
        Gem.put(tmp, Gem.contract(kernel, from, held, name:))
        SpinelMrbgem::Mrbgem.sync(tmp, gen)
      end
      compile(spec, gen, obj, defines, cxx: from.objects.any? { Sources::CXX.include?(File.extname(_1)) })
      spec.build.linker.libraries.concat(libs - spec.build.linker.libraries)
      library = Entries.new(kernel, name:).library
      objects = ["src/#{name}_entries.c", *from.objects].map { spec.objfile(File.join(obj, _1.delete_suffix(File.extname(_1)))) }
      inputs = objects + held.names.map { File.join(gen, _1) }
      sealed = spec.objfile(File.join(dir, "#{name}_sealed"))
      names = SpinelMrbgem::Mrbgem.exports(library, mrubyc: false).grep_v(/\Amrb_/)
      Rake::FileTask.define_task(sealed => inputs) { SpinelMrbgem::Mrbgem.seal(spec.build, sealed, inputs, names) }
      [library, sealed, File.join(gen, "include")]
    end

    # The names of the functions of +headers+ that cross, with a warning of each that does not.
    #: (String, Array[String], includes: Array[String], defines: Array[String], prefix: String) -> Kernel
    def kernel(name, headers, includes:, defines:, prefix:)
      header = Header.new(headers, includes:, defines:)
      header.skipped.each { warn "c-mrbgem: left out #{_1.name}: #{_1.reason}" }
      Kernel.new(header, name:, prefix:)
    end

    # Has +spec+'s compilers build the C, and with +cxx+ the C++, under +gen+ into +obj+, with +defines+ and
    # without changing how they build the gem's own files.
    #: (untyped, String, String, Array[String], cxx: bool) -> void
    def compile(spec, gen, obj, defines, cxx:)
      cc = lambda do
        spec.cc.clone.tap do |c|
          c.defines.concat(defines)
          c.include_paths << "#{gen}/include"
          c.flags << "-fno-common"
        end
      end
      spec.cc.define_rules(obj, gen, &cc)
      return unless cxx
      spec.build.linker.libraries << (RUBY_PLATFORM.include?("darwin") ? "c++" : "stdc++")
      spec.cxx.define_rules(obj, gen) { Gem.cxx(Compilers.new(cc.call, spec.cxx.clone)) }
    end
  end
end
