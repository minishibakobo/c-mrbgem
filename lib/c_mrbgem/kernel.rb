module CMrbgem
  # The Ruby that calls the C: a kernel for spinel-mrbgem with one module method per C function, and the
  # enum constants for the gem's mrblib.
  class Kernel
    KEYWORDS = %w[
      BEGIN END alias and begin break case class def defined? do else elsif end ensure false for if in module next nil
      not or redo rescue retry return self super then true undef unless until when while yield
    ].freeze

    RBS = { int: "Integer", handle: "Integer", bool: "bool", float: "Float", str: "String", void: "void" }.freeze

    # +prefix+ is what the method names leave out of the C names, and the constants in upper case.
    #: (Header, name: String, prefix: String, ?libs: Array[String], ?defines: Array[String]) -> void
    def initialize(header, name:, prefix:, libs: [], defines: [])
      @header = header
      @prefix = prefix
      @libs = libs
      @defines = defines
      @mod = name.split("_").map { _1[0].upcase + _1[1..] }.join
      clash = methods.values.tally.select { |_, n| n > 1 }.keys
      raise Error, "several functions become #{clash.join(', ')} without the prefix #{prefix}" unless clash.empty?
    end

    attr_reader :mod

    #: () -> Array[Function]
    def functions = @header.functions

    # The Ruby method name of each C function's name.
    #: () -> Hash[String, String]
    def methods = @methods ||= @header.functions.to_h { [_1.name, method_name(_1.name)] }

    #: () -> Array[String]
    def entries = methods.values.map { "#{mod}.#{_1}" }

    #: () -> String
    def source
      <<~RUBY
        module #{mod}C
        #{[*@libs.map { "  ffi_lib #{_1.inspect}" }, *@defines.map { "  ffi_cflags #{"-D#{_1}".inspect}" }, *@header.functions.map { declaration(_1) }].join("\n")}
        end

        module #{mod}
        #{@header.functions.map { definition(_1) }.join("\n\n")}
        end
      RUBY
    end

    # The module with a constant for each enum constant whose name can be one in Ruby.
    #: () -> String
    def constants
      lines = @header.constants.filter_map do |name, value|
        short = name.delete_prefix(@prefix.upcase)
        short = name unless short.match?(/\A[A-Z]/)
        "  #{short} = #{value}\n" if short.match?(/\A[A-Z]\w*\z/)
      end
      "module #{mod}\n#{lines.join}end\n"
    end

    private

    # +name+ without the prefix, or +name+ itself when the rest names no method or one that every module has.
    #: (String) -> String
    def method_name(name)
      short = name.delete_prefix(@prefix)
      short.match?(/\A[A-Za-z_]\w*\z/) && !KEYWORDS.include?(short) && !Module.public_method_defined?(short) ? short : name
    end

    # A bool is returned in one byte, which :uint8 reads.
    #: (Function) -> String
    def declaration(function)
      ret = function.ret.kind == :bool ? :uint8 : function.ret.spec
      "  ffi_func :#{function.name}, [#{function.params.map { ":#{_1.type.spec}" }.join(', ')}], :#{ret}"
    end

    #: (Function) -> String
    def definition(function)
      names = params(function)
      ret = RBS.fetch(function.ret.kind) + (function.ret.kind == :str ? "?" : "")
      call = "#{mod}C.#{function.name}(#{names.join(', ')})"
      call += " != 0" if function.ret.kind == :bool
      "  #: (#{function.params.map { RBS.fetch(_1.type.kind) }.join(', ')}) -> #{ret}\n" \
        "  def self.#{methods.fetch(function.name)}#{"(#{names.join(', ')})" unless names.empty?} = #{call}"
    end

    #: (Function) -> Array[String]
    def params(function)
      function.params.each_with_index.map do |param, i|
        name = param.name.to_s
        name.match?(/\A[a-z_]\w*\z/) && !KEYWORDS.include?(name) ? name : "a#{i}"
      end
    end
  end
end
