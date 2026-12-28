require "fileutils"

module CMrbgem
  # Writes the mrbgem directory.
  module Gem
    module_function

    # Sets +spec+'s C++ compiler up for the target of its C compiler.
    CXX = <<~'RUBY'.freeze
      spec.cxx.command = spec.cc.command.sub(/(gcc|clang|cc)(-[\d.]+)?\z/) { { "gcc" => "g++", "clang" => "clang++", "cc" => "c++" }[$1] + $2.to_s }
      spec.cxx.flags = ["-std=gnu++17"] + spec.cc.flags.flatten.flat_map(&:split) - spec.cxx.cxx_invalid_flags.flatten
      spec.cxx.defines.concat(spec.cc.defines - spec.cxx.defines)
      spec.cxx.include_paths.concat(spec.cc.include_paths.reject { File.file?("#{_1}/version") } - spec.cxx.include_paths)
    RUBY

    CXX_LIBRARY = %(spec.build.linker.libraries << (RUBY_PLATFORM.include?("darwin") ? "c++" : "stdc++")\n).freeze

    # Runs CXX on +spec+, which has `cc` and `cxx`, and returns its C++ compiler.
    #: (untyped) -> untyped
    def cxx(spec)
      eval(CXX, binding, __FILE__, __LINE__)
      spec.cxx
    end

    # Writes `picoruby-<name>/` under +out_dir+ and returns its path: the typed entries of +kernel+, spinel-mrbgem's
    # binding and header for them, the C of +sources+, the static libraries +archives+ and the enum constants. Its
    # build needs no spinel-mrbgem: a gem with +archives+ holds a copy, which seals its objects.
    #: (Kernel, Sources, String, name: String, license: String, ?archives: Archives, ?libs: Array[String], ?defines: Array[String], ?tool: String?) -> String
    def write(kernel, sources, out_dir, name:, license:, archives: Archives.new([]), libs: [], defines: [], tool: ENV["SPINEL_MRBGEM"])
      load_tool(tool)
      library = Entries.new(kernel, name:).library
      dir = File.join(out_dir, "picoruby-#{name}")
      FileUtils.rm_rf(dir)
      put(dir, contract(kernel, sources, archives, name:).merge(
        "src/#{name}_binding.c" => SpinelMrbgem::Binding.render(library),
        "mrblib/#{name}.rb" => kernel.constants,
        "mrbgem.rake" => rake(name, license, libs:, defines:, sources: sources.objects, archives: archives.names, library:)
      ))
      SpinelMrbgem::Mrbgem.vendor_spinel_mrbgem(File.join(dir, "spinel_mrbgem")) unless archives.names.empty?
      dir
    end

    # The text of each file of the typed entries, with their header and what they call, by its path.
    #: (Kernel, Sources, Archives, name: String) -> Hash[String, String]
    def contract(kernel, sources, archives, name:)
      entries = Entries.new(kernel, name:)
      { "include/spinel_mrbgem/#{name}.h" => SpinelMrbgem::Glue.header(entries.library), "src/#{name}_entries.c" => entries.source,
        **sources.files, **archives.files }
    end

    # Writes +files+, a text by its path, under +dir+.
    #: (String, Hash[String, String]) -> void
    def put(dir, files)
      files.each do |target, text|
        FileUtils.mkdir_p(File.dirname(File.join(dir, target)))
        File.binwrite(File.join(dir, target), text)
      end
    end

    # The mrbgem.rake that builds +sources+, C++ among them for the target of the build's C compiler, and seals the
    # gem's objects with +archives+ into one.
    #: (String, String, libs: Array[String], defines: Array[String], sources: Array[String], archives: Array[String], library: untyped) -> String
    def rake(name, license, libs:, defines:, sources:, archives:, library:)
      body = [
        "spec.license = #{license.inspect}\n",
        "spec.author = \"c-mrbgem\"\n",
        "spec.summary = #{"#{name}: C called from Ruby".inspect}\n",
        "spec.cc.defines.concat(#{defines.inspect})\n",
        "spec.build.linker.libraries.concat(#{libs.inspect} - spec.build.linker.libraries)\n"
      ]
      body << "spec.objs.concat(#{sources.inspect}.map { spec.objfile(File.join(spec.build_dir, _1.pathmap(\"%X\"))) })\n" unless sources.empty?
      body << seal(name, archives, library) unless archives.empty?
      body << CXX + CXX_LIBRARY if sources.any? { Sources::CXX.include?(File.extname(_1)) }
      <<~RUBY
        #{LOAD unless archives.empty?}MRuby::Gem::Specification.new(#{"picoruby-#{name}".inspect}) do |spec|
        #{body.join.gsub(/^/, '  ')}end
      RUBY
    end

    # Loads the gem's copy of spinel-mrbgem, unless the build has loaded one.
    LOAD = <<~'RUBY'.freeze
      $LOAD_PATH.unshift(File.join(__dir__, "spinel_mrbgem")) unless $LOAD_PATH.include?(File.join(__dir__, "spinel_mrbgem"))
      require "spinel_mrbgem"
    RUBY

    # Puts one object in the place of the gem's objects: they and what they reach of +archives+, with the VM's init
    # and final and the typed entries of +library+ as its only global symbols.
    #: (String, Array[String], untyped) -> String
    def seal(name, archives, library)
      exports = [true, false].map { SpinelMrbgem::Mrbgem.exports(library, mrubyc: _1) }
      <<~RUBY
        spec.cc.flags << "-fno-common"
        inputs = spec.objs + #{archives.inspect}.map { File.join(spec.dir, _1) }
        names = spec.build.cc.defines.flatten.include?("PICORB_VM_MRUBYC") ? #{exports.first.inspect} : #{exports.last.inspect}
        sealed = spec.objfile(File.join(spec.build_dir, #{"#{name}_sealed".inspect}))
        Rake::FileTask.define_task(sealed => inputs) { SpinelMrbgem::Mrbgem.seal(spec.build, sealed, inputs, names) }
        spec.objs.replace([sealed])
      RUBY
    end

    # Loads spinel-mrbgem from its checkout +root+, unless the process has loaded one.
    #: (String?) -> void
    def load_tool(root)
      return if defined?(SpinelMrbgem::Binding)
      lib = File.expand_path("lib", root.to_s)
      raise Error, "set SPINEL_MRBGEM to a checkout of spinel-mrbgem" if root.to_s.empty? || !File.file?(File.join(lib, "spinel_mrbgem.rb"))
      $LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
      require "spinel_mrbgem"
    end
  end
end
