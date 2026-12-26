require "open3"
require "shellwords"

module CMrbgem
  # The C and C++ files a gem compiles, with the headers they include.
  class Sources
    CXX = %w[.cc .cpp .cxx].freeze

    #: (Array[String], ?includes: Array[String], ?defines: Array[String]) -> void
    def initialize(paths, includes: [], defines: [])
      bad = paths.reject { [".c", *CXX].include?(File.extname(_1)) }
      raise Error, "--source takes .c, .cc, .cpp and .cxx files: #{bad.join(', ')}" unless bad.empty?
      @paths = paths.map { File.realpath(_1) }
      @includes = includes.map { File.realpath(_1) }
      @defines = defines
    end

    # The path in the gem of each source, among the files it reaches from its own directory, under `c/`.
    #: () -> Array[String]
    def objects = @paths.map { place(_1, root(_1, headers(_1))) }

    # The text of each file by its path in the gem. A header in an `-I` directory is in
    # `include/` at its path relative to that directory.
    #: () -> Hash[String, String]
    def files
      @paths.each_with_object({}) do |source, files|
        headers = headers(source)
        root = root(source, headers)
        add(files, place(source, root), File.binread(source))
        headers.each do |path|
          add(files, place(path, root), File.binread(path)) if path.start_with?("#{root}/")
          dir = include_dir(path)
          add(files, "include/#{path.delete_prefix("#{dir}/")}", File.binread(path)) if dir
        end
      end
    end

    private

    #: (String, String) -> String
    def place(path, root) = "c/#{File.basename(root)}/#{path.delete_prefix("#{root}/")}"

    #: (Hash[String, String], String, String) -> void
    def add(files, target, text)
      raise Error, "two different files would be #{target} in the gem" if files.key?(target) && files[target] != text
      files[target] = text
    end

    # The headers +source+ includes. Xcode's clang also names the SDK's settings file.
    #: (String) -> Array[String]
    def headers(source)
      flags = [*@includes.map { "-I#{_1}" }, *@defines.map { "-D#{_1}" }]
      out, err, status = Open3.capture3("clang", "-MM", *flags, source)
      raise Error, "clang cannot read #{source}:\n#{err}" unless status.success?
      out.gsub("\\\n", " ").sub(/\A.*?:\s/, "").shellsplit.reject { File.basename(_1) == "SDKSettings.json" }.map { File.realpath(_1) } - [source]
    end

    # The innermost of the `-I` directories that holds +path+.
    #: (String) -> String?
    def include_dir(path) = @includes.select { path.start_with?("#{_1}/") }.max_by(&:length)

    # The directory that holds +source+ and each of +headers+ that no `-I` directory does.
    #: (String, Array[String]) -> String
    def root(source, headers)
      outside = headers.reject { include_dir(_1) }
      dir = File.dirname(source)
      dir = File.dirname(dir) until dir == "/" || outside.all? { _1.start_with?("#{dir}/") }
      raise Error, "#{source} and what it includes share no directory; name one that holds the headers with -I" if dir == "/"
      dir
    end
  end
end
