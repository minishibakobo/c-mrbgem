module CMrbgem
  # The static libraries a gem holds, each built for the target of the gem's build.
  class Archives
    #: (Array[String]) -> void
    def initialize(paths)
      bad = paths.reject { File.extname(_1) == ".a" }
      raise Error, "--archive takes static libraries, .a files: #{bad.join(', ')}" unless bad.empty?
      twice = paths.map { File.basename(_1) }.tally.select { |_, n| n > 1 }.keys
      raise Error, "two static libraries are named #{twice.join(', ')}" unless twice.empty?
      @paths = paths.map { File.realpath(_1) }
    end

    # The path in the gem of each static library.
    #: () -> Array[String]
    def names = @paths.map { "archive/#{File.basename(_1)}" }

    # The bytes of each static library by its path in the gem.
    #: () -> Hash[String, String]
    def files = names.zip(@paths).to_h { |name, path| [name, File.binread(path)] }
  end
end
