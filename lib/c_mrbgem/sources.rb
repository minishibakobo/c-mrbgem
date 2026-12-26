require "open3"
require "shellwords"

module CMrbgem
  # The C files a gem compiles, with the headers they include.
  class Sources
    #: (Array[String], ?includes: Array[String], ?defines: Array[String]) -> void
    def initialize(paths, includes: [], defines: [])
      bad = paths.reject { _1.end_with?(".c") }
      raise Error, "--source takes .c files: #{bad.join(', ')}" unless bad.empty?
      @paths = paths.map { File.realpath(_1) }
      @includes = includes.map { File.realpath(_1) }
      @defines = defines
    end

    # Each file by its path in the gem: a source in src/, a header at its path relative to its `-I`
    # directory in include/, and any other header at its path relative to the source's directory in src/.
    #: () -> Hash[String, String]
    def files
      @paths.each_with_object({}) do |source, files|
        add(files, "src/#{File.basename(source)}", source)
        headers(source).each { add(files, place(_1, source), _1) }
      end
    end

    private

    #: (Hash[String, String], String, String) -> void
    def add(files, target, path)
      raise Error, "#{files[target]} and #{path} would both be #{target} in the gem" if files.key?(target) && files[target] != path
      files[target] = path
    end

    #: (String) -> Array[String]
    def headers(source)
      flags = [*@includes.map { "-I#{_1}" }, *@defines.map { "-D#{_1}" }]
      out, err, status = Open3.capture3("clang", "-MM", *flags, source)
      raise Error, "clang cannot read #{source}:\n#{err}" unless status.success?
      out.gsub("\\\n", " ").sub(/\A.*?:\s/, "").shellsplit.map { File.realpath(_1) } - [source]
    end

    #: (String, String) -> String
    def place(path, source)
      raise Error, "#{source} includes the source #{path}" if path.end_with?(".c")
      root = @includes.select { path.start_with?("#{_1}/") }.max_by(&:length)
      return "include/#{path.delete_prefix("#{root}/")}" if root
      dir = "#{File.dirname(source)}/"
      raise Error, "#{path} is outside the directory of #{source}; name a directory that holds it with -I" unless path.start_with?(dir)
      "src/#{path.delete_prefix(dir)}"
    end
  end
end
