require "fileutils"
require "tmpdir"

module CMrbgem
  # Writes the mrbgem directory.
  module Gem
    module_function

    # Writes `picoruby-<name>/` under +out_dir+ and returns its path: spinel-mrbgem's gem of +kernel+, with
    # the C of +sources+ and the enum constants added.
    #: (Kernel, Sources, String, name: String, license: String, ?tool: String?) -> String
    def write(kernel, sources, out_dir, name:, license:, tool: ENV["SPINEL_MRBGEM"])
      files = sources.files
      load_tool(tool)
      dir = File.join(out_dir, "picoruby-#{name}")
      Dir.mktmpdir do |tmp|
        path = File.join(tmp, "#{name}.rb")
        File.write(path, kernel.source)
        SpinelMrbgem::CLI.run([path, *kernel.entries, "-o", name, "-d", out_dir, "--license", license])
      rescue SpinelMrbgem::Error => e
        raise Error, e.message
      end
      files.each do |target, file|
        FileUtils.mkdir_p(File.dirname(File.join(dir, target)))
        FileUtils.cp(file, File.join(dir, target))
      end
      File.write(File.join(dir, "mrblib", "#{name}_constants.rb"), kernel.constants)
      dir
    end

    # Loads spinel-mrbgem from its checkout +root+.
    #: (String?) -> void
    def load_tool(root)
      lib = File.expand_path("lib", root.to_s)
      raise Error, "set SPINEL_MRBGEM to a checkout of spinel-mrbgem" if root.to_s.empty? || !File.file?(File.join(lib, "spinel_mrbgem.rb"))
      $LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
      require "spinel_mrbgem"
    end
  end
end
