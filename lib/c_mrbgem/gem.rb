require "fileutils"

module CMrbgem
  # Writes the mrbgem directory.
  module Gem
    module_function

    CXX = <<~'RUBY'.gsub(/^/, "  ").freeze
      spec.cxx.command = spec.cc.command.sub(/(gcc|clang|cc)(-[\d.]+)?\z/) { { "gcc" => "g++", "clang" => "clang++", "cc" => "c++" }[$1] + $2.to_s }
      spec.cxx.flags = ["-std=gnu++17"] + spec.cc.flags.flatten.flat_map(&:split) - spec.cxx.cxx_invalid_flags.flatten
      spec.cxx.defines.concat(spec.cc.defines - spec.cxx.defines)
      spec.cxx.include_paths.concat(spec.cc.include_paths.reject { File.file?("#{_1}/version") } - spec.cxx.include_paths)
      spec.build.linker.libraries << (RUBY_PLATFORM.include?("darwin") ? "c++" : "stdc++")
    RUBY

    # Writes `picoruby-<name>/` under +out_dir+ and returns its path: the typed entries of +kernel+, spinel-mrbgem's
    # binding and header for them, the C of +sources+ and the enum constants. Its build needs no spinel-mrbgem.
    #: (Kernel, Sources, String, name: String, license: String, ?libs: Array[String], ?defines: Array[String], ?tool: String?) -> String
    def write(kernel, sources, out_dir, name:, license:, libs: [], defines: [], tool: ENV["SPINEL_MRBGEM"])
      load_tool(tool)
      entries = Entries.new(kernel, name:)
      files = {
        "include/spinel_mrbgem/#{name}.h" => SpinelMrbgem::Glue.header(entries.library),
        "src/#{name}_binding.c" => SpinelMrbgem::Binding.render(entries.library),
        "src/#{name}_entries.c" => entries.source,
        "mrblib/#{name}.rb" => kernel.constants,
        "mrbgem.rake" => rake(name, license, libs:, defines:, sources: sources.objects),
        **sources.files
      }
      dir = File.join(out_dir, "picoruby-#{name}")
      FileUtils.rm_rf(dir)
      files.each do |target, text|
        FileUtils.mkdir_p(File.dirname(File.join(dir, target)))
        File.binwrite(File.join(dir, target), text)
      end
      dir
    end

    # The mrbgem.rake that builds +sources+, C++ among them for the target of the build's C compiler.
    #: (String, String, libs: Array[String], defines: Array[String], sources: Array[String]) -> String
    def rake(name, license, libs:, defines:, sources:)
      objects = "  spec.objs.concat(#{sources.inspect}.map { spec.objfile(File.join(spec.build_dir, _1.pathmap(\"%X\"))) })\n" unless sources.empty?
      <<~RUBY
        MRuby::Gem::Specification.new(#{"picoruby-#{name}".inspect}) do |spec|
          spec.license = #{license.inspect}
          spec.author = "c-mrbgem"
          spec.summary = #{"#{name}: C called from Ruby".inspect}
          spec.cc.defines.concat(#{defines.inspect})
          spec.build.linker.libraries.concat(#{libs.inspect} - spec.build.linker.libraries)
        #{objects}#{CXX if sources.any? { Sources::CXX.include?(File.extname(_1)) }}end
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
