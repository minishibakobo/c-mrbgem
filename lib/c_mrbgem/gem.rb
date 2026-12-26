require "fileutils"
require "tmpdir"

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

    # Writes `picoruby-<name>/` under +out_dir+ and returns its path: spinel-mrbgem's gem of +kernel+, with
    # the C of +sources+ and the enum constants added. +direct+, a Direct, writes the gem in spinel-mrbgem's place.
    #: (Kernel, Sources, String, name: String, license: String, ?direct: Direct?, ?tool: String?) -> String
    def write(kernel, sources, out_dir, name:, license:, direct: nil, tool: ENV["SPINEL_MRBGEM"])
      files = sources.files
      load_tool(tool)
      dir = File.join(out_dir, "picoruby-#{name}")
      direct ? direct.write(dir, license:) : pack(kernel, out_dir, name:, license:)
      files.each do |target, text|
        FileUtils.mkdir_p(File.dirname(File.join(dir, target)))
        File.binwrite(File.join(dir, target), text)
      end
      compile(File.join(dir, "mrbgem.rake"), sources.objects)
      File.write(File.join(dir, "mrblib", "#{name}_constants.rb"), kernel.constants)
      dir
    end

    # Makes the mrbgem.rake at +path+ build +sources+, C++ among them for the target of the build's C compiler.
    #: (String, Array[String]) -> void
    def compile(path, sources)
      return if sources.empty?
      objects = "  spec.objs.concat(#{sources.inspect}.map { spec.objfile(File.join(spec.build_dir, _1.pathmap(\"%X\"))) })\n"
      cxx = sources.any? { Sources::CXX.include?(File.extname(_1)) } ? CXX : ""
      File.write(path, File.read(path).sub(/^end\n\z/) { "#{objects}#{cxx}end\n" })
    end

    # Has spinel-mrbgem write the gem of +kernel+.
    #: (Kernel, String, name: String, license: String) -> void
    def pack(kernel, out_dir, name:, license:)
      Dir.mktmpdir do |tmp|
        path = File.join(tmp, "#{name}.rb")
        File.write(path, kernel.source)
        SpinelMrbgem::CLI.run([path, *kernel.entries, "-o", name, "-d", out_dir, "--license", license])
      rescue SpinelMrbgem::Error => e
        raise Error, e.message
      end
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
