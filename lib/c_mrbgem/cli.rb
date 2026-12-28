module CMrbgem
  # `c-mrbgem <header.h>... [--source file.c]... [--archive lib.a]... [-I dir]... [-D macro]... [--lib name]... [--prefix p] [-o name] [-d out_dir] [--license id]`
  module CLI
    module_function

    USAGE = "usage: c-mrbgem <header.h>... [--source file.c]... [--archive lib.a]... [-I dir]... [-D macro]... [--lib name]... [--prefix p] [-o name] [-d out_dir] [--license id]".freeze

    FLAGS = { "-o" => :name, "-d" => :out_dir, "--prefix" => :prefix, "--license" => :license,
              "--source" => :sources, "--archive" => :archives, "-I" => :includes, "-D" => :defines, "--lib" => :libs }.freeze

    # Writes the gem +argv+ describes, names each method it has, and warns of each function it leaves out.
    #: (Array[String]) -> Integer
    def run(argv)
      opts = parse(argv)
      search = opts.slice(:includes, :defines)
      header = Header.new(opts[:headers], **search)
      header.skipped.each { warn "left out #{_1.name}: #{_1.reason}" }
      raise Error, "#{opts[:headers].join(', ')} has no function that crosses" if header.functions.empty?
      kernel = Kernel.new(header, **opts.slice(:name, :prefix))
      Gem.write(kernel, Sources.new(opts[:sources], **search), opts[:out_dir], archives: Archives.new(opts[:archives]), **opts.slice(:name, :license, :libs, :defines))
      header.functions.each { puts "#{kernel.mod}.#{kernel.methods[_1.name]}(#{_1.params.map(&:name).join(', ')})" }
      0
    end

    #: (Array[String]) -> Hash[Symbol, untyped]
    def parse(argv)
      opts = { headers: [], sources: [], archives: [], includes: [], defines: [], libs: [], out_dir: ".", license: "MIT" }
      args = argv.dup
      while (arg = args.shift)
        arg, joined = arg[0, 2], arg[2..] if arg.match?(/\A-[ID]./)
        next opts[:headers] << arg unless arg.start_with?("-")
        key = FLAGS[arg] or raise Error, "unknown option #{arg}\n#{USAGE}"
        value = joined || args.shift or raise Error, "#{arg} needs a value\n#{USAGE}"
        joined = nil
        opts[key].is_a?(Array) ? opts[key] << value : opts[key] = value
      end
      raise Error, USAGE if opts[:headers].empty?
      missing = (opts[:headers] + opts[:sources] + opts[:archives]).reject { File.file?(_1) } + opts[:includes].reject { File.directory?(_1) }
      raise Error, "not found: #{missing.join(', ')}" unless missing.empty?
      opts[:name] ||= File.basename(opts[:headers].first, ".h").tr("-", "_")
      raise Error, "the name must be lower-case letters, digits and _: #{opts[:name]}" unless opts[:name].match?(/\A[a-z][a-z0-9]*(_[a-z0-9]+)*\z/)
      opts[:prefix] ||= "#{opts[:name]}_"
      opts
    end
  end
end
