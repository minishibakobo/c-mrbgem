module CMrbgem
  # What Ruby calls the C: the module, a method name for each C function, and the enum constants for the
  # gem's mrblib.
  class Kernel
    KEYWORDS = %w[
      BEGIN END alias and begin break case class def defined? do else elsif end ensure false for if in module next nil
      not or redo rescue retry return self super then true undef unless until when while yield
    ].freeze

    # +prefix+ is what the method names leave out of the C names, and the constants in upper case.
    #: (Header, name: String, prefix: String) -> void
    def initialize(header, name:, prefix:)
      @header = header
      @prefix = prefix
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
  end
end
